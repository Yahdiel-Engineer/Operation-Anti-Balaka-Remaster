extends CanvasLayer
## Interface en jeu : santé, munitions, viseur, objectif, touche d'interaction,
## flash de dégâts et messages au centre de l'écran.

const OCHRE := UI.OCHRE


class Crosshair extends Control:
	var color := Color(1, 1, 1, 0.9)

	func _draw() -> void:
		var c := size / 2.0
		var gap := 5.0
		var arm := 9.0
		draw_line(c + Vector2(-gap - arm, 0), c + Vector2(-gap, 0), color, 2.0)
		draw_line(c + Vector2(gap, 0), c + Vector2(gap + arm, 0), color, 2.0)
		draw_line(c + Vector2(0, -gap - arm), c + Vector2(0, -gap), color, 2.0)
		draw_line(c + Vector2(0, gap), c + Vector2(0, gap + arm), color, 2.0)
		draw_circle(c, 1.3, color)


var _player: Player
var _root: Control
var _damage_flash: ColorRect
var _crosshair: Crosshair
var _objective_label: Label
var _health_label: Label
var _health_bar: ProgressBar
var _ammo_box: VBoxContainer
var _ammo_label: Label
var _reload_label: Label
var _prompt_label: Label
var _center_title: Label
var _center_subtitle: Label
var _toast_label: Label
var _toast_queue: Array[String] = []
var _toast_busy := false
var _prompt_text := ""


func _ready() -> void:
	layer = 5
	_build()
	GameState.objective_changed.connect(_on_objective_changed)
	GameInput.device_changed.connect(func(_pad: bool) -> void: _refresh_prompt())
	GameInput.gamepad_connection_changed.connect(func(connected: bool, pad_name: String) -> void:
		show_toast(("Manette branchée : %s" if connected else "Manette débranchée (%s)") % pad_name))


func bind_player(player: Player) -> void:
	_player = player
	player.health_changed.connect(_on_health_changed)
	player.damaged.connect(_on_damaged)
	player.ammo_changed.connect(_on_ammo_changed)
	player.reload_state_changed.connect(_on_reload_state_changed)
	player.hit_confirmed.connect(_on_hit_confirmed)
	player.interact_target_changed.connect(_on_interact_target_changed)
	player.armed_changed.connect(_on_armed_changed)
	_on_health_changed(player.health, player.max_health)
	_on_ammo_changed(player.in_mag, player.reserve_ammo)
	_on_armed_changed(player.armed)


func _on_armed_changed(armed: bool) -> void:
	_ammo_box.visible = armed


## Grand message au centre de l'écran (fin de zone, etc.).
func show_message(title: String, subtitle := "") -> void:
	_center_title.text = title
	_center_subtitle.text = subtitle
	for label: Label in [_center_title, _center_subtitle]:
		label.modulate.a = 0.0
		label.visible = true
		create_tween().tween_property(label, "modulate:a", 1.0, 0.8)


## Petit message en haut de l'écran qui disparaît tout seul. Plusieurs messages
## à la suite s'affichent l'un après l'autre.
func show_toast(text: String) -> void:
	_toast_queue.append(text)
	if not _toast_busy:
		_next_toast()


func _next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	_toast_label.text = _toast_queue.pop_front()
	_toast_label.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(2.5)
	tween.tween_property(_toast_label, "modulate:a", 0.0, 0.5)
	tween.tween_callback(_next_toast)


func get_toast_text() -> String:
	return _toast_label.text


func show_death() -> void:
	_crosshair.visible = false
	_prompt_label.text = ""
	create_tween().tween_property(_damage_flash, "color", Color(0.25, 0.0, 0.0, 0.7), 1.0)
	show_message("STANLEY EST TOMBÉ", "Nouvelle tentative…")


func get_objective_text() -> String:
	return _objective_label.text


func get_prompt_text() -> String:
	return _prompt_label.text


# --- Réactions aux signaux ---------------------------------------------------

func _on_objective_changed(text: String) -> void:
	_objective_label.text = text
	_objective_label.modulate = OCHRE
	create_tween().tween_property(_objective_label, "modulate", Color.WHITE, 1.2)


func _on_health_changed(current: int, maximum: int) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current
	_health_label.text = "SANTÉ  %d" % current


func _on_damaged(_amount: int) -> void:
	_damage_flash.color = Color(0.7, 0.0, 0.0, 0.45)
	create_tween().tween_property(_damage_flash, "color:a", 0.0, 0.5)


func _on_ammo_changed(in_mag: int, reserve: int) -> void:
	_ammo_label.text = "%d / %d" % [in_mag, reserve]


func _on_reload_state_changed(reloading: bool) -> void:
	_reload_label.text = "RECHARGEMENT…" if reloading else ""


func _on_hit_confirmed() -> void:
	_crosshair.color = Color(1.0, 0.25, 0.15)
	_crosshair.queue_redraw()
	var tween := create_tween()
	tween.tween_interval(0.1)
	tween.tween_callback(func() -> void:
		_crosshair.color = Color(1, 1, 1, 0.9)
		_crosshair.queue_redraw())


func _on_interact_target_changed(label: String) -> void:
	_prompt_text = label
	_refresh_prompt()


func _refresh_prompt() -> void:
	if _prompt_text.is_empty():
		_prompt_label.text = ""
	else:
		_prompt_label.text = "%s  %s" % [GameInput.prompt("interact"), _prompt_text]


# --- Construction de l'interface ---------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_damage_flash = ColorRect.new()
	_damage_flash.color = Color(0.7, 0.0, 0.0, 0.0)
	_damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_damage_flash)

	_crosshair = Crosshair.new()
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_crosshair, Control.PRESET_CENTER, -20, -20, 20, 20)
	_root.add_child(_crosshair)

	# Objectif (haut gauche)
	var objective_box := VBoxContainer.new()
	_place(objective_box, Control.PRESET_TOP_LEFT, 32, 28, 900, 120)
	objective_box.add_child(_label("OBJECTIF", 18, OCHRE))
	_objective_label = _label("", 26)
	objective_box.add_child(_objective_label)
	_root.add_child(objective_box)

	# Santé (bas gauche)
	var health_box := VBoxContainer.new()
	_place(health_box, Control.PRESET_BOTTOM_LEFT, 32, -96, 372, -32)
	_health_label = _label("SANTÉ", 22)
	health_box.add_child(_health_label)
	_health_bar = ProgressBar.new()
	_health_bar.show_percentage = false
	_health_bar.custom_minimum_size = Vector2(340, 16)
	_health_bar.add_theme_stylebox_override("background", _box(Color(0, 0, 0, 0.55)))
	_health_bar.add_theme_stylebox_override("fill", _box(Color(0.75, 0.12, 0.1)))
	health_box.add_child(_health_bar)
	_root.add_child(health_box)

	# Munitions (bas droite)
	_ammo_box = VBoxContainer.new()
	_place(_ammo_box, Control.PRESET_BOTTOM_RIGHT, -372, -132, -32, -32)
	_reload_label = _label("", 18, OCHRE)
	var weapon_label := _label("AK-47", 18, OCHRE)
	_ammo_label = _label("", 40)
	for label: Label in [_reload_label, weapon_label, _ammo_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_ammo_box.add_child(label)
	_root.add_child(_ammo_box)

	# Touche d'interaction (sous le viseur)
	_prompt_label = _label("", 24)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_prompt_label, Control.PRESET_CENTER, -400, 60, 400, 100)
	_root.add_child(_prompt_label)

	# Message éphémère (manette branchée, etc.)
	_toast_label = _label("", 22, OCHRE)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_toast_label, Control.PRESET_CENTER_TOP, -500, 28, 500, 64)
	_root.add_child(_toast_label)

	# Messages au centre
	_center_title = _label("", 56, OCHRE)
	_center_subtitle = _label("", 26)
	for label: Label in [_center_title, _center_subtitle]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.visible = false
		_root.add_child(label)
	_place(_center_title, Control.PRESET_CENTER, -700, -190, 700, -120)
	_place(_center_subtitle, Control.PRESET_CENTER, -700, -112, 700, -72)


func _place(control: Control, preset: Control.LayoutPreset, left: float, top: float, right: float, bottom: float) -> void:
	control.set_anchors_preset(preset)
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom


func _label(text: String, font_size: int, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 6)
	return label


func _box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(3)
	return box
