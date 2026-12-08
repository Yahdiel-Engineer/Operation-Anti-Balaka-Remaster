extends Node
## Bruitages générés par le code : aucun fichier audio n'est nécessaire pour
## l'instant. On les remplacera par de vrais enregistrements plus tard.

const MIX_RATE := 22050
const VOICES := 8

var _streams := {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	#                         durée  décroiss. bruit  fréq.début fréq.fin lissage trémolo
	_streams["shot"] = _synth(0.28, 16.0, 0.85, 90.0, 45.0, 0.5)
	_streams["hit"] = _synth(0.10, 45.0, 0.7, 220.0, 120.0, 0.3)
	_streams["hurt"] = _synth(0.30, 9.0, 0.25, 120.0, 55.0, 0.2)
	_streams["growl"] = _synth(0.9, 2.2, 0.35, 75.0, 46.0, 0.1, 9.0)
	_streams["reload"] = _clicks([0.0, 0.35, 0.6])
	_streams["empty"] = _clicks([0.0])
	for i in 4:  # pas sur la terre battue : 4 variantes pour ne pas répéter
		_streams["pas_%d" % (i + 1)] = _footstep(100 + i)
	_streams["feu"] = _fire_loop()  # braises des cases brûlées (en boucle)
	# Voix des Revenants : voix rauque filtrée par des « formants » (gorge, bouche)
	#                                    durée  hauteur début → fin   râpe  voyelle
	_streams["grogne_1"] = _zombie_voice(1.3, 72.0, 52.0, 0.55, [500.0, 900.0, 2400.0], 11)
	_streams["grogne_2"] = _zombie_voice(1.0, 85.0, 60.0, 0.6, [450.0, 800.0, 2300.0], 12)
	_streams["grogne_3"] = _zombie_voice(1.6, 65.0, 48.0, 0.65, [550.0, 1000.0, 2500.0], 13)
	_streams["cri_1"] = _zombie_voice(1.3, 300.0, 230.0, 0.5, [800.0, 1300.0, 2900.0], 21, 380.0)
	_streams["cri_2"] = _zombie_voice(1.1, 340.0, 260.0, 0.55, [750.0, 1250.0, 2800.0], 22, 430.0)
	_streams["rale"] = _zombie_voice(1.5, 95.0, 38.0, 0.8, [450.0, 850.0, 2300.0], 31)
	_streams["frappe"] = _zombie_voice(0.4, 120.0, 85.0, 0.6, [650.0, 1100.0, 2600.0], 41)
	_streams["douleur"] = _zombie_voice(0.5, 150.0, 95.0, 0.55, [600.0, 1000.0, 2500.0], 51)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = Settings.EFFECTS_BUS
		add_child(voice)
		_voices.append(voice)


## Coupe tous les bruitages immédiatement (avant de quitter le jeu).
func stop_all() -> void:
	for voice in _voices:
		voice.stop()
		voice.stream = null


## Joue un son « dans la tête » du joueur (sans position).
func play(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	var stream: AudioStream = _streams.get(sound)
	if stream == null:
		push_warning("Son inconnu : %s" % sound)
		return
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.play()


## Le son lui-même (ex. pour une boucle jouée en continu par un décor).
func stream(sound: String) -> AudioStream:
	return _streams.get(sound)


## Joue au hasard une des variantes d'un son (« pas » -> pas_1, pas_2…).
func play_variant(base: String, volume_db := 0.0, pitch := 1.0) -> void:
	var names: Array[String] = []
	for key: String in _streams:
		if key.begins_with(base + "_"):
			names.append(key)
	if names.is_empty():
		play(base, volume_db, pitch)
	else:
		play(names[randi() % names.size()], volume_db, pitch)


## Comme play_variant, mais à une position du monde.
func play_at_variant(base: String, where: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	var names: Array[String] = []
	for key: String in _streams:
		if key.begins_with(base + "_"):
			names.append(key)
	play_at(names[randi() % names.size()] if not names.is_empty() else base, where, volume_db, pitch)


## Joue un son à une position du monde (plus faible quand c'est loin).
func play_at(sound: String, where: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	var stream: AudioStream = _streams.get(sound)
	var scene := get_tree().current_scene
	if stream == null or scene == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.bus = Settings.EFFECTS_BUS
	player.process_mode = Node.PROCESS_MODE_ALWAYS  # s'entend aussi pendant un dialogue
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.max_distance = 45.0
	scene.add_child(player)
	player.global_position = where
	player.finished.connect(player.queue_free)
	player.play()


func _synth(duration: float, decay: float, noise_amount: float, freq_start: float,
		freq_end: float, smoothing: float, tremolo := 0.0) -> AudioStreamWAV:
	var count := int(duration * MIX_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var phase := 0.0
	var noise := 0.0
	for i in count:
		var t := float(i) / MIX_RATE
		phase += TAU * lerpf(freq_start, freq_end, t / duration) / MIX_RATE
		noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 1.0 - smoothing)
		var amp := exp(-t * decay) * minf(1.0, t / 0.003)
		if tremolo > 0.0:
			amp *= 0.6 + 0.4 * sin(TAU * tremolo * t)
		var sample := (sin(phase) * (1.0 - noise_amount) + noise * noise_amount) * amp
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32000.0))
	return _wav(data)


## Pas sur la terre battue : un choc sourd et étouffé, à peine un frottement
## (pas de claquement aigu).
func _footstep(seed: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var count := int(0.18 * MIX_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var thump_freq := rng.randf_range(60.0, 80.0)
	var low1 := 0.0
	var low2 := 0.0
	var phase := 0.0
	for i in count:
		var t := float(i) / MIX_RATE
		phase += TAU * thump_freq * (1.0 + 0.4 * exp(-t * 35.0)) / MIX_RATE
		low1 += (rng.randf_range(-1.0, 1.0) - low1) * 0.08  # bruit très filtré : frottement sourd
		low2 += (low1 - low2) * 0.08
		var attack := minf(1.0, t / 0.008)  # attaque douce : pas de « tac »
		var sample := sin(phase) * exp(-t * 26.0) * 0.7 + low2 * 3.0 * exp(-t * 22.0)
		data.encode_s16(i * 2, int(clampf(sample * attack, -1.0, 1.0) * 20000.0))
	return _wav(data)


## Braises : craquements irréguliers sur un souffle de feu, 6 s en boucle.
func _fire_loop() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var count := int(6.0 * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var low := 0.0
	for i in count:
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.06
		samples[i] = low * 0.9
	var t := 0
	while t < count:  # craquements, qui reprennent au début une fois la fin passée
		var length := int(rng.randf_range(0.003, 0.012) * MIX_RATE)
		var amp := rng.randf_range(0.15, 0.6)
		for i in length:
			samples[(t + i) % count] += rng.randf_range(-1.0, 1.0) * exp(-float(i) / length * 4.0) * amp
		t += int(rng.randf_range(0.03, 0.35) * MIX_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 22000.0))
	var wav := _wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	return wav


## Voix de Revenant : source rauque (impulsions de la gorge irrégulières +
## souffle) passée dans trois résonances (les formants qui font la voyelle).
## `peak` : hauteur atteinte au milieu (cri qui monte puis retombe), 0 = aucune.
func _zombie_voice(duration: float, f_start: float, f_end: float, rasp: float,
		formants: Array, seed: int, peak := 0.0) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var count := int(duration * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	var jitter := 0.0
	var states := []
	for f: float in formants:
		var r := exp(-PI * (f * 0.12) / MIX_RATE)  # largeur de bande ~12 %
		states.append({"b1": 2.0 * r * cos(TAU * f / MIX_RATE), "b2": -r * r, "g": 1.0 - r, "y1": 0.0, "y2": 0.0})
	var peak_value := 0.0
	for i in count:
		var t := float(i) / MIX_RATE
		var progress := t / duration
		var f0 := lerpf(f_start, f_end, progress)
		if peak > 0.0:
			f0 = lerpf(f_start, peak, sin(PI * minf(progress * 1.6, 1.0))) if progress < 0.62 else lerpf(peak, f_end, (progress - 0.62) / 0.38)
		jitter += (rng.randf_range(-1.0, 1.0) - jitter) * 0.02
		phase += f0 * (1.0 + 0.08 * jitter) / MIX_RATE
		var pulse := 1.0 - 2.0 * fmod(phase, 1.0)  # dent de scie : gorge
		var source := pulse * (1.0 - rasp) + rng.randf_range(-1.0, 1.0) * rasp
		var voiced := 0.0
		for k in states.size():
			var st: Dictionary = states[k]
			var y: float = st["g"] * source + st["b1"] * st["y1"] + st["b2"] * st["y2"]
			st["y2"] = st["y1"]
			st["y1"] = y
			voiced += y * (1.0 / (k + 1))
		var envelope := minf(1.0, t / 0.06) * minf(1.0, (duration - t) / 0.25)
		envelope *= 0.75 + 0.25 * sin(TAU * rng.randf_range(7.0, 9.0) * t)  # tremblement
		out[i] = voiced * envelope
		peak_value = maxf(peak_value, absf(out[i]))
	var data := PackedByteArray()
	data.resize(count * 2)
	var gain := 0.9 / maxf(peak_value, 0.0001)
	for i in count:
		data.encode_s16(i * 2, int(clampf(out[i] * gain, -1.0, 1.0) * 32000.0))
	return _wav(data)


func _clicks(times: Array) -> AudioStreamWAV:
	var duration: float = times.back() + 0.08
	var count := int(duration * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for start: float in times:
		var first := int(start * MIX_RATE)
		for i in int(0.03 * MIX_RATE):
			if first + i < count:
				samples[first + i] += rng.randf_range(-1.0, 1.0) * exp(-float(i) / MIX_RATE * 140.0)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 26000.0))
	return _wav(data)


func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav
