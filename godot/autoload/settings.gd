extends Node
## Options du joueur (sensibilité, axe inversé, volumes, plein écran),
## enregistrées dans user://options.cfg et rechargées à chaque lancement.
## Crée aussi les pistes audio « Musique » et « Effets », réglables à part.

signal changed

const MUSIC_BUS := "Musique"
const EFFECTS_BUS := "Effets"
const VOICE_BUS := "Voix"

var path := "user://options.cfg"

var mouse_sensitivity := 1.0  ## multiplicateur, 0.2 à 3
var stick_sensitivity := 1.0  ## multiplicateur, 0.2 à 3
var invert_y := false
var master_volume := 0.8      ## 0 à 1
var music_volume := 0.7       ## 0 à 1
var effects_volume := 1.0     ## 0 à 1
var voice_volume := 1.0       ## 0 à 1
var head_bob := true          ## balancement de la caméra en marchant
var fullscreen := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _ensure_bus(MUSIC_BUS):
		# Réglage piloté par Music pour baisser la musique pendant les dialogues
		AudioServer.add_bus_effect(AudioServer.get_bus_index(MUSIC_BUS), AudioEffectAmplify.new())
	_ensure_bus(EFFECTS_BUS)
	if _ensure_bus(VOICE_BUS):
		_add_voice_effects()
	load_settings()
	apply()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	mouse_sensitivity = config.get_value("controles", "sensibilite_souris", mouse_sensitivity)
	stick_sensitivity = config.get_value("controles", "sensibilite_manette", stick_sensitivity)
	invert_y = config.get_value("controles", "inverser_axe_vertical", invert_y)
	master_volume = config.get_value("audio", "volume", master_volume)
	music_volume = config.get_value("audio", "musique", music_volume)
	effects_volume = config.get_value("audio", "effets", effects_volume)
	voice_volume = config.get_value("audio", "voix", voice_volume)
	head_bob = config.get_value("affichage", "balancement", head_bob)
	fullscreen = config.get_value("affichage", "plein_ecran", fullscreen)


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("controles", "sensibilite_souris", mouse_sensitivity)
	config.set_value("controles", "sensibilite_manette", stick_sensitivity)
	config.set_value("controles", "inverser_axe_vertical", invert_y)
	config.set_value("audio", "volume", master_volume)
	config.set_value("audio", "musique", music_volume)
	config.set_value("audio", "effets", effects_volume)
	config.set_value("audio", "voix", voice_volume)
	config.set_value("affichage", "balancement", head_bob)
	config.set_value("affichage", "plein_ecran", fullscreen)
	config.save(path)


## Applique les options au moteur (volumes, mode de fenêtre) et prévient le jeu.
func apply() -> void:
	_set_bus_volume("Master", master_volume)
	_set_bus_volume(MUSIC_BUS, music_volume)
	_set_bus_volume(EFFECTS_BUS, effects_volume)
	_set_bus_volume(VOICE_BUS, voice_volume)
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
	changed.emit()


func reset_to_defaults() -> void:
	mouse_sensitivity = 1.0
	stick_sensitivity = 1.0
	invert_y = false
	master_volume = 0.8
	music_volume = 0.7
	effects_volume = 1.0
	voice_volume = 1.0
	head_bob = true
	fullscreen = false


## Crée la piste audio si elle n'existe pas. Renvoie true si elle vient d'être créée.
func _ensure_bus(bus_name: String) -> bool:
	if AudioServer.get_bus_index(bus_name) != -1:
		return false
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")
	return true


## Traitement des voix off enregistrées au micro, pour un rendu « film » :
## coupe le grave du micro (souffle, chocs), donne de la présence, égalise
## le volume, et ajoute un peu d'espace (village en plein air).
func _add_voice_effects() -> void:
	var index := AudioServer.get_bus_index(VOICE_BUS)
	var low_cut := AudioEffectHighPassFilter.new()
	low_cut.cutoff_hz = 90.0
	AudioServer.add_bus_effect(index, low_cut)
	var presence := AudioEffectEQ6.new()
	presence.set_band_gain_db(0, -2.0)  # 32 Hz
	presence.set_band_gain_db(1, -1.0)  # 100 Hz
	presence.set_band_gain_db(3, 1.0)   # 1 kHz
	presence.set_band_gain_db(4, 3.0)   # 3,2 kHz : intelligibilité
	presence.set_band_gain_db(5, 1.5)   # 10 kHz : air
	AudioServer.add_bus_effect(index, presence)
	var compressor := AudioEffectCompressor.new()
	compressor.threshold = -20.0
	compressor.ratio = 3.0
	compressor.attack_us = 5000.0
	compressor.release_ms = 120.0
	compressor.gain = 5.0
	AudioServer.add_bus_effect(index, compressor)
	var room := AudioEffectReverb.new()
	room.room_size = 0.25
	room.damping = 0.7
	room.wet = 0.08
	room.dry = 1.0
	AudioServer.add_bus_effect(index, room)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(index, limiter)


func _set_bus_volume(bus_name: String, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index != -1:
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))
