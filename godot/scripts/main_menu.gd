extends Node3D
## Menu principal : le village tourne lentement en fond, au crépuscule.
## Continuer (si une sauvegarde existe), Nouvelle partie, Options, Quitter.
## Se pilote entièrement à la manette.

const ORBIT_RADIUS := 26.0
const ORBIT_HEIGHT := 9.0
const ORBIT_SPEED := 0.04  ## radians par seconde

@onready var level: Level = $Level
@onready var camera: Camera3D = $Camera3D

var _angle := 0.6
var _center := Vector3.ZERO
var _menu: VBoxContainer
var _continue_button: Button
var _new_button: Button
var _options_button: Button
var _save_label: Label
var _confirm: Control
var _confirm_no: Button
var _options: OptionsMenu


func _ready() -> void:
	get_tree().paused = false
	GameInput.set_mouse_captured(false)
	level.build()
	Music.play("theme")
	_center = Vector3(level.width * Level.TILE / 2.0, 0.0, level.height * Level.TILE / 2.0)
	_build_ui()
	refresh()


func _process(delta: float) -> void:
	_angle += delta * ORBIT_SPEED
	camera.position = _center + Vector3(cos(_angle) * ORBIT_RADIUS, ORBIT_HEIGHT, sin(_angle) * ORBIT_RADIUS)
	camera.look_at(_center + Vector3(0.0, 1.5, 0.0))


## Met à jour « Continuer » selon la sauvegarde et donne le focus au premier bouton.
func refresh() -> void:
	var save := Story.load_save()
	_continue_button.visible = not save.is_empty()
	_save_label.visible = not save.is_empty()
	if not save.is_empty():
		_save_label.text = "Reprendre : %s" % _step_title(str(save.get("step_id", "")))
	(_continue_button if _continue_button.visible else _new_button).grab_focus()


func _step_title(step_id: String) -> String:
	for step: Dictionary in Story.steps():
		if step.get("id") == step_id:
			if step.get("type") == "zone":
				return Story.load_json(step.get("mission", "")).get("title", step_id)
			return step_id.capitalize()
	return step_id


func _on_continue() -> void:
	print("[Menu] Continuer")
	Story.continue_game()


func _on_new_game() -> void:
	if Story.has_save():
		_show_confirm(true)
	else:
		_start_new_game()


func _start_new_game() -> void:
	print("[Menu] Nouvelle partie")
	Story.new_game()


func _show_confirm(open: bool) -> void:
	_confirm.visible = open
	_menu.visible = not open
	if open:
		_confirm_no.grab_focus()
	else:
		_new_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _confirm.visible and event.is_action_pressed("ui_cancel"):
		_show_confirm(false)
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	# Assombrit le côté gauche pour que le texte reste lisible
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0.85))
	gradient.set_color(1, Color(0, 0, 0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(1, 0)
	var shade := TextureRect.new()
	shade.texture = texture
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(shade, Control.PRESET_LEFT_WIDE, 0, 0, 900, 0)
	root.add_child(shade)

	var column := VBoxContainer.new()
	UI.place(column, Control.PRESET_CENTER_LEFT, 110, -300, 620, 330)
	column.add_theme_constant_override("separation", 10)
	root.add_child(column)

	column.add_child(UI.label("OPÉRATION", 34, UI.TEXT))
	column.add_child(UI.label("ANTI-BALAKA", 72, UI.OCHRE))
	column.add_child(UI.label(Story.chapter_title(), 24, UI.MUTED))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	column.add_child(spacer)

	_menu = VBoxContainer.new()
	_menu.custom_minimum_size = Vector2(380, 0)
	_menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_menu.add_theme_constant_override("separation", 12)
	column.add_child(_menu)
	_continue_button = UI.button("Continuer", _on_continue)
	_save_label = UI.label("", 16, UI.MUTED)
	_new_button = UI.button("Nouvelle partie", _on_new_game)
	_options_button = UI.button("Options", func() -> void: _options.open())
	_menu.add_child(_continue_button)
	_menu.add_child(_save_label)
	_menu.add_child(_new_button)
	_menu.add_child(_options_button)
	_menu.add_child(UI.button("Quitter", Story.quit_game))

	# Confirmation avant d'écraser une partie en cours
	_confirm = VBoxContainer.new()
	_confirm.custom_minimum_size = Vector2(380, 0)
	_confirm.add_theme_constant_override("separation", 12)
	_confirm.visible = false
	column.add_child(_confirm)
	var question := UI.label("Une partie est en cours.\nRecommencer depuis le début ?", 22)
	_confirm.add_child(question)
	_confirm.add_child(UI.button("Oui, nouvelle partie", _start_new_game))
	_confirm_no = UI.button("Non", func() -> void: _show_confirm(false))
	_confirm.add_child(_confirm_no)

	var version := UI.label("Prototype · Godot 4.7", 16, UI.MUTED)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.place(version, Control.PRESET_BOTTOM_RIGHT, -400, -50, -30, -24)
	root.add_child(version)

	_options = OptionsMenu.new()
	_options.closed.connect(func() -> void: _options_button.grab_focus())
	root.add_child(_options)
