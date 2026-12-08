extends SceneTree
## Compose les musiques du jeu et les enregistre dans assets/musique/*.wav.
##
## Musique originale, générée par le code : balafon, sanza (piano à pouces),
## djembé, nappes et bruits de nuit, sur une gamme pentatonique. Aucun droit
## d'auteur. Pour la remplacer par de vrais enregistrements, il suffit de
## mettre un fichier du même nom dans assets/musique/.
##
## Lancement (depuis la racine du dépôt) :
##   tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tools/generate_music.gd
## Seulement certains morceaux : ajouter -- et leurs noms, ex. `-- intro_radio combat`.
##
## Chaque morceau boucle sans couture : les notes qui dépassent la fin
## reprennent au début du morceau.

const RATE := 22050
const OUT_DIR := "res://assets/musique/"
const PENTA := [0, 3, 5, 7, 10]  ## pentatonique mineure (demi-tons depuis la tonique)
const ROOT := 57                 ## La (A3)
## Voyelles (formants F1, F2 en Hz) de la voix à la radio
const VOWELS := [Vector2(730, 1090), Vector2(530, 1840), Vector2(270, 2290), Vector2(570, 840), Vector2(300, 870), Vector2(440, 1020)]

var buf := PackedFloat32Array()
var length := 0
var rng := RandomNumberGenerator.new()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var tracks := {
		"theme": _theme, "ambiance_village": _ambiance_village, "combat": _combat,
		"intro_savane": _intro_savane, "intro_radio": _intro_radio, "intro_dispensaire": _intro_dispensaire,
		"intro_attaque": _intro_attaque, "intro_route": _intro_route, "intro_fuite": _intro_fuite,
	}
	var wanted := OS.get_cmdline_user_args()
	for track: String in tracks:
		if wanted.is_empty() or track in wanted:
			(tracks[track] as Callable).call()
	quit()


# --- Morceaux ------------------------------------------------------------------

## Thème principal (menu, textes) : mélancolique, 72 BPM.
func _theme() -> void:
	var beat := 60.0 / 72.0
	var bar := beat * 4.0
	_start(bar * 16.0, 7)
	var chords := [[45, 52, 57, 60], [41, 48, 53, 57], [48, 55, 60, 64], [43, 50, 55, 59]]  # Lam Fa Do Sol
	for i in 4:
		_pad(i * bar * 4.0, bar * 4.0, chords[i], 0.055)
	for b in range(2, 16):  # battement de cœur au loin
		_drum_bass(b * bar, 0.42)
		_drum_bass(b * bar + beat * 0.45, 0.25)
	# Mélodie de balafon, avec écho
	var degree := 5
	for b in range(1, 16):
		for step in 8:
			var phrase_end := b % 4 == 3 and step >= 6
			if rng.randf() > (0.55 if step % 2 == 0 else 0.3) and not phrase_end:
				continue
			degree = clampi(degree + rng.randi_range(-2, 2), 0, 10)
			if phrase_end:
				degree = 5  # retombe sur la tonique
			var t := b * bar + step * beat * 0.5
			_balafon(t, _scale_note(degree, ROOT + 12), 0.2)
			_balafon(t + beat * 0.75, _scale_note(degree, ROOT + 12), 0.07)
	for b in range(8, 16):
		for step in 8:
			_shaker(b * bar + step * beat * 0.5, 0.035 if step % 2 == 0 else 0.02)
	_save("theme", -20.0)


## Ambiance du village sinistré, au crépuscule (pas de musique) : le village a
## été brûlé la veille. Grondement du feu qui couve, craquements de braises,
## une charpente qui cède parfois, vent chargé de cendres, coups de feu isolés
## très loin. Quelques petits oiseaux et grillons rappellent la brousse autour.
## Longue boucle de 90 s pour qu'on ne la remarque pas.
func _ambiance_village() -> void:
	_start(90.0, 21)
	var seconds := length / float(RATE)
	_wind(0.05)
	_fire_bed(0.05)
	var t := 0.0
	while t < seconds:  # braises qui craquent, par petites grappes
		for k in rng.randi_range(1, 5):
			_crackle(t + rng.randf_range(0.0, 0.6), rng.randf_range(0.04, 0.12))
		t += rng.randf_range(0.4, 2.2)
	for when: float in [27.0, 71.0]:  # une charpente calcinée qui s'effondre
		_collapse(when, 0.16)
	for when: float in [14.0, 15.1, 49.0, 83.0]:  # coups de feu isolés, très loin
		_distant_shot(when, 0.11)
	for i in 22:  # grillons
		_cricket(rng.randf() * seconds, rng.randf_range(0.006, 0.016), rng.randf_range(3900.0, 4800.0))
	t = rng.randf_range(4.0, 8.0)
	while t < seconds:  # bandes de petits oiseaux (tisserins), plus rares
		_chatter(t, rng.randf_range(0.015, 0.035))
		t += rng.randf_range(8.0, 16.0)
	t = rng.randf_range(10.0, 16.0)
	while t < seconds:  # chants sifflés au loin
		_whistle_song(t, rng.randf_range(0.02, 0.04))
		t += rng.randf_range(14.0, 24.0)
	_save("ambiance_village", -27.0)


## Combat contre les Revenants : percussions qui poussent, basse pulsée,
## accords de tension ; peu de mélodie pour ne pas lasser. 132 BPM.
func _combat() -> void:
	var beat := 60.0 / 132.0
	var bar := beat * 4.0
	var sixteenth := beat / 4.0
	_start(bar * 16.0, 99)
	var roots := [33, 33, 29, 31]  # La, La, Fa, Sol (graves)
	for b in 16:
		var root: int = roots[(b / 2) % 4]
		var busy := b >= 8  # la deuxième moitié est plus chargée
		for i in 16:
			var t := b * bar + i * sixteenth
			if i in [0, 8, 10] or (busy and i == 14):
				_drum_bass(t, 0.65)
			if i in [4, 12]:
				_drum_slap(t, 0.32)
			if i in [3, 7, 11] or (busy and i in [6, 13, 15]):
				_drum_tone(t, 0.26)
			_shaker(t, 0.05 if i % 4 == 0 else 0.028)
			if i % 2 == 0:
				_bass_pulse(t, _freq(root), sixteenth * 1.6, 0.30 if i % 4 == 0 else 0.20)
		if b % 2 == 1:
			_stab(b * bar + beat * 3.5, [root + 24, root + 25, root + 31], 0.10)  # accord dissonant
		if b % 4 == 3:  # roulement de toms en fin de phrase
			for k in 4:
				_drum_tone(b * bar + beat * 3.0 + k * sixteenth, 0.22 + k * 0.04)
	for b in [7, 15]:
		_riser(b * bar, bar, 0.12)  # montée de souffle avant chaque nouvelle phrase
	var motif := [57, 60, 62, 64]
	for b in range(8, 16, 2):  # quelques notes de balafon, sans boucle répétitive
		for k in 4:
			_balafon(b * bar + k * beat * 0.75, motif[(k + b) % 4] + 12, 0.10)
	_save("combat", -17.0)


# --- Ambiances de l'introduction (une par page, 40 s en boucle) -------------------
# Pas de musique : des sons qui racontent la scène, sous la voix du narrateur.

## Page 1 — la savane au crépuscule : cigales qui se relaient, vent chaud,
## petits oiseaux et chants sifflés au loin. Calme, immense.
func _intro_savane() -> void:
	_start(40.0, 31)
	var seconds := length / float(RATE)
	_wind(0.05)
	var t := 0.0
	while t < seconds:
		_cicada(t, rng.randf_range(4.0, 9.0), rng.randf_range(0.008, 0.016), rng.randf_range(4200.0, 6200.0))
		t += rng.randf_range(1.0, 3.0)
	for i in 30:
		_cricket(rng.randf() * seconds, rng.randf_range(0.005, 0.012), rng.randf_range(3900.0, 4800.0))
	t = rng.randf_range(2.0, 5.0)
	while t < seconds:
		_chatter(t, rng.randf_range(0.015, 0.03))
		t += rng.randf_range(9.0, 15.0)
	t = rng.randf_range(5.0, 9.0)
	while t < seconds:
		_whistle_song(t, rng.randf_range(0.02, 0.035))
		t += rng.randf_range(7.0, 12.0)
	_save("intro_savane", -26.0)


## Page 2 — le discours du général à la radio, un soir : grésillements,
## sifflement de réglage, une voix d'homme qui harangue (sans mots
## compréhensibles), les grillons dehors et une tension sourde.
func _intro_radio() -> void:
	_start(40.0, 41)
	var seconds := length / float(RATE)
	_static_bed(0.035)
	_tuning(0.2, 1.4, 0.03)
	_radio_speech(1.8, 17.0, 0.05)
	_tuning(20.0, 0.8, 0.02)
	_radio_speech(21.4, 17.5, 0.05)
	for i in 50:
		_cricket(rng.randf() * seconds, rng.randf_range(0.004, 0.01), rng.randf_range(3900.0, 4800.0))
	_pad(0.0, seconds, [45, 46], 0.006)
	_save("intro_radio", -26.0)


## Page 3 — le dispensaire, la nuit : groupe électrogène au loin, horloge
## murale, grillons et crapauds, un chien qui aboie au village.
func _intro_dispensaire() -> void:
	_start(40.0, 51)
	var seconds := length / float(RATE)
	_wind(0.015)
	_generator(0.010)
	for s in int(seconds):
		_tick(s, 0.05 if s % 2 == 0 else 0.04, 2400.0 if s % 2 == 0 else 2000.0)
	for i in 120:
		_cricket(rng.randf() * seconds, rng.randf_range(0.005, 0.014), rng.randf_range(3900.0, 4800.0))
	var t := 1.0
	while t < seconds:
		_frog(t, rng.randf_range(0.02, 0.04), rng.randf_range(260.0, 340.0))
		t += rng.randf_range(1.5, 4.0)
	for when: float in [11.0, 29.5]:
		_dog(when, 0.05)
	_save("intro_dispensaire", -27.0)


## Page 4 — la nuit de l'attaque : des camions qui arrivent, des rafales
## proches et lointaines, des chiens affolés, le feu qui prend ; et tout près,
## le cœur de Stanley, caché dans la réserve.
func _intro_attaque() -> void:
	_start(40.0, 61)
	var seconds := length / float(RATE)
	_engine(0.0, 16.0, 0.08, 1.0)   # les camions approchent
	_engine(12.0, 30.0, 0.05, 0.0)  # puis tournent au ralenti
	_fire_bed(0.03)
	var t := 0.0
	while t < seconds:
		for k in rng.randi_range(1, 4):
			_crackle(t + rng.randf_range(0.0, 0.5), rng.randf_range(0.03, 0.09))
		t += rng.randf_range(0.3, 1.5)
	# [moment, coups, distance (0 = proche, 1 = loin)]
	for burst: Array in [[2.5, 6, 0.5], [4.0, 3, 0.7], [8.5, 9, 0.3], [14.0, 5, 0.6], [15.2, 7, 0.25],
			[21.0, 4, 0.8], [26.5, 10, 0.4], [33.0, 6, 0.6], [37.0, 3, 0.85]]:
		_burst(burst[0], burst[1], 0.16, burst[2])
	for when: float in [3.4, 9.6, 17.0, 24.2, 35.0]:
		_dog(when, 0.06)
	var beat := 0.0
	while beat < seconds:  # le cœur qui bat, à 100 battements par minute
		_heartbeat(beat, 0.05)
		beat += 0.6
	_pad(0.0, seconds, [45, 46, 52], 0.008)
	_save("intro_attaque", -22.0)


## Page 5 — la piste à l'aube : vent froid, mouches, un camion qui finit de
## brûler (feu, tôle qui craque en refroidissant), de rares oiseaux… puis des
## grognements qui n'ont rien d'humain.
func _intro_route() -> void:
	_start(40.0, 71)
	var seconds := length / float(RATE)
	_wind(0.06)
	_fire_bed(0.022)
	var t := 0.0
	while t < seconds:
		_crackle(t, rng.randf_range(0.02, 0.07))
		t += rng.randf_range(0.5, 2.5)
	for i in 30:  # tôle brûlante qui craque
		_tick(rng.randf() * seconds, rng.randf_range(0.01, 0.03), rng.randf_range(1800.0, 2800.0))
	t = 0.0
	while t < seconds:
		_fly(t, rng.randf_range(3.0, 7.0), rng.randf_range(0.008, 0.016))
		t += rng.randf_range(2.0, 5.0)
	_chatter(4.0, 0.02)
	_whistle_song(9.0, 0.025)
	for growl: Array in [[16.0, 1.8, 0.06], [27.0, 2.4, 0.09], [34.5, 1.5, 0.07]]:
		_growl(growl[0], growl[1], growl[2])
	_pad(0.0, seconds, [40, 41], 0.010)
	_save("intro_route", -26.0)


## Page 6 — trois jours de fuite : des pas sur la terre sèche, le souffle
## court, la nuit de brousse ; il s'arrête, écoute… un cri au loin, le cœur
## qui cogne, puis il repart.
func _intro_fuite() -> void:
	_start(40.0, 81)
	var seconds := length / float(RATE)
	_wind(0.04)
	for i in 100:
		_cricket(rng.randf() * seconds, rng.randf_range(0.004, 0.012), rng.randf_range(3900.0, 4800.0))
	var halt := Vector2(13.5, 21.0)  # il s'arrête et écoute
	var t := 0.0
	var foot := 0
	while t < seconds:
		if t < halt.x or t > halt.y:
			_step(t, 0.07 if foot % 2 == 0 else 0.055)
			foot += 1
		t += 0.62
	t = 0.3
	while t < seconds:
		if t < halt.x - 1.0 or t > halt.y:
			_breath(t, 0.03)
		t += 2.5
	_growl(15.0, 2.2, 0.03)
	var beat := halt.x + 0.5
	while beat < halt.y:
		_heartbeat(beat, 0.06)
		beat += 0.55
	_pad(0.0, seconds, [38, 45], 0.008)
	_save("intro_fuite", -25.0)


# --- Instruments -----------------------------------------------------------------

## Balafon : lame de bois frappée, harmoniques inharmoniques, attaque sèche.
func _balafon(time: float, midi: float, amp: float) -> void:
	var f := _freq(midi)
	var start := int(time * RATE)
	var e1 := 1.0
	var e2 := 1.0
	var e3 := 1.0
	var k1 := exp(-6.0 / RATE)
	var k2 := exp(-16.0 / RATE)
	var k3 := exp(-32.0 / RATE)
	for i in int(1.4 * RATE):
		var t := float(i) / RATE
		var s := sin(TAU * f * t) * e1 + 0.45 * sin(TAU * f * 3.93 * t) * e2 + 0.18 * sin(TAU * f * 9.2 * t) * e3
		if i < 220:
			s += rng.randf_range(-1.0, 1.0) * 0.3 * (1.0 - i / 220.0)  # mailloche
		_add(start + i, s * amp)
		e1 *= k1
		e2 *= k2
		e3 *= k3


## Sanza (piano à pouces) : lame métallique, résonance longue, léger grésillement.
func _sanza(time: float, midi: float, amp: float) -> void:
	var f := _freq(midi)
	var start := int(time * RATE)
	var e1 := 1.0
	var e2 := 1.0
	var k1 := exp(-2.2 / RATE)
	var k2 := exp(-7.0 / RATE)
	for i in int(2.2 * RATE):
		var t := float(i) / RATE
		var base := sin(TAU * f * t)
		var s := base * e1 + 0.22 * sin(TAU * f * 5.2 * t) * e2 + 0.04 * signf(base) * e2
		if i < 120:
			s += rng.randf_range(-1.0, 1.0) * 0.15 * (1.0 - i / 120.0)
		_add(start + i, s * amp)
		e1 *= k1
		e2 *= k2


## Nappe : notes tenues, légèrement désaccordées, montée et descente douces.
func _pad(time: float, duration: float, midis: Array, amp: float) -> void:
	var start := int(time * RATE)
	var attack := minf(1.5, duration * 0.3)
	var release := 2.0
	var count := int((duration + release) * RATE)
	for midi in midis:
		var f := _freq(midi)
		for i in count:
			var t := float(i) / RATE
			var env := minf(t / attack, 1.0)
			if t > duration:
				env *= maxf(0.0, 1.0 - (t - duration) / release)
			var s := sin(TAU * f * 0.997 * t) + sin(TAU * f * 1.003 * t) + 0.3 * sin(TAU * f * 2.0 * t)
			_add(start + i, s * env * amp * 0.5)


## Djembé, coup de basse : grave, hauteur qui descend.
func _drum_bass(time: float, amp: float) -> void:
	var start := int(time * RATE)
	var phase := 0.0
	var env := 1.0
	var k := exp(-7.0 / RATE)
	for i in int(0.6 * RATE):
		var t := float(i) / RATE
		phase += TAU * (55.0 + 75.0 * exp(-t * 18.0)) / RATE
		var s := sin(phase) * env
		if i < 110:
			s += rng.randf_range(-1.0, 1.0) * 0.2 * (1.0 - i / 110.0)
		_add(start + i, s * amp)
		env *= k


## Djembé, coup de ton : médium, bref.
func _drum_tone(time: float, amp: float) -> void:
	var start := int(time * RATE)
	var phase := 0.0
	var noise := 0.0
	for i in int(0.3 * RATE):
		var t := float(i) / RATE
		phase += TAU * (230.0 + 60.0 * exp(-t * 30.0)) / RATE
		noise += (rng.randf_range(-1.0, 1.0) - noise) * 0.3
		_add(start + i, (sin(phase) * exp(-t * 14.0) + 0.5 * noise * exp(-t * 35.0)) * amp)


## Djembé, coup claqué : aigu, sec.
func _drum_slap(time: float, amp: float) -> void:
	var start := int(time * RATE)
	var previous := 0.0
	for i in int(0.22 * RATE):
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		var bright := white - previous  # passe-haut
		previous = white
		_add(start + i, (bright * 0.7 * exp(-t * 45.0) + 0.3 * sin(TAU * 420.0 * t) * exp(-t * 30.0)) * amp)


## Hochet (shaker) : souffle bref.
func _shaker(time: float, amp: float) -> void:
	var start := int(time * RATE)
	var previous := 0.0
	for i in int(0.12 * RATE):
		var white := rng.randf_range(-1.0, 1.0)
		_add(start + i, (white - previous) * exp(-float(i) / RATE * 70.0) * amp)
		previous = white


## Grillon : trois stridulations rapides.
func _cricket(time: float, amp: float, pitch: float) -> void:
	for pulse in 3:
		var start := int((time + pulse * 0.045) * RATE)
		var count := int(0.018 * RATE)
		for i in count:
			var t := float(i) / RATE
			var window := sin(PI * float(i) / count)
			_add(start + i, sin(TAU * pitch * t) * window * amp)


## Vent : souffle grave et doux qui monte et descend, raccordé en boucle.
func _wind(amp: float) -> void:
	var temp := _bed_buffer()
	var lp1 := 0.0
	var lp2 := 0.0
	for i in temp.size():
		lp1 += (rng.randf_range(-1.0, 1.0) - lp1) * 0.02
		lp2 += (lp1 - lp2) * 0.02
		temp[i] = lp2 * (0.6 + 0.4 * sin(TAU * 3.0 * i / length)) * amp * 8.0
	_mix_bed(temp)


## Feu qui couve : grondement grave et irrégulier, raccordé en boucle.
func _fire_bed(amp: float) -> void:
	var temp := _bed_buffer()
	var lp1 := 0.0
	var lp2 := 0.0
	var flicker := 0.0
	for i in temp.size():
		lp1 += (rng.randf_range(-1.0, 1.0) - lp1) * 0.05
		lp2 += (lp1 - lp2) * 0.05
		flicker += (rng.randf_range(-1.0, 1.0) - flicker) * 0.0005  # bouffées lentes
		temp[i] = lp2 * (0.7 + 2.5 * absf(flicker)) * amp * 10.0
	_mix_bed(temp)


## Grésillement de radio (ondes courtes) : souffle aigu qui va et vient, petits
## crépitements, raccordé en boucle.
func _static_bed(amp: float) -> void:
	var temp := _bed_buffer()
	var previous := 0.0
	for i in temp.size():
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		var s := (white - previous * 0.6) * (0.7 + 0.3 * sin(TAU * 0.13 * t) * sin(TAU * 0.37 * t))
		if rng.randf() < 0.0015:
			s += rng.randf_range(-3.0, 3.0)  # crépitement
		previous = white
		temp[i] = s * amp
	_mix_bed(temp)


## Groupe électrogène au loin : ronronnement grave et régulier. Ses fréquences
## font un nombre entier de tours par boucle : aucun raccord audible.
func _generator(amp: float) -> void:
	var seconds := length / float(RATE)
	var f := roundf(24.0 * seconds) / seconds
	var wobble := roundf(0.2 * seconds) / seconds
	for i in length:
		var t := float(i) / RATE
		var s := 0.0
		for k in range(1, 9):
			s += sin(TAU * f * k * t + k * 1.7) / k
		buf[i] += s * (0.8 + 0.2 * sin(TAU * wobble * t)) * amp


## Tic-tac d'horloge (ou tôle qui craque) : clic bref et sec.
func _tick(time: float, amp: float, pitch: float) -> void:
	var first := int(time * RATE)
	for i in int(0.03 * RATE):
		var t := float(i) / RATE
		_add(first + i, (sin(TAU * pitch * t) * 0.7 + rng.randf_range(-0.3, 0.3)) * exp(-t * 260.0) * amp)


## Cigale : stridulation aiguë et pulsée qui enfle puis retombe.
func _cicada(time: float, duration: float, amp: float, pitch: float) -> void:
	var first := int(time * RATE)
	var count := int(duration * RATE)
	var rate := rng.randf_range(90.0, 140.0)  # battements par seconde
	var phase := 0.0
	for i in count:
		var t := float(i) / RATE
		var swell := sin(PI * float(i) / count) ** 1.5
		var pulse := (0.5 + 0.5 * sin(TAU * rate * t)) ** 4
		phase += TAU * pitch * (1.0 + 0.004 * sin(TAU * 3.0 * t)) / RATE
		_add(first + i, (sin(phase) + rng.randf_range(-0.4, 0.4)) * pulse * swell * amp)


## Crapaud : coassement grave et rauque.
func _frog(time: float, amp: float, pitch: float) -> void:
	var first := int(time * RATE)
	var count := int(0.28 * RATE)
	for i in count:
		var t := float(i) / RATE
		var pulse := (0.5 + 0.5 * sin(TAU * 28.0 * t)) ** 3
		var s := sin(TAU * pitch * t) + 0.4 * sin(TAU * pitch * 2.0 * t)
		_add(first + i, s * pulse * sin(PI * float(i) / count) * amp)


## Chien qui aboie au loin : 2 ou 3 jappements, étouffés par la distance.
func _dog(time: float, amp: float) -> void:
	var t := time
	for bark in rng.randi_range(2, 3):
		var first := int(t * RATE)
		var count := int(rng.randf_range(0.11, 0.16) * RATE)
		var f0 := rng.randf_range(480.0, 620.0)
		var phase := 0.0
		var low := 0.0
		for i in count:
			var progress := float(i) / count
			phase += TAU * f0 * (1.0 - 0.35 * progress) / RATE
			var s := sin(phase) + 0.6 * sin(phase * 2.0) + 0.35 * sin(phase * 3.0) + 0.3 * rng.randf_range(-1.0, 1.0)
			low += (s - low) * 0.3
			_add(first + i, low * minf(1.0, progress * 25.0) * (1.0 - progress) ** 2 * amp)
		t += rng.randf_range(0.28, 0.45)


## Sifflement de réglage d'une radio (on cherche la station).
func _tuning(time: float, duration: float, amp: float) -> void:
	var first := int(time * RATE)
	var count := int(duration * RATE)
	var phase := 0.0
	for i in count:
		var progress := float(i) / count
		phase += TAU * (lerpf(2600.0, 600.0, progress) + 300.0 * sin(TAU * 1.5 * progress)) / RATE
		_add(first + i, sin(phase) * sin(PI * progress) * amp)


## Discours à la radio : une voix d'homme qui harangue, en syllabes sans mots
## (on ne comprend pas ce qu'il dit), saturée comme dans un petit haut-parleur.
func _radio_speech(time: float, duration: float, amp: float) -> void:
	var t := time
	var end := time + duration
	while t < end - 1.0:
		var f0 := rng.randf_range(125.0, 150.0)  # une phrase, qui descend peu à peu
		for word in rng.randi_range(4, 9):
			if t > end:
				break
			for k in rng.randi_range(1, 3):
				var stress := k == 0 and rng.randf() < 0.5
				t += _syllable(t, f0 * (1.15 if stress else 1.0), amp * (1.0 if stress else 0.75))
			t += rng.randf_range(0.04, 0.12)
			f0 *= 0.985
		t += rng.randf_range(0.5, 1.0)  # il reprend son souffle


## Une syllabe : petit souffle (consonne) puis voyelle (deux formants). Renvoie sa durée.
func _syllable(time: float, f0: float, amp: float) -> float:
	var first := int(time * RATE)
	var consonant := int(rng.randf_range(0.0, 0.035) * RATE)
	var previous := 0.0
	for i in consonant:
		var white := rng.randf_range(-1.0, 1.0)
		_add(first + i, (white - previous) * 0.25 * amp)
		previous = white
	var vowel: Vector2 = VOWELS[rng.randi() % VOWELS.size()]
	var count := int(rng.randf_range(0.09, 0.22) * RATE)
	var start := first + consonant
	var phase := 0.0
	for i in count:
		var progress := float(i) / count
		var f := f0 * (1.0 + 0.06 * sin(PI * progress))
		phase += TAU * f / RATE
		var s := 0.0
		for formant: float in [vowel.x, vowel.y]:
			var width := 90.0 if formant < 1000.0 else 160.0
			var weight := 1.0 if formant < 1000.0 else 0.5
			var center := int(formant / f)
			for k in range(maxi(1, center - 2), center + 3):
				var distance := (k * f - formant) / width
				s += sin(phase * k) * exp(-distance * distance) * weight
		var envelope := minf(1.0, progress * 12.0) * minf(1.0, (1.0 - progress) * 6.0)
		_add(start + i, tanh(s * 1.6) * envelope * amp)
	return (consonant + count) / float(RATE)


## Moteur de camion : ronflement grave et irrégulier ; `rise` 1 = il approche.
func _engine(time: float, duration: float, amp: float, rise: float) -> void:
	var first := int(time * RATE)
	var count := int(duration * RATE)
	var phase := 0.0
	var low := 0.0
	for i in count:
		var t := float(i) / RATE
		var progress := float(i) / count
		var revs := 32.0 + 4.0 * sin(TAU * 0.21 * t) * sin(TAU * 0.07 * t) + 8.0 * progress * rise
		phase += TAU * revs / RATE
		var firing := (0.5 + 0.5 * sin(phase)) ** 3 - 0.31
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.08
		var s := firing * 0.8 + sin(phase * 0.5) * 0.4 + low * (firing + 0.31) * 1.5
		var envelope := minf(1.0, progress * 4.0) * minf(1.0, (1.0 - progress) * 4.0) * lerpf(1.0 - 0.6 * rise, 1.0, progress)
		_add(first + i, s * envelope * amp)


## Rafale d'arme automatique. `distance` 0 = proche (sec), 1 = loin (sourd).
func _burst(time: float, shots: int, amp: float, distance: float) -> void:
	var smooth := lerpf(0.6, 0.12, distance)
	var gain := amp * lerpf(1.0, 0.35, distance)
	var t := time
	for k in shots:
		var g := gain * rng.randf_range(0.75, 1.0)
		_shot(t, smooth, g)
		_shot(t + 0.23, smooth * 0.5, g * 0.3)  # écho sur les arbres
		t += rng.randf_range(0.085, 0.11)


func _shot(time: float, smooth: float, amp: float) -> void:
	var first := int(time * RATE)
	var low := 0.0
	for i in int(0.35 * RATE):
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * smooth
		var body := sin(TAU * 70.0 * t) * exp(-t * 30.0) * 0.6
		_add(first + i, (low * exp(-t * 22.0) * minf(1.0, t / 0.0015) + body) * amp * 2.0)


## Battement de cœur : deux coups sourds (« boum-boum »).
func _heartbeat(time: float, amp: float) -> void:
	_thump(time, amp)
	_thump(time + 0.22, amp * 0.65)


func _thump(time: float, amp: float) -> void:
	var first := int(time * RATE)
	var phase := 0.0
	for i in int(0.25 * RATE):
		var t := float(i) / RATE
		phase += TAU * (48.0 + 20.0 * exp(-t * 30.0)) / RATE
		_add(first + i, sin(phase) * exp(-t * 16.0) * minf(1.0, t / 0.004) * amp)


## Mouche qui tourne : bourdonnement qui s'approche, s'éloigne, change de ton.
func _fly(time: float, duration: float, amp: float) -> void:
	var first := int(time * RATE)
	var count := int(duration * RATE)
	var pitch := rng.randf_range(180.0, 230.0)
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	var phase := 0.0
	for i in count:
		var t := float(i) / RATE
		phase += TAU * pitch * (1.0 + 0.05 * sin(TAU * 0.9 * t + p1)) / RATE
		var s := 0.0
		for k in range(1, 7):
			s += sin(phase * k) / k
		var near := 0.55 + 0.45 * sin(TAU * 0.3 * t + p1) * sin(TAU * 0.7 * t + p2)
		_add(first + i, s * near * sin(PI * float(i) / count) * amp)


## Grognement de Revenant : voix rauque et grave, hachée, un peu étouffée.
func _growl(time: float, duration: float, amp: float) -> void:
	var first := int(time * RATE)
	var count := int(duration * RATE)
	var phase := 0.0
	var low := 0.0
	for i in count:
		var t := float(i) / RATE
		var progress := float(i) / count
		phase += TAU * (78.0 + 10.0 * sin(PI * progress) + 4.0 * sin(TAU * 5.3 * t)) / RATE
		var rough := 0.55 + 0.45 * sin(TAU * 31.0 * t + 2.0 * sin(TAU * 3.1 * t))  # gorge qui racle
		var s := 0.0
		for k in range(1, 12):
			var formant := exp(-pow((k * 80.0 - 560.0) / 260.0, 2.0))
			s += sin(phase * k) * (0.3 + formant) / sqrt(k)
		s += rng.randf_range(-1.0, 1.0) * 0.6  # souffle
		low += (s - low) * 0.35
		_add(first + i, low * rough * sin(PI * progress) ** 0.7 * amp)


## Pas sur la terre sèche : frottement sourd et quelques graviers.
func _step(time: float, amp: float) -> void:
	var first := int(time * RATE)
	var low := 0.0
	for i in int(0.16 * RATE):
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.15
		_add(first + i, low * exp(-t * 28.0) * minf(1.0, t / 0.008) * amp * 2.0)
	for k in rng.randi_range(2, 5):
		_crackle(time + rng.randf_range(0.0, 0.1), amp * rng.randf_range(0.15, 0.35))


## Respiration essoufflée : inspiration brève, expiration plus longue.
func _breath(time: float, amp: float) -> void:
	for part in 2:
		var first := int((time + 0.55 * part) * RATE)
		var count := int((0.45 if part == 0 else 0.75) * RATE)
		var a := 0.0
		var b := 0.0
		for i in count:
			a += (rng.randf_range(-1.0, 1.0) - a) * (0.35 if part == 0 else 0.22)
			b += (a - b) * 0.05
			_add(first + i, (a - b) * sin(PI * float(i) / count) ** 1.5 * amp * (0.8 if part == 0 else 1.0))


## Craquement de braise : petit éclat bref.
func _crackle(time: float, amp: float) -> void:
	var first := int(time * RATE)
	var count := int(rng.randf_range(0.004, 0.015) * RATE)
	var previous := 0.0
	for i in count:
		var white := rng.randf_range(-1.0, 1.0)
		_add(first + i, (white - previous * 0.5) * exp(-float(i) / count * 4.0) * amp)
		previous = white


## Charpente qui cède : craquement sourd, puis éboulement de braises.
func _collapse(time: float, amp: float) -> void:
	_drum_bass(time, amp * 1.4)
	var first := int(time * RATE)
	var count := int(1.6 * RATE)
	var low := 0.0
	for i in count:
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.12
		_add(first + i, low * exp(-t * 2.5) * amp * 2.0)
	for k in 14:
		_crackle(time + rng.randf_range(0.05, 1.4), amp * rng.randf_range(0.4, 0.9))


## Coup de feu très lointain : détonation sourde et son écho.
func _distant_shot(time: float, amp: float) -> void:
	for echo in 2:
		var first := int((time + echo * 0.32) * RATE)
		var count := int(0.5 * RATE)
		var low := 0.0
		var gain := amp * (1.0 if echo == 0 else 0.35)
		for i in count:
			var t := float(i) / RATE
			low += (rng.randf_range(-1.0, 1.0) - low) * 0.18
			_add(first + i, low * exp(-t * 14.0) * minf(1.0, t / 0.002) * gain * 3.0)


## Tourterelle : 5 à 7 roucoulements doux, la voix descend légèrement.
func _dove(time: float, amp: float, pitch: float) -> void:
	var pattern := [0.30, 0.22, 0.38, 0.22, 0.22, 0.30]
	var start := time
	for k in pattern.size():
		var duration: float = pattern[k]
		var base := (520.0 if k == 2 else 470.0) * pitch
		var first := int(start * RATE)
		var count := int(duration * RATE)
		var phase := 0.0
		for i in count:
			var progress := float(i) / count
			phase += TAU * base * (1.0 - 0.12 * progress) / RATE
			var envelope := sin(PI * progress) ** 2
			_add(first + i, (sin(phase) + 0.15 * sin(phase * 2.0)) * envelope * amp)
		start += duration + 0.07


## Petits oiseaux (tisserins) : rafale de pépiements aigus et rapides.
func _chatter(time: float, amp: float) -> void:
	var t := time
	for k in rng.randi_range(6, 16):
		var duration := rng.randf_range(0.025, 0.06)
		var f0 := rng.randf_range(3500.0, 5500.0)
		var f1 := f0 + rng.randf_range(-1500.0, 1500.0)
		var first := int(t * RATE)
		var count := int(duration * RATE)
		var phase := 0.0
		for i in count:
			var progress := float(i) / count
			phase += TAU * lerpf(f0, f1, progress) / RATE
			_add(first + i, sin(phase) * sin(PI * progress) * amp)
		t += duration + rng.randf_range(0.02, 0.09)


## Chant sifflé : quelques notes glissées, avec un léger vibrato.
func _whistle_song(time: float, amp: float) -> void:
	var t := time
	var note := rng.randf_range(1700.0, 2600.0)
	for k in rng.randi_range(3, 5):
		var duration := rng.randf_range(0.12, 0.3)
		var target := clampf(note * rng.randf_range(0.8, 1.25), 1500.0, 3200.0)
		var first := int(t * RATE)
		var count := int(duration * RATE)
		var phase := 0.0
		for i in count:
			var progress := float(i) / count
			var f := lerpf(note, target, progress) * (1.0 + 0.01 * sin(TAU * 7.0 * i / RATE))
			phase += TAU * f / RATE
			_add(first + i, sin(phase) * sin(PI * progress) * amp)
		note = target
		t += duration + rng.randf_range(0.04, 0.12)


## Basse pulsée : son grave et riche (quelques harmoniques), attaque franche.
func _bass_pulse(time: float, f: float, duration: float, amp: float) -> void:
	var first := int(time * RATE)
	var count := int(duration * RATE)
	for i in count:
		var t := float(i) / RATE
		var envelope := minf(1.0, t / 0.005) * exp(-t * 6.0)
		var s := sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.0 * t) + 0.25 * sin(TAU * f * 3.0 * t)
		_add(first + i, s * envelope * amp)


## Accord bref et dissonant (tension).
func _stab(time: float, midis: Array, amp: float) -> void:
	var first := int(time * RATE)
	var count := int(0.35 * RATE)
	for midi in midis:
		var f := _freq(midi)
		for i in count:
			var t := float(i) / RATE
			var s := sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.01 * t)
			_add(first + i, s * exp(-t * 9.0) * minf(1.0, t / 0.003) * amp)


## Montée de souffle (bruit qui s'éclaircit et grossit) avant une reprise.
func _riser(time: float, duration: float, amp: float) -> void:
	var first := int(time * RATE)
	var count := int(duration * RATE)
	var low := 0.0
	for i in count:
		var progress := float(i) / count
		var white := rng.randf_range(-1.0, 1.0)
		low += (white - low) * lerpf(0.02, 0.6, progress)  # de plus en plus clair
		_add(first + i, low * progress * progress * amp)


# --- Outils ----------------------------------------------------------------------

func _start(seconds: float, seed: int) -> void:
	length = int(seconds * RATE)
	buf = PackedFloat32Array()
	buf.resize(length)
	buf.fill(0.0)
	rng.seed = seed


func _add(index: int, value: float) -> void:
	buf[index % length] += value


## Fond continu (vent, feu, grésillement) : calculé 2 s plus long que le
## morceau, puis raccordé en boucle par `_mix_bed`.
func _bed_buffer() -> PackedFloat32Array:
	var temp := PackedFloat32Array()
	temp.resize(length + int(2.0 * RATE))
	return temp


func _mix_bed(temp: PackedFloat32Array) -> void:
	var fade := temp.size() - length
	for i in length:
		var value := temp[i]
		if i < fade:  # fondu enchaîné entre la fin et le début : pas de clic à la boucle
			var w := float(i) / fade
			value = temp[i] * w + temp[length + i] * (1.0 - w)
		buf[i] += value


func _freq(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


## Note de la gamme pentatonique : `degree` 0..∞, 5 degrés par octave.
func _scale_note(degree: int, root: int) -> int:
	return root + PENTA[degree % 5] + 12 * (degree / 5)


## Enregistre le morceau, réglé sur un niveau moyen `target_db` (dBFS) pour que
## les morceaux aient des volumes cohérents entre eux, sans jamais saturer.
func _save(track_name: String, target_db: float) -> void:
	var peak := 0.0
	var energy := 0.0
	for i in length:
		peak = maxf(peak, absf(buf[i]))
		energy += buf[i] * buf[i]
	var rms := sqrt(energy / length)
	var gain := minf(db_to_linear(target_db) / maxf(rms, 0.000001), 0.89 / maxf(peak, 0.0001))
	var data := PackedByteArray()
	data.resize(length * 2)
	for i in length:
		data.encode_s16(i * 2, int(clampf(buf[i] * gain, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	var path := OUT_DIR + track_name + ".wav"
	var error := wav.save_to_wav(path)
	print("%s : %.1f s, %s" % [path, length / float(RATE), "OK" if error == OK else "erreur %d" % error])
