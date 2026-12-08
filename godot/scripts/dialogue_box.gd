extends CanvasLayer
## Boîte de dialogue : lit un fichier JSON de data/dialogues/, affiche le texte
## lettre par lettre et propose des choix (clavier, souris ou manette).
## Le jeu est mis en pause pendant la discussion.
##
## Format d'un fichier :
## {
##   "start": "id_du_premier_noeud",
##   "nodes": {
##     "id": { "speaker": "Nom", "text": "…", "next": "autre_id" | "end",
##             "set": {"drapeau": valeur}, "action": "nom_action",
##             "anim": "crie" (animation du personnage pendant la réplique),
##             "choices": [ {"text": "…", "next": "id", "set": {...}, "action": "…"} ] }
##   }
## }

signal dialogue_started(id: String)
signal dialogue_finished(id: String)
## À chaque réplique : permet au personnage qui parle de jouer son animation
signal line_shown(line: Dictionary)
## Le personnage a fini de dire sa réplique (fin de la voix off, ou du texte
## qui s'écrit s'il n'y a pas de voix) : il peut s'arrêter de gesticuler.
signal speaking_finished(line: Dictionary)

const DIALOGUE_DIR := "res://data/dialogues/"
const CHARS_PER_SECOND := 45.0
const OCHRE := Color(0.93, 0.66, 0.3)

var active := false
var current_id := ""
## Dossier des voix off (modifiable pour les tests)
var voice_root := Voice.ROOT

var _data: Dictionary = {}
var _node: Dictionary = {}
var _typing := false
var _speaking := false
var _tween: Tween
var _voice: AudioStreamPlayer

var _panel: PanelContainer
var _speaker: Label
var _text: RichTextLabel
var _choices: VBoxContainer
var _hint: Label


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_panel.visible = false
	_voice = AudioStreamPlayer.new()
	_voice.bus = Settings.VOICE_BUS
	_voice.finished.connect(_end_speaking)
	add_child(_voice)


static func load_dialogue(id: String) -> Dictionary:
	var path := DIALOGUE_DIR + id + ".json"
	if not FileAccess.file_exists(path):
		push_error("Dialogue introuvable : %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("nodes"):
		push_error("Dialogue mal formé : %s" % path)
		return {}
	return parsed


func start(id: String) -> bool:
	var data := load_dialogue(id)
	if data.is_empty():
		return false
	_data = data
	current_id = id
	active = true
	_panel.visible = true
	get_tree().paused = true
	GameInput.set_mouse_captured(false)
	Music.set_ducked(true)  # la musique s'efface derrière la discussion
	print("[Dialogue] Début : %s" % id)
	dialogue_started.emit(id)
	_show_node(str(data.get("start", "")))
	return true


## Passe à la suite (ou affiche tout le texte d'un coup s'il est en train de s'écrire).
func advance() -> void:
	if not active:
		return
	if _typing:
		_complete_typing()
	elif not has_choices():
		_show_node(str(_node.get("next", "end")))


func choose(index: int) -> void:
	if not active or not has_choices():
		return
	if _typing:
		_complete_typing()
	var choices: Array = _node["choices"]
	if index < 0 or index >= choices.size():
		return
	var choice: Dictionary = choices[index]
	print("[Dialogue] Choix %d : %s" % [index + 1, choice.get("text", "")])
	_apply_effects(choice)
	_show_node(str(choice.get("next", "end")))


func has_choices() -> bool:
	return _node.has("choices") and not (_node["choices"] as Array).is_empty()


func is_typing() -> bool:
	return _typing


func is_speaking() -> bool:
	return _speaking


func is_voice_playing() -> bool:
	return _voice.playing


func current_text() -> String:
	return _text.text


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	var accept := event.is_action_pressed("ui_accept") or event.is_action_pressed("interact")
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if accept or click:
		if _typing or not has_choices():
			advance()
		get_viewport().set_input_as_handled()


func _show_node(node_id: String) -> void:
	var nodes: Dictionary = _data["nodes"]
	if node_id == "end" or not nodes.has(node_id):
		_finish()
		return
	_end_speaking()
	_voice.stop()
	_node = nodes[node_id]
	_apply_effects(_node)
	_speaker.text = str(_node.get("speaker", ""))
	_text.text = str(_node.get("text", ""))
	_text.visible_ratio = 0.0
	_clear_choices()
	_hint.text = ""
	_typing = true
	_speaking = true
	line_shown.emit(_node)
	# Voix off : le texte s'écrit au rythme de la voix ; sinon à vitesse de lecture
	var duration := maxf(0.05, _text.text.length() / CHARS_PER_SECOND)
	var voice := Voice.find(voice_root, current_id, node_id)
	if voice:
		_voice.stream = voice
		_voice.play()
		duration = clampf(voice.get_length() * 0.9, 0.3, 30.0)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_text, "visible_ratio", 1.0, duration)
	_tween.finished.connect(_complete_typing)


func _complete_typing() -> void:
	if not _typing:
		return
	_typing = false
	if _tween:
		_tween.kill()
	_text.visible_ratio = 1.0
	if not _voice.playing:
		_end_speaking()  # pas de voix (ou déjà finie) : la réplique est dite
	if has_choices():
		var choices: Array = _node["choices"]
		for i in choices.size():
			var button := Button.new()
			button.text = "%d.  %s" % [i + 1, str((choices[i] as Dictionary).get("text", "…"))]
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.add_theme_font_size_override("font_size", 22)
			button.pressed.connect(choose.bind(i))
			_choices.add_child(button)
		(_choices.get_child(0) as Button).grab_focus()
		_hint.text = "Choisis ta réponse, puis %s Valider" % GameInput.prompt("accept")
	else:
		_hint.text = "%s  Continuer" % GameInput.prompt("accept")


func _apply_effects(entry: Dictionary) -> void:
	var flags: Dictionary = entry.get("set", {})
	for flag: String in flags:
		GameState.set_flag(flag, flags[flag])
	var action: Variant = entry.get("action")
	if action is String:
		GameState.request_action(action)
	elif action is Array:
		for a: String in action:
			GameState.request_action(a)


## La réplique est dite : prévient le personnage qui parle (une seule fois).
func _end_speaking() -> void:
	if not _speaking:
		return
	_speaking = false
	speaking_finished.emit(_node)


func _finish() -> void:
	_voice.stop()
	_end_speaking()
	Music.set_ducked(false)
	active = false
	_typing = false
	_panel.visible = false
	_clear_choices()
	get_tree().paused = false
	GameInput.set_mouse_captured(true)
	print("[Dialogue] Fin : %s" % current_id)
	dialogue_finished.emit(current_id)


func _clear_choices() -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_left = 140
	_panel.offset_right = -140
	_panel.offset_top = -300
	_panel.offset_bottom = -40
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.03, 0.9)
	style.border_color = OCHRE
	style.border_width_top = 3
	style.set_corner_radius_all(6)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)

	_speaker = Label.new()
	_speaker.add_theme_font_size_override("font_size", 26)
	_speaker.add_theme_color_override("font_color", OCHRE)
	column.add_child(_speaker)

	_text = RichTextLabel.new()
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(0, 70)
	_text.add_theme_font_size_override("normal_font_size", 24)
	column.add_child(_text)

	_choices = VBoxContainer.new()
	column.add_child(_choices)

	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	column.add_child(_hint)
