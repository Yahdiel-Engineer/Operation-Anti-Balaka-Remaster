extends Node
## Parcours complet avec les vrais changements de scène et fondus :
## menu → Nouvelle partie → introduction → village (dialogue, AK-47, combat,
## mort et reprise) → fin du chapitre → menu → Continuer.
## Lancement (depuis la racine du dépôt) :
##   tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path godot --fixed-fps 60 res://tests/e2e_flow.tscn

var _failures := 0
var _errors: ErrorCatcher


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_errors = ErrorCatcher.install(get_tree())
	# Ce nœud ne doit pas être « la scène courante », sinon il serait détruit
	# au premier changement de scène : on le laisse vivre sous la racine.
	get_tree().current_scene = null
	Story.save_path = "user://test_e2e_sauvegarde.json"
	Settings.path = "user://test_e2e_options.cfg"
	Story.delete_save()
	await _run()
	for problem in _errors.take():
		_check(false, "erreur de script : %s" % problem)
	Story.delete_save()
	print("\nParcours complet : %s" % ("RÉUSSI" if _failures == 0 else "%d ÉCHEC(S)" % _failures))
	Story.quit_game(1 if _failures > 0 else 0)


func _run() -> void:
	get_tree().change_scene_to_file(Story.MAIN_MENU)
	var menu: Node = await _wait_for_scene("MainMenu")
	_check(menu != null and not menu._continue_button.visible, "menu sans sauvegarde : pas de « Continuer »")

	print("→ Nouvelle partie")
	menu._on_new_game()
	var intro: Node = await _wait_for_scene("TextScreen")
	_check(intro != null and Story.current_step().get("id") == "introduction", "la partie commence par l'introduction")
	await _press_key(KEY_ESCAPE)  # passer l'introduction

	var zone: Node = await _wait_for_scene("Zone")
	_check(zone != null, "le village doit se charger après l'introduction")
	if zone == null:
		return
	_check(not zone.player.armed, "Stanley arrive sans arme")
	zone.end_delay = 0.2

	print("→ Rencontre avec Moussa")
	await _talk(zone, 0)
	_check(zone.player.armed, "Moussa donne l'AK-47")
	_check(zone.level.revenants.size() == 2, "vague 1 : 2 Revenants apparaissent")

	print("→ Mort de Stanley et reprise de la zone")
	var first_zone := zone
	zone.player.take_damage(999)
	zone = await _wait_for_scene("Zone", first_zone)
	_check(zone != null and zone != first_zone, "la zone doit être rechargée après la mort")
	if zone == null:
		return
	_check(not zone.player.is_dead and zone.player.armed, "reprise au point de sauvegarde : Stanley vivant et armé")
	_check(GameState.get_flag("met_moussa"), "reprise : la rencontre avec Moussa n'est pas à refaire")
	_check(zone.level.revenants.size() == 2, "reprise : les 2 Revenants de la vague 1 sont de retour")
	zone.end_delay = 0.2

	print("→ Combat et fin de zone")
	zone.wave_pause = 0.0
	for attempt in 4:  # les trois vagues, l'une après l'autre
		for revenant in zone.level.revenants:
			if revenant.health > 0:
				revenant.take_damage(999999)
		for i in 3:
			await get_tree().process_frame
	_check(zone.level.revenants.size() == 12, "trois vagues : 2 + 4 + 6 Revenants (%d)" % zone.level.revenants.size())
	_check(zone.dialogue_for(zone.ally) == "moussa_apres_combat", "Moussa attend Stanley après le combat")
	await _talk(zone, 0)
	var outro: Node = await _wait_for_scene("TextScreen")
	_check(outro != null and Story.current_step().get("id") == "a_suivre", "après le village vient le texte « À l'aube »")
	_check(Story.load_save().get("step_id") == "a_suivre", "la sauvegarde suit l'histoire")

	print("→ Fin du chapitre")
	await _press_key(KEY_ESCAPE)
	menu = await _wait_for_scene("MainMenu")
	_check(menu != null and not menu._continue_button.visible, "fin du chapitre : retour au menu, sauvegarde effacée")
	if menu == null:
		return

	print("→ Menu pause > Menu principal, puis Continuer")
	menu._on_new_game()
	await _wait_for_scene("TextScreen")
	await _press_key(KEY_ESCAPE)
	zone = await _wait_for_scene("Zone")
	if zone == null:
		return
	zone.pause_menu.open()
	zone.pause_menu._main_menu()
	menu = await _wait_for_scene("MainMenu")
	_check(menu != null and menu._continue_button.visible, "« Continuer » proposé après avoir quitté une partie")
	if menu == null:
		return
	menu._on_continue()
	zone = await _wait_for_scene("Zone")
	_check(zone != null and Story.current_step().get("id") == "village", "Continuer reprend au village")


# --- Outils ------------------------------------------------------------------

func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ✓ ", message)
	else:
		_failures += 1
		printerr("   ✗ ", message)


## Attend que la scène `scene_name` soit chargée (et différente de `previous`).
func _wait_for_scene(scene_name: String, previous: Node = null, max_frames := 900) -> Node:
	for i in max_frames:
		var scene := get_tree().current_scene
		if scene and scene.name == scene_name and scene != previous and scene.is_node_ready():
			await get_tree().process_frame
			return scene
		await get_tree().process_frame
	_check(false, "la scène %s n'est jamais apparue" % scene_name)
	return null


func _talk(zone: Node, choice: int) -> void:
	var box = zone.dialogue_box
	box.start(zone.dialogue_for(zone.ally))
	var steps := 0
	while box.active and steps < 80:
		if box.has_choices() and not box.is_typing():
			box.choose(choice)
		else:
			box.advance()
		steps += 1
		await get_tree().process_frame


func _press_key(code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().process_frame
	await get_tree().process_frame
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await get_tree().process_frame
