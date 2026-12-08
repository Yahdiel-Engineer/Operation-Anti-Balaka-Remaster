extends CanvasLayer
## Menu pause (Échap, Start ou Options) : reprendre, options, recommencer la
## zone, menu principal, quitter ; avec le rappel des commandes adapté à la
## manette branchée.

## [libellé, action dans GameInput.PROMPTS]
const CONTROL_ROWS := [
	["Se déplacer", "move"], ["Regarder", "look"], ["Tirer", "fire"],
	["Recharger", "reload"], ["Parler", "interact"], ["Sauter", "jump"],
	["Courir", "sprint"], ["Pause", "pause"],
]

var is_open := false
var dialogue_box: Node = null
var player: Player = null
var hud: CanvasLayer = null  ## masqué pendant la pause

var _root: Control
var _resume_button: Button
var _options_button: Button
var _options: OptionsMenu
var _pad_header: Label
var _pad_labels: Array[Label] = []


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _options.visible:
		return  # le panneau d'options gère lui-même Retour
	if event.is_action_pressed("pause") or (is_open and event.is_action_pressed("ui_cancel")):
		if is_open:
			close()
		elif _can_open():
			open()
		else:
			return
		get_viewport().set_input_as_handled()


func _can_open() -> bool:
	if Story.is_changing_scene():
		return false
	if dialogue_box and dialogue_box.get("active"):
		return false
	if player and player.is_dead:
		return false
	return true


func open() -> void:
	is_open = true
	_refresh_controls()
	_root.visible = true
	if hud:
		hud.visible = false
	get_tree().paused = true
	GameInput.set_mouse_captured(false)
	_resume_button.grab_focus()
	print("[Menu] Pause")


func close() -> void:
	is_open = false
	_root.visible = false
	if hud:
		hud.visible = true
	get_tree().paused = false
	GameInput.set_mouse_captured(true)
	if player:
		player.block_actions(0.3)  # Croix/A ferme le menu : ne pas sauter dans la foulée


func open_options() -> void:
	_options.open()


func _restart() -> void:
	print("[Menu] Recommencer la zone")
	Story.restart_step()


func _main_menu() -> void:
	print("[Menu] Retour au menu principal")
	Story.go_to_main_menu()


## Met la colonne manette au format de la dernière manette utilisée.
func _refresh_controls() -> void:
	_pad_header.text = "MANETTE %s" % GameInput.pad_family_name().to_upper()
	for i in CONTROL_ROWS.size():
		_pad_labels[i].text = GameInput.label(CONTROL_ROWS[i][1], GameInput.pad_family)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.7)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)

	var column := VBoxContainer.new()
	UI.place(column, Control.PRESET_CENTER, -560, -260, 560, 260)
	column.add_theme_constant_override("separation", 26)
	_root.add_child(column)

	var title := UI.label("PAUSE", 56, UI.OCHRE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 60)
	column.add_child(row)

	# Boutons (gauche)
	var buttons := VBoxContainer.new()
	buttons.custom_minimum_size = Vector2(380, 0)
	buttons.add_theme_constant_override("separation", 12)
	row.add_child(buttons)
	_resume_button = UI.button("Reprendre", close)
	_options_button = UI.button("Options", open_options)
	buttons.add_child(_resume_button)
	buttons.add_child(_options_button)
	buttons.add_child(UI.button("Recommencer la zone", _restart))
	buttons.add_child(UI.button("Menu principal", _main_menu))
	buttons.add_child(UI.button("Quitter le jeu", Story.quit_game))

	# Commandes (droite) : action | clavier/souris | manette
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 32)
	grid.add_theme_constant_override("v_separation", 4)
	row.add_child(grid)
	grid.add_child(UI.label("", 18))
	grid.add_child(UI.label("CLAVIER / SOURIS", 18, UI.OCHRE))
	_pad_header = UI.label("", 18, UI.OCHRE)
	grid.add_child(_pad_header)
	for control_row: Array in CONTROL_ROWS:
		grid.add_child(UI.label(control_row[0], 18, UI.MUTED))
		grid.add_child(UI.label(GameInput.label(control_row[1], "desk"), 18))
		var pad_label := UI.label("", 18)
		_pad_labels.append(pad_label)
		grid.add_child(pad_label)

	_options = OptionsMenu.new()
	_options.closed.connect(func() -> void: _options_button.grab_focus())
	_root.add_child(_options)
	_refresh_controls()
