extends Node
## Définit toutes les commandes du jeu (clavier, souris, manette) au démarrage
## et retient le dernier appareil utilisé pour afficher les bonnes touches.
##
## Les touches du clavier utilisent leur position physique : sur un clavier
## AZERTY, « WASD » correspond donc automatiquement à ZQSD.

signal device_changed(using_gamepad: bool)
signal gamepad_connection_changed(connected: bool, pad_name: String)

const DEADZONE := 0.2

## Noms des boutons affichés à l'écran, selon l'appareil :
## « desk » = clavier/souris, « xbox » et « playstation » = manettes.
## Godot range les boutons par position : le bouton du bas s'appelle A chez
## Xbox et Croix chez PlayStation, celui de gauche X chez Xbox et Carré chez PlayStation.
const PROMPTS := {
	"move": {"desk": "ZQSD", "xbox": "Stick gauche", "playstation": "Stick gauche"},
	"look": {"desk": "Souris / flèches", "xbox": "Stick droit", "playstation": "Stick droit"},
	"fire": {"desk": "Clic gauche", "xbox": "RT", "playstation": "R2"},
	"reload": {"desk": "R", "xbox": "X", "playstation": "Carré"},
	"interact": {"desk": "E", "xbox": "X", "playstation": "Carré"},
	"jump": {"desk": "Espace", "xbox": "A", "playstation": "Croix"},
	"sprint": {"desk": "Maj", "xbox": "L3", "playstation": "L3"},
	"pause": {"desk": "Échap", "xbox": "Start", "playstation": "Options"},
	"accept": {"desk": "Entrée", "xbox": "A", "playstation": "Croix"},
}

const FAMILY_NAMES := {"xbox": "Xbox", "playstation": "PlayStation"}

var using_gamepad := false
## Famille de la dernière manette utilisée : « xbox » ou « playstation »
var pad_family := "xbox"


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_define_actions()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _ready() -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		print("[Manette] Aucune manette détectée au démarrage.")
	for device in pads:
		print("[Manette] Détectée au démarrage : %s (n°%d)" % [Input.get_joy_name(device), device])
	if not pads.is_empty():
		_set_pad_family(Input.get_joy_name(pads[0]))


## Reconnaît une manette PlayStation à son nom ; sinon on affiche les noms Xbox.
static func family_for_name(joy_name: String) -> String:
	var lowered := joy_name.to_lower()
	if lowered == "wireless controller":  # nom USB de la DualShock 4
		return "playstation"
	for hint in ["dualsense", "dualshock", "playstation", "ps3", "ps4", "ps5"]:
		if hint in lowered:
			return "playstation"
	return "xbox"


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	var pad_name := Input.get_joy_name(device) if connected else "manette n°%d" % device
	print("[Manette] %s : %s" % ["Branchée" if connected else "Débranchée", pad_name])
	if connected:
		_set_pad_family(pad_name)
	gamepad_connection_changed.emit(connected, pad_name)


func _set_pad_family(joy_name: String) -> void:
	if joy_name.is_empty():
		return
	var family := family_for_name(joy_name)
	if family != pad_family:
		pad_family = family
		device_changed.emit(using_gamepad)


func _define_actions() -> void:
	_set_action("move_forward", [_key(KEY_W), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_set_action("move_back", [_key(KEY_S), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_set_action("move_left", [_key(KEY_A), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_set_action("move_right", [_key(KEY_D), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_set_action("look_left", [_key(KEY_LEFT), _axis(JOY_AXIS_RIGHT_X, -1.0)])
	_set_action("look_right", [_key(KEY_RIGHT), _axis(JOY_AXIS_RIGHT_X, 1.0)])
	_set_action("look_up", [_key(KEY_UP), _axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_set_action("look_down", [_key(KEY_DOWN), _axis(JOY_AXIS_RIGHT_Y, 1.0)])
	_set_action("fire", [_mouse(MOUSE_BUTTON_LEFT), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_set_action("reload", [_key(KEY_R), _button(JOY_BUTTON_X)])
	_set_action("interact", [_key(KEY_E), _button(JOY_BUTTON_X)])
	_set_action("jump", [_key(KEY_SPACE), _button(JOY_BUTTON_A)])
	_set_action("sprint", [_key(KEY_SHIFT), _button(JOY_BUTTON_LEFT_STICK)])
	_set_action("pause", [_key(KEY_ESCAPE), _button(JOY_BUTTON_START)])
	# Menus et dialogues à la manette. Par défaut, Godot ne valide qu'au clavier
	# (Entrée, Espace) : on ajoute A/Croix pour valider et B/Rond pour annuler,
	# et le stick gauche pour naviguer (en plus de la croix directionnelle).
	_add_events("ui_accept", [_button(JOY_BUTTON_A)])
	_add_events("ui_cancel", [_button(JOY_BUTTON_B)])
	_add_events("ui_up", [_axis(JOY_AXIS_LEFT_Y, -1.0), _button(JOY_BUTTON_DPAD_UP)])
	_add_events("ui_down", [_axis(JOY_AXIS_LEFT_Y, 1.0), _button(JOY_BUTTON_DPAD_DOWN)])
	_add_events("ui_left", [_axis(JOY_AXIS_LEFT_X, -1.0), _button(JOY_BUTTON_DPAD_LEFT)])
	_add_events("ui_right", [_axis(JOY_AXIS_LEFT_X, 1.0), _button(JOY_BUTTON_DPAD_RIGHT)])


func _input(event: InputEvent) -> void:
	var pad := event is InputEventJoypadButton \
		or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5)
	var desk := event is InputEventKey or event is InputEventMouseButton \
		or (event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 4.0)
	if pad:
		_set_pad_family(Input.get_joy_name(event.device))
	if pad and not using_gamepad:
		using_gamepad = true
		device_changed.emit(true)
	elif desk and using_gamepad:
		using_gamepad = false
		device_changed.emit(false)


## Nom d'une touche : `device` vaut « desk », « xbox », « playstation »,
## ou « auto » pour l'appareil utilisé en ce moment.
func label(action: String, device := "auto") -> String:
	if device == "auto":
		device = pad_family if using_gamepad else "desk"
	var labels: Dictionary = PROMPTS.get(action, {})
	return labels.get(device, "?")


## Touche à afficher dans le jeu : « [E] » au clavier, « (Carré) » sur manette PS.
func prompt(action: String) -> String:
	if using_gamepad:
		return "(%s)" % label(action)
	return "[%s]" % label(action)


## « Xbox » ou « PlayStation » : famille de la dernière manette utilisée.
func pad_family_name() -> String:
	return FAMILY_NAMES.get(pad_family, "Xbox")


## Capture (ou libère) la souris, sauf en mode test ou sans fenêtre.
func set_mouse_captured(captured: bool) -> void:
	if DisplayServer.get_name() == "headless" or "--no-capture" in OS.get_cmdline_user_args():
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _set_action(action: StringName, events: Array) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, DEADZONE)
	for ev: InputEvent in events:
		InputMap.action_add_event(action, ev)


func _add_events(action: StringName, events: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, DEADZONE)
	for ev: InputEvent in events:
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)


func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.device = -1
	ev.physical_keycode = code
	return ev


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.device = -1
	ev.button_index = button
	return ev


func _button(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = -1
	ev.button_index = button
	return ev


func _axis(axis: JoyAxis, direction: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.device = -1
	ev.axis = axis
	ev.axis_value = direction
	return ev
