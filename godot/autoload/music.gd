extends Node
## Musique du jeu : un morceau par ambiance (thème, exploration, combat),
## joué en boucle, avec un fondu enchaîné quand l'ambiance change.
## Les morceaux sont dans assets/musique/ (composés par tools/generate_music.gd ;
## on peut les remplacer par de vrais enregistrements du même nom, en .wav ou .ogg).

const FOLDER := "res://assets/musique/"
const FADE_TIME := 1.6
const SILENT_DB := -60.0
const DUCKED_DB := -11.0  ## volume de la musique pendant les dialogues

var current := ""  ## morceau en cours ("" = silence)
## Morceaux lancés, du plus ancien au plus récent (utile pour les tests)
var history: Array[String] = []
## false dans les tests rapides : on suit quel morceau devrait jouer, sans
## lancer le son (des dizaines de changements par seconde ne servent à rien)
var playback_enabled := true

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _tween: Tween
var _ducked := false
var _duck_target := 0.0
var _duck_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # continue pendant la pause et les dialogues
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = Settings.MUSIC_BUS
		player.volume_db = SILENT_DB
		add_child(player)
		_players.append(player)


## Coupe la musique immédiatement (sans fondu) et libère les morceaux.
## Appelé avant de quitter le jeu (voir Story.quit_game).
func stop_now() -> void:
	current = ""
	if _tween:
		_tween.kill()
	for player in _players:
		player.stop()
		player.stream = null


## Baisse la musique de `depth_db` (dialogue, narration) ou la remet à son
## volume normal. Agit sur un réglage de la piste « Musique », indépendant des
## fondus entre morceaux : un changement de morceau pendant un dialogue reste
## bien baissé.
func set_ducked(ducked: bool, depth_db := DUCKED_DB) -> void:
	var target := depth_db if ducked else 0.0
	if ducked == _ducked and is_equal_approx(target, _duck_target):
		return
	_ducked = ducked
	_duck_target = target
	var amplify := _duck_effect()
	if amplify == null:
		return
	if _duck_tween:
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_property(amplify, "volume_db", target, 0.6)


func is_ducked() -> bool:
	return _ducked


func duck_volume_db() -> float:
	var amplify := _duck_effect()
	return amplify.volume_db if amplify else 0.0


func _duck_effect() -> AudioEffectAmplify:
	var bus := AudioServer.get_bus_index(Settings.MUSIC_BUS)
	if bus == -1 or AudioServer.get_bus_effect_count(bus) == 0:
		return null
	return AudioServer.get_bus_effect(bus, 0) as AudioEffectAmplify


func has_track(track: String) -> bool:
	return not _track_path(track).is_empty()


## Passe au morceau `track` en fondu. Rien ne change si c'est déjà lui.
func play(track: String) -> void:
	if track == current:
		return
	var path := _track_path(track)
	if path.is_empty():
		push_warning("[Musique] Morceau introuvable : %s" % track)
		stop()
		return
	var stream: AudioStream = load(path)
	_make_loop(stream)
	current = track
	history.append(track)
	if history.size() > 20:
		history.remove_at(0)
	print("[Musique] %s" % track)
	if not playback_enabled:
		return
	var old := _players[_active]
	_active = 1 - _active
	var new := _players[_active]
	new.stream = stream
	new.volume_db = SILENT_DB
	new.play()
	_crossfade(new, old)


func stop() -> void:
	current = ""
	_crossfade(null, _players[_active])


func _crossfade(fade_in: AudioStreamPlayer, fade_out: AudioStreamPlayer) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	if fade_in:
		_tween.tween_property(fade_in, "volume_db", 0.0, FADE_TIME).set_ease(Tween.EASE_OUT)
	if fade_out and fade_out.playing:
		_tween.tween_property(fade_out, "volume_db", SILENT_DB, FADE_TIME).set_ease(Tween.EASE_IN)
		_tween.chain().tween_callback(fade_out.stop)


func _track_path(track: String) -> String:
	for extension: String in ["ogg", "wav"]:
		var path := FOLDER + track + "." + extension
		if ResourceLoader.exists(path):
			return path
	return ""


func _make_loop(stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
