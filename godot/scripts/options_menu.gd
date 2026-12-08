class_name OptionsMenu
extends Control
## Panneau d'options, utilisé par le menu principal et le menu pause.
## Tout se règle au clavier, à la souris ou à la manette (croix / stick pour
## choisir et régler, Rond / Échap pour revenir). Chaque changement est
## appliqué tout de suite et enregistré à la fermeture.

signal closed

var _sliders := {}       ## propriété de Settings -> HSlider
var _value_labels := {}  ## propriété de Settings -> Label affichant la valeur
var _checks := {}        ## propriété de Settings -> CheckButton
var _first_control: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build()


func open() -> void:
	_refresh()
	visible = true
	_first_control.grab_focus()


func close() -> void:
	visible = false
	Settings.save_settings()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	for property: String in _sliders:
		(_sliders[property] as HSlider).set_value_no_signal(Settings.get(property))
		_update_value_label(property)
	for property: String in _checks:
		(_checks[property] as CheckButton).set_pressed_no_signal(Settings.get(property))


func _on_slider_changed(value: float, property: String) -> void:
	Settings.set(property, value)
	_update_value_label(property)
	Settings.apply()


func _on_check_toggled(pressed: bool, property: String) -> void:
	Settings.set(property, pressed)
	Settings.apply()


func _reset_defaults() -> void:
	Settings.reset_to_defaults()
	Settings.apply()
	_refresh()


func _update_value_label(property: String) -> void:
	var value: float = Settings.get(property)
	var label: Label = _value_labels[property]
	label.text = "%d %%" % roundi(value * 100.0) if property.ends_with("_volume") else "× %.1f" % value


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.85)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel_box())
	UI.place(panel, Control.PRESET_CENTER, -420, -340, 420, 340)
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)

	var title := UI.label("OPTIONS", 40, UI.OCHRE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 14)
	column.add_child(grid)

	_first_control = _add_slider(grid, "Sensibilité souris", "mouse_sensitivity", 0.2, 3.0, 0.1)
	_add_slider(grid, "Sensibilité manette", "stick_sensitivity", 0.2, 3.0, 0.1)
	_add_check(grid, "Inverser l'axe vertical", "invert_y")
	_add_slider(grid, "Volume général", "master_volume", 0.0, 1.0, 0.05)
	_add_slider(grid, "Musique", "music_volume", 0.0, 1.0, 0.05)
	_add_slider(grid, "Effets sonores", "effects_volume", 0.0, 1.0, 0.05)
	_add_slider(grid, "Voix", "voice_volume", 0.0, 1.0, 0.05)
	_add_check(grid, "Balancement de la caméra", "head_bob")
	_add_check(grid, "Plein écran", "fullscreen")

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	buttons.add_child(UI.button("Valeurs par défaut", _reset_defaults, 20))
	buttons.add_child(UI.button("Retour", close, 20))
	column.add_child(buttons)


func _add_slider(grid: GridContainer, text: String, property: String, min_value: float, max_value: float, step: float) -> HSlider:
	grid.add_child(UI.label(text, 22))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.custom_minimum_size = Vector2(300, 28)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_ALL
	slider.value_changed.connect(_on_slider_changed.bind(property))
	row.add_child(slider)
	var value_label := UI.label("", 20, UI.OCHRE)
	value_label.custom_minimum_size = Vector2(70, 0)
	row.add_child(value_label)
	grid.add_child(row)
	_sliders[property] = slider
	_value_labels[property] = value_label
	return slider


func _add_check(grid: GridContainer, text: String, property: String) -> CheckButton:
	grid.add_child(UI.label(text, 22))
	var check := CheckButton.new()
	check.focus_mode = Control.FOCUS_ALL
	check.toggled.connect(_on_check_toggled.bind(property))
	grid.add_child(check)
	_checks[property] = check
	return check
