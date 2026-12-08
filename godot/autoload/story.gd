extends Node
## Déroulé de l'histoire. Un chapitre (data/chapitres/*.json) est une suite
## d'étapes : écran de texte, zone jouable… Story les enchaîne avec un fondu
## au noir et sauvegarde automatiquement au début de chaque étape, ce qui
## permet « Continuer » depuis le menu et de recommencer une zone après la mort.

signal step_started(step: Dictionary)
signal step_completed(step: Dictionary)
signal checkpoint_saved

const MAIN_MENU := "res://scenes/main_menu.tscn"
const STEP_SCENES := {
	"text": "res://scenes/text_screen.tscn",
	"zone": "res://scenes/zone.tscn",
}
const CHAPTER_PATH := "res://data/chapitres/chapitre1.json"
const SAVE_VERSION := 1

var save_path := "user://sauvegarde.json"
## false dans les tests : les étapes avancent sans changer de scène
var auto_navigate := true

var chapter: Dictionary = {}
var step_index := -1
## Point de sauvegarde : drapeaux de l'histoire et objectif affiché au début
## de l'étape en cours, ou au dernier point de sauvegarde dans cette étape.
var checkpoint_flags := {}
var checkpoint_objective := ""

var _fade: ColorRect
var _changing_scene := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# La croix de la fenêtre passe aussi par quit_game (pour couper le son proprement)
	get_tree().auto_accept_quit = false
	chapter = load_json(CHAPTER_PATH)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)


static func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Fichier introuvable : %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("JSON invalide : %s" % path)
		return {}
	return parsed


# --- Étapes ------------------------------------------------------------------

func steps() -> Array:
	return chapter.get("steps", [])


func current_step() -> Dictionary:
	if step_index >= 0 and step_index < steps().size():
		return steps()[step_index]
	return {}


func chapter_title() -> String:
	return chapter.get("title", "")


func new_game() -> void:
	GameState.reset()
	_enter_step(0)


func continue_game() -> bool:
	var data := load_save()
	if data.is_empty():
		return false
	GameState.restore(data.get("flags", {}))
	_enter_step(clampi(int(data.get("step", 0)), 0, steps().size() - 1), str(data.get("objective", "")))
	return true


## Appelé par une étape quand elle est finie : passe à la suivante.
func complete_step() -> void:
	var finished := current_step()
	print("[Histoire] Étape terminée : %s" % finished.get("id", "?"))
	step_completed.emit(finished)
	if step_index + 1 >= steps().size():
		print("[Histoire] Fin du chapitre : %s" % chapter_title())
		delete_save()
		step_index = -1
		go_to_main_menu()
		return
	_enter_step(step_index + 1)


## Recommence l'étape en cours depuis son dernier point de sauvegarde.
func restart_step() -> void:
	if step_index < 0:
		# Zone lancée directement depuis l'éditeur : simple rechargement
		if auto_navigate:
			get_tree().paused = false
			get_tree().reload_current_scene()
		return
	GameState.restore(checkpoint_flags)
	_enter_step(step_index, checkpoint_objective)


## Point de sauvegarde au milieu d'une étape (ex. juste après la rencontre avec
## Moussa) : mourir, ou « Continuer » depuis le menu, reprend ici plutôt
## qu'au début de l'étape.
func save_checkpoint() -> void:
	checkpoint_flags = GameState.flags.duplicate(true)
	checkpoint_objective = GameState.objective
	save_game()
	print("[Histoire] Point de sauvegarde (%s)" % current_step().get("id", "?"))
	checkpoint_saved.emit()


## Quitte le jeu proprement : la musique et les sons sont coupés et libérés
## d'abord, sinon le moteur signale un son encore en mémoire à la fermeture.
func quit_game(exit_code := 0) -> void:
	print("[Jeu] Fermeture")
	Music.stop_now()
	Sfx.stop_all()
	# Tous les autres sons du jeu (feux du décor, voix, cris en cours…)
	for type in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
		for node in get_tree().root.find_children("*", type, true, false):
			node.stop()
	# Le moteur audio libère les sons en temps réel : on attend 0,2 s d'horloge
	# (et non de temps de jeu, qui peut être accéléré dans les tests).
	var until := Time.get_ticks_msec() + 200
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	get_tree().quit(exit_code)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


## Vrai pendant un fondu vers une autre scène : la scène qui s'en va ne doit
## plus réagir (pas de dialogue ni de pause qui s'ouvre pendant le fondu).
func is_changing_scene() -> bool:
	return _changing_scene


func go_to_main_menu() -> void:
	if auto_navigate:
		_change_scene(MAIN_MENU)


func _enter_step(index: int, objective := "") -> void:
	step_index = index
	checkpoint_flags = GameState.flags.duplicate(true)
	checkpoint_objective = objective
	save_game()
	var step := current_step()
	print("[Histoire] Étape %d/%d : %s" % [index + 1, steps().size(), step.get("id", "?")])
	step_started.emit(step)
	if auto_navigate:
		_change_scene(STEP_SCENES.get(step.get("type", ""), MAIN_MENU))


func _change_scene(path: String) -> void:
	if _changing_scene:
		return
	_changing_scene = true
	var fade_out := create_tween()
	fade_out.tween_property(_fade, "color:a", 1.0, 0.45)
	await fade_out.finished
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var fade_in := create_tween()
	fade_in.tween_property(_fade, "color:a", 0.0, 0.6)
	_changing_scene = false


# --- Sauvegarde --------------------------------------------------------------

func save_game() -> void:
	var data := {
		"version": SAVE_VERSION,
		"chapter": chapter.get("id", ""),
		"step": step_index,
		"step_id": current_step().get("id", ""),
		"flags": checkpoint_flags,
		"objective": checkpoint_objective,
		"saved_at": Time.get_datetime_string_from_system(),
	}
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("Impossible d'écrire la sauvegarde : %s" % save_path)
		return
	file.store_string(JSON.stringify(data, "\t"))


func load_save() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("version", 0)) != SAVE_VERSION:
		return {}
	return parsed


func has_save() -> bool:
	return not load_save().is_empty()


func delete_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
