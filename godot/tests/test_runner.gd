extends Node
## Tests automatiques. Lancement (depuis la racine du dépôt) :
##   tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path godot --fixed-fps 60 res://tests/test_runner.tscn
## Le code de sortie vaut 0 si tout passe, 1 sinon.
## Les tests n'utilisent ni la vraie sauvegarde ni les vraies options du joueur.

const ZONE_SCENE := preload("res://scenes/zone.tscn")
const TEXT_SCENE := preload("res://scenes/text_screen.tscn")
const MENU_SCENE := preload("res://scenes/main_menu.tscn")
const VILLAGE := "res://data/missions/village.json"
const TEST_SAVE := "user://test_sauvegarde.json"
const TEST_OPTIONS := "user://test_options.cfg"

const EAST := -PI / 2.0
const NORTH := 0.0

var _passed := 0
var _failed := 0
var _current_ok := true
var zone: Node3D
var _errors: ErrorCatcher


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_errors = ErrorCatcher.install(get_tree())
	for problem in _errors.take():
		_failed += 1
		printerr("ÉCHEC  démarrage : ", problem)
	Story.auto_navigate = false
	Music.playback_enabled = false  # logique musicale vérifiée sans lancer le son
	Story.save_path = TEST_SAVE
	Settings.path = TEST_OPTIONS
	await _run_all()
	Story.delete_save()
	DirAccess.remove_absolute(TEST_OPTIONS)
	print("\n%d/%d tests réussis" % [_passed, _passed + _failed])
	Story.quit_game(1 if _failed > 0 else 0)


func _run_all() -> void:
	# Commandes et déplacement
	await _test("les commandes existent au clavier et à la manette", test_input_actions)
	await _test("la zone est construite depuis la carte texte", test_level_built)
	await _test("avancer au clavier", test_move_keyboard)
	await _test("se déplacer au stick gauche", test_move_gamepad)
	await _test("tourner la tête au stick droit", test_look_gamepad)
	await _test("option : inverser l'axe vertical", test_invert_y)
	# Arme et combat
	await _test("Stanley commence sans arme", test_starts_unarmed)
	await _test("tirer sur un Revenant visible le blesse", test_shoot_visible_enemy)
	await _test("un mur arrête la balle et la vue du Revenant", test_wall_blocks)
	await _test("recharger remplit le chargeur", test_reload)
	await _test("le Revenant poursuit le joueur", test_revenant_chases)
	await _test("le Revenant attaque au corps à corps", test_revenant_attacks)
	await _test("la mort du joueur", test_player_death)
	# Dialogues
	await _test("parler à Moussa au clavier (E)", test_talk_keyboard)
	await _test("manette : X/Carré parle à Moussa au lieu de recharger", test_talk_gamepad_priority)
	await _test("manette : choisir une réponse au dialogue", test_dialogue_choice_gamepad)
	await _test("fermer un dialogue avec Carré ne le relance pas", test_dialogue_no_loop_gamepad)
	await _test("fermer un dialogue avec E ne le relance pas", test_dialogue_no_loop_keyboard)
	await _test("Moussa donne l'AK-47 et lâche les Revenants", test_first_dialogue)
	await _test("trois vagues de Revenants, de plus en plus dures, ravitaillement entre elles", test_three_waves)
	await _test("mort entre deux vagues : reprise à la vague suivante", test_death_between_waves)
	await _test("la zone se termine et l'histoire avance", test_full_zone)
	await _test("pas de dialogue ni de pause pendant un fondu", test_no_interaction_during_fade)
	await _test("la fin de zone attend la fin de la discussion", test_zone_end_waits_for_dialogue)
	# Données
	await _test("les fichiers de dialogue sont valides", test_dialogue_files)
	await _test("le chapitre et les missions sont valides", test_chapter_files, false)
	# Histoire et sauvegarde
	await _test("nouvelle partie, étapes et sauvegarde", test_story_save, false)
	await _test("continuer restaure les choix sauvegardés", test_story_continue, false)
	await _test("recommencer une zone annule ses choix", test_story_restart, false)
	await _test("mort au combat : reprise après la rencontre avec Moussa", test_checkpoint_after_meeting)
	await _test("écran de texte : pages, continuer et passer", test_text_screen, false)
	# Personnages et son
	await _test("personnages : vrai modèle Mixamo ou modèle provisoire", test_character_models)
	await _test("les Revenants se relèvent du sol avant d'attaquer", test_revenant_rises)
	await _test("Moussa joue l'émotion de chaque réplique", test_moussa_line_animations)
	await _test("Moussa se calme une fois sa réplique dite", test_moussa_stops_after_line)
	await _test("voix off d'une réplique : Moussa parle le temps de la voix", test_voice_line)
	await _test("voix off de la narration, ambiance baissée dessous, page suivante seule", test_narration_voice, false)
	await _test("textes : Stanley ne parle pas, chaque page a son ambiance", test_story_texts, false)
	await _test("démarche de Stanley : balancement, arrêt progressif", test_gait)
	await _test("sons du village sinistré et voix des Revenants", test_world_sounds)
	await _test("fin de la démo : le zombie danse Thriller", test_end_screen_dancer, false)
	await _test("musique : exploration, combat, retour au calme", test_music)
	# Menus
	await _test("menu principal : Continuer selon la sauvegarde", test_main_menu, false)
	await _test("options : réglages enregistrés et relus", test_options, false)
	await _test("menu pause : options et blocage pendant un dialogue", test_pause_menu)
	await _test("les touches affichées suivent l'appareil utilisé", test_prompt_device)
	await _test("manettes Xbox et PlayStation : bons noms de boutons", test_pad_families)


# --- Outils ------------------------------------------------------------------

func _test(title: String, fn: Callable, with_zone := true) -> void:
	_current_ok = true
	GameInput.using_gamepad = false  # chaque test démarre au clavier
	GameState.reset()
	Story.step_index = -1
	Story.checkpoint_flags = {}
	Story.checkpoint_objective = ""
	Story.delete_save()
	Settings.reset_to_defaults()
	zone = null
	if with_zone:
		zone = ZONE_SCENE.instantiate()
		zone.mission_path = VILLAGE
		zone.auto_restart = false
		add_child(zone)
		await _frames(2)
	await fn.call()
	_release_inputs()
	get_tree().paused = false
	# Coupe les sons du test (cris, feux…) avant de tout effacer
	for type in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for player in find_children("*", type, true, false):
			player.stop()
	await get_tree().process_frame
	for child in get_children():
		child.queue_free()
	await get_tree().process_frame
	for problem in _errors.take():
		check(false, "erreur de script : %s" % problem)
	if _current_ok:
		_passed += 1
		print("OK     ", title)
	else:
		_failed += 1
		print("ÉCHEC  ", title)


func check(condition: bool, message: String) -> void:
	if not condition:
		_current_ok = false
		printerr("   ✗ ", message)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _release_inputs() -> void:
	for action in InputMap.get_actions():
		Input.action_release(action)
	for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_RIGHT]:
		_joy_axis(axis, 0.0)


func _joy_axis(axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 0
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)


func _joy_button(button: JoyButton, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = button
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _press_button(button: JoyButton) -> void:
	_joy_button(button, true)
	await _frames(2)
	_joy_button(button, false)
	await _frames(2)


func _press_key(code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(2)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await _frames(2)


## Place le joueur au centre d'une case, regard horizontal, tourné vers `yaw`.
func _place_player(cell: Vector2i, yaw: float) -> Player:
	var player: Player = zone.player
	player.global_position = zone.level.cell_to_world(cell)
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	player.head.rotation = Vector3.ZERO
	return player


func _armed_player(cell: Vector2i, yaw: float) -> Player:
	var player := _place_player(cell, yaw)
	player.set_armed(true)
	return player


func _spawn_revenant(cell: Vector2i) -> Revenant:
	return zone.level.spawn_revenant(zone.level.cell_to_world(cell), zone.player)


func _run_dialogue(choice_index := 0, max_steps := 60) -> void:
	var box = zone.dialogue_box
	var steps := 0
	while box.active and steps < max_steps:
		if box.has_choices() and not box.is_typing():
			box.choose(choice_index)
		else:
			box.advance()
		steps += 1
		await get_tree().process_frame
	check(not box.active, "le dialogue aurait dû se terminer")


# --- Commandes et déplacement --------------------------------------------------

func test_input_actions() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right", "look_left", "look_right",
			"look_up", "look_down", "fire", "reload", "interact", "jump", "sprint", "pause"]:
		check(InputMap.has_action(action), "action manquante : %s" % action)
		var desk := false
		var pad := false
		for ev in InputMap.action_get_events(action):
			desk = desk or ev is InputEventKey or ev is InputEventMouseButton
			pad = pad or ev is InputEventJoypadButton or ev is InputEventJoypadMotion
		check(pad, "%s n'a pas de commande manette" % action)
		if not action.begins_with("look"):
			check(desk, "%s n'a pas de touche clavier/souris" % action)


func test_level_built() -> void:
	var level: Level = zone.level
	check(level.width == 24 and level.height == 18, "taille de carte inattendue : %dx%d" % [level.width, level.height])
	check(level.solid_count > 80, "trop peu d'obstacles : %d" % level.solid_count)
	check(level.marker_positions("R").size() == 2 and level.marker_positions("S").size() == 4 and level.marker_positions("U").size() == 6, "repères des vagues : R=%d S=%d U=%d (2, 4, 6 attendus)" % [level.marker_positions("R").size(), level.marker_positions("S").size(), level.marker_positions("U").size()])
	check(level.world_to_cell(zone.player.global_position) == Vector2i(7, 15), "Stanley n'est pas sur la case P")
	check(zone.ally != null and level.world_to_cell(zone.ally.global_position) == Vector2i(11, 11), "Moussa n'est pas sur la case M")
	check(zone.ally.name_label.text == "Capitaine Moussa Mbichi", "nom affiché : %s" % zone.ally.name_label.text)
	check(GameState.objective.begins_with("Fouiller"), "objectif de départ inattendu : %s" % GameState.objective)
	var path := level.find_path(level.cell_to_world(Vector2i(1, 12)), level.cell_to_world(Vector2i(6, 12)))
	check(path.size() >= 5, "le chemin doit contourner la case (longueur %d)" % path.size())


func test_move_keyboard() -> void:
	var player := _place_player(Vector2i(7, 15), NORTH)
	var start := player.global_position
	Input.action_press("move_forward")
	await _frames(30)
	Input.action_release("move_forward")
	var moved := player.global_position - start
	check(moved.z < -1.0, "Stanley aurait dû avancer vers le nord (dz = %.2f)" % moved.z)
	check(absf(moved.x) < 0.2, "dérive latérale inattendue (dx = %.2f)" % moved.x)


func test_move_gamepad() -> void:
	var player := _place_player(Vector2i(7, 15), NORTH)
	var start := player.global_position
	_joy_axis(JOY_AXIS_LEFT_X, 1.0)
	await _frames(30)
	_joy_axis(JOY_AXIS_LEFT_X, 0.0)
	var moved := player.global_position - start
	check(moved.x > 1.0, "le stick gauche à droite aurait dû déplacer vers l'est (dx = %.2f)" % moved.x)


func test_look_gamepad() -> void:
	var player := _place_player(Vector2i(7, 15), NORTH)
	_joy_axis(JOY_AXIS_RIGHT_X, 1.0)
	_joy_axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _frames(20)
	_joy_axis(JOY_AXIS_RIGHT_X, 0.0)
	_joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	check(player.rotation.y < -0.3, "le stick droit à droite aurait dû tourner à droite (%.2f)" % player.rotation.y)
	check(player.head.rotation.x > 0.3, "le stick droit vers le haut aurait dû lever le regard (%.2f)" % player.head.rotation.x)


func test_invert_y() -> void:
	var player := _place_player(Vector2i(7, 15), NORTH)
	Settings.invert_y = true
	_joy_axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _frames(20)
	_joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	check(player.head.rotation.x < -0.3, "axe inversé : le stick vers le haut doit baisser le regard (%.2f)" % player.head.rotation.x)


# --- Arme et combat --------------------------------------------------------------

func test_starts_unarmed() -> void:
	var player := _place_player(Vector2i(7, 15), NORTH)
	check(not player.armed, "Stanley ne doit pas avoir d'arme avant de rencontrer Moussa")
	check(not player.weapon_model.visible, "l'arme ne doit pas être visible")
	check(not zone.hud._ammo_box.visible, "les munitions ne doivent pas s'afficher sans arme")
	Input.action_press("fire")
	await _frames(10)
	Input.action_release("fire")
	check(player.in_mag == player.magazine_size, "impossible de tirer sans arme")


func test_shoot_visible_enemy() -> void:
	var player := _armed_player(Vector2i(2, 16), EAST)
	var revenant := _spawn_revenant(Vector2i(8, 16))
	await _frames(2)
	check(revenant.can_see_player(), "le Revenant devrait voir Stanley dans le couloir")
	Input.action_press("fire")
	await _frames(12)
	Input.action_release("fire")
	check(revenant.health < revenant.max_health, "le Revenant aurait dû être touché (PV %d)" % revenant.health)
	check(player.in_mag < player.magazine_size, "le chargeur aurait dû baisser")


func test_wall_blocks() -> void:
	_armed_player(Vector2i(1, 12), EAST)
	var revenant := _spawn_revenant(Vector2i(6, 12))
	await _frames(2)
	check(not revenant.can_see_player(), "le Revenant ne doit pas voir à travers la case")
	Input.action_press("fire")
	await _frames(3)
	Input.action_release("fire")
	check(revenant.health == revenant.max_health, "la balle a traversé le mur (PV %d)" % revenant.health)


func test_reload() -> void:
	var player := _armed_player(Vector2i(7, 15), NORTH)
	player.in_mag = 5
	Input.action_press("reload")
	await _frames(2)
	Input.action_release("reload")
	check(player.is_reloading(), "le rechargement aurait dû commencer")
	await _frames(int((player.reload_time + 0.2) * 60))
	check(player.in_mag == player.magazine_size, "chargeur pas plein : %d" % player.in_mag)
	check(player.reserve_ammo == 90 - 25, "réserve inattendue : %d" % player.reserve_ammo)


func test_revenant_chases() -> void:
	var player := _place_player(Vector2i(2, 16), EAST)
	var revenant := _spawn_revenant(Vector2i(12, 16))
	var before := revenant.global_position.distance_to(player.global_position)
	await _frames(90)
	var after := revenant.global_position.distance_to(player.global_position)
	check(revenant.state == Revenant.State.CHASE or revenant.state == Revenant.State.ATTACK, "le Revenant devrait poursuivre")
	check(before - after > 2.0, "le Revenant ne s'est pas assez rapproché (%.1f m -> %.1f m)" % [before, after])


func test_revenant_attacks() -> void:
	var player := _place_player(Vector2i(2, 16), EAST)
	_spawn_revenant(Vector2i(4, 16))
	await _frames(150)
	check(player.health < player.max_health, "Stanley aurait dû être frappé (PV %d)" % player.health)


func test_player_death() -> void:
	var player := _place_player(Vector2i(7, 15), NORTH)
	player.take_damage(250)
	await _frames(2)
	check(player.is_dead and player.health == 0, "Stanley devrait être mort")
	check(not player.controls_enabled, "les commandes doivent être coupées")


# --- Dialogues -------------------------------------------------------------------

func test_talk_keyboard() -> void:
	_place_player(Vector2i(11, 12), NORTH)
	await _frames(2)
	check(zone.hud.get_prompt_text().contains("Moussa Mbichi"), "le HUD devrait proposer de parler à Moussa (« %s »)" % zone.hud.get_prompt_text())
	check(zone.hud.get_prompt_text().begins_with("[E]"), "la touche clavier E devrait être affichée")
	Input.action_press("interact")
	await _frames(2)
	Input.action_release("interact")
	check(zone.dialogue_box.active, "le dialogue aurait dû s'ouvrir")
	check(zone.dialogue_box.current_id == "moussa_rencontre", "mauvais dialogue : %s" % zone.dialogue_box.current_id)
	check(get_tree().paused, "le jeu doit être en pause pendant le dialogue")


func test_talk_gamepad_priority() -> void:
	var player := _armed_player(Vector2i(11, 12), NORTH)
	player.in_mag = 10
	await _frames(2)
	_joy_button(JOY_BUTTON_X, true)
	await _frames(2)
	_joy_button(JOY_BUTTON_X, false)
	check(zone.dialogue_box.active, "X/Carré devrait ouvrir le dialogue face à Moussa")
	check(not player.is_reloading(), "X/Carré ne doit pas recharger quand on parle à quelqu'un")


func test_dialogue_choice_gamepad() -> void:
	var box = zone.dialogue_box
	box.start("moussa_rencontre")
	var steps := 0
	while not (box.has_choices() and not box.is_typing()) and steps < 20:
		box.advance()
		steps += 1
		await get_tree().process_frame
	check(box.has_choices(), "le dialogue aurait dû arriver aux choix")
	await _press_button(JOY_BUTTON_DPAD_DOWN)  # descendre sur la réponse 2
	await _press_button(JOY_BUTTON_A)          # A / Croix : valider
	check(GameState.get_flag("confiance_moussa", 0) == 1, "la manette n'a pas pu choisir la réponse 2")


func _close_dialogue_with(press: Callable) -> void:
	_place_player(Vector2i(11, 12), NORTH)  # face à Moussa
	GameState.set_flag("met_moussa")
	await _frames(2)
	var box = zone.dialogue_box
	check(box.start("moussa_attente"), "impossible d'ouvrir le dialogue")
	box.advance()  # affiche tout le texte d'un coup
	await get_tree().process_frame
	await press.call()
	await _frames(10)
	check(not box.active, "le dialogue s'est relancé tout seul après sa fermeture (boucle)")
	check(not zone.player.is_reloading(), "fermer le dialogue ne doit pas recharger l'arme")


func test_dialogue_no_loop_gamepad() -> void:
	zone.player.set_armed(true)
	zone.player.in_mag = 10
	await _close_dialogue_with(func() -> void: await _press_button(JOY_BUTTON_X))


func test_dialogue_no_loop_keyboard() -> void:
	await _close_dialogue_with(func() -> void: await _press_key(KEY_E))


func test_first_dialogue() -> void:
	check(zone.dialogue_box.start("moussa_rencontre"), "impossible d'ouvrir le dialogue")
	await _run_dialogue(1)  # 2e réponse à chaque fois
	check(GameState.get_flag("met_moussa") == true, "drapeau met_moussa manquant")
	check(GameState.get_flag("confiance_moussa", 0) == 1, "« Je les ai vus aussi » devrait augmenter la confiance")
	check(GameState.get_flag("stanley_reticent") == true, "« Je suis médecin » aurait dû être retenu")
	check(zone.player.armed and GameState.get_flag("has_ak47"), "Moussa aurait dû donner l'AK-47")
	check(zone.hud._ammo_box.visible, "les munitions doivent s'afficher une fois armé")
	check(zone.level.revenants.size() == 2, "vague 1 : 2 Revenants attendus, %d apparus" % zone.level.revenants.size())
	check(GameState.objective == "Vague 1/3 · Éliminer les Revenants (0/2)", "objectif : %s" % GameState.objective)
	check(zone.hud.get_objective_text() == GameState.objective, "le HUD n'affiche pas l'objectif")
	check(not get_tree().paused, "le jeu doit reprendre après le dialogue")
	check(zone.dialogue_for(zone.ally) == "moussa_attente", "Moussa devrait attendre la fin du combat")


## Élimine les Revenants vague après vague, jusqu'à la fin du combat.
func _clear_all_waves() -> void:
	zone.wave_pause = 0.0
	for attempt in 4:
		for revenant in zone.level.revenants:
			if revenant.health > 0:
				revenant.take_damage(999999)
		await _frames(3)


func _alive_revenants() -> Array:
	return zone.level.revenants.filter(func(r: Revenant) -> bool: return r.health > 0)


func _kill_alive() -> void:
	for revenant in _alive_revenants():
		revenant.take_damage(999999)
	await _frames(3)


func test_three_waves() -> void:
	Story.new_game()
	Story.complete_step()  # étape « village »
	zone.wave_pause = 0.0
	zone.dialogue_box.start("moussa_rencontre")
	await _run_dialogue(0)
	check(_alive_revenants().size() == 2, "vague 1 : 2 Revenants (%d)" % _alive_revenants().size())
	zone.player.health = 30
	zone.player.reserve_ammo = 0
	await _kill_alive()
	check(zone.player.health == zone.player.max_health and zone.player.reserve_ammo == 90,
			"entre deux vagues, Moussa ravitaille Stanley (PV %d, réserve %d)" % [zone.player.health, zone.player.reserve_ammo])
	var second := _alive_revenants()
	check(second.size() == 4, "vague 2 : 4 Revenants (%d)" % second.size())
	check(second.size() > 0 and is_equal_approx(second[0].chase_speed, 3.7), "vague 2 : Revenants plus rapides")
	check(GameState.objective.begins_with("Vague 2/3"), "objectif : %s" % GameState.objective)
	check(Music.current == "combat", "la musique de combat continue entre les vagues")
	await _kill_alive()
	var third := _alive_revenants()
	check(third.size() == 6, "vague 3 : 6 Revenants (%d)" % third.size())
	check(third.size() > 0 and third[0].max_health == 150 and third[0].health == 150, "vague 3 : Revenants plus solides")
	check(not GameState.get_flag("revenants_cleared"), "le combat n'est pas fini avant la vague 3")
	await _kill_alive()
	check(GameState.get_flag("revenants_cleared") == true, "trois vagues repoussées : le village est libéré")
	check(GameState.objective == "Retourner voir Moussa Mbichi", "objectif : %s" % GameState.objective)


func test_death_between_waves() -> void:
	Story.new_game()
	Story.complete_step()
	zone.wave_pause = 100.0  # Stanley meurt pendant la pause
	zone.dialogue_box.start("moussa_rencontre")
	await _run_dialogue(0)
	await _kill_alive()
	check(Story.load_save().get("flags", {}).get("vague_revenants_terminee", false), "point de sauvegarde après la vague 1")
	Story.restart_step()
	zone.queue_free()
	await get_tree().process_frame
	zone = ZONE_SCENE.instantiate()
	zone.mission_path = VILLAGE
	zone.auto_restart = false
	add_child(zone)
	await _frames(2)
	check(_alive_revenants().size() == 4, "reprise : on repart directement à la vague 2 (%d)" % _alive_revenants().size())
	check(zone.player.armed, "reprise : Stanley garde l'AK-47")


func test_full_zone() -> void:
	var completed: Array = []
	var on_completed := func(step: Dictionary) -> void: completed.append(step.get("id", ""))
	Story.step_completed.connect(on_completed)
	Story.step_index = 1  # étape « village » du chapitre
	zone.end_delay = 0.2
	zone.dialogue_box.start("moussa_rencontre")
	await _run_dialogue(0)
	await _clear_all_waves()
	check(GameState.get_flag("revenants_cleared") == true, "les Revenants devraient être tous éliminés")
	check(GameState.objective == "Retourner voir Moussa Mbichi", "objectif : %s" % GameState.objective)
	check(zone.dialogue_for(zone.ally) == "moussa_apres_combat", "mauvais dialogue après combat")
	zone.dialogue_box.start(zone.dialogue_for(zone.ally))
	await _run_dialogue(0)
	check(GameState.get_flag("village_termine") == true, "la zone devrait être terminée")
	await _frames(30)
	check(completed == ["village"], "l'histoire aurait dû passer l'étape village (%s)" % [completed])
	check(Story.step_index == 2 and Story.current_step().get("id") == "a_suivre", "étape suivante attendue : a_suivre")
	Story.step_completed.disconnect(on_completed)


func test_no_interaction_during_fade() -> void:
	_place_player(Vector2i(11, 12), NORTH)
	await _frames(2)
	Story._changing_scene = true  # comme pendant le fondu vers l'écran suivant
	zone._on_character_interacted(zone.ally)
	check(not zone.dialogue_box.active, "aucun dialogue ne doit s'ouvrir pendant un fondu")
	check(not zone.pause_menu._can_open(), "le menu pause ne doit pas s'ouvrir pendant un fondu")
	Story._changing_scene = false
	zone._on_character_interacted(zone.ally)
	check(zone.dialogue_box.active, "après le fondu, on peut de nouveau parler")
	await _run_dialogue()


func test_zone_end_waits_for_dialogue() -> void:
	var completed: Array = []
	var on_completed := func(step: Dictionary) -> void: completed.append(step.get("id", ""))
	Story.step_completed.connect(on_completed)
	Story.step_index = 1  # étape « village »
	zone.end_delay = 0.1
	zone.end_zone()
	zone.dialogue_box.start("moussa_fin")  # on reparle à Moussa pendant le message de fin
	await _frames(40)
	check(completed.is_empty(), "la zone ne doit pas se terminer au milieu d'une discussion")
	await _run_dialogue()
	await _frames(30)
	check(completed == ["village"], "la discussion finie, l'histoire doit avancer (%s)" % [completed])
	Story.step_completed.disconnect(on_completed)


# --- Données ---------------------------------------------------------------------

func _wave_ids() -> Array:
	var ids := []
	for file in DirAccess.get_files_at("res://data/missions"):
		if file.ends_with(".json"):
			ids.append_array(Story.load_json("res://data/missions/" + file).get("waves", {}).keys())
	return ids


func _check_action(file: String, action: Variant, waves: Array) -> void:
	if action is Array:
		for single: Variant in action:
			_check_action(file, single, waves)
	elif str(action).begins_with("spawn:"):
		check(str(action).trim_prefix("spawn:") in waves, "%s : vague inconnue « %s »" % [file, action])
	else:
		check(action in ["give_weapon", "checkpoint", "end_zone"], "%s : action inconnue « %s »" % [file, action])


func test_dialogue_files() -> void:
	var waves := _wave_ids()
	var files := DirAccess.get_files_at("res://data/dialogues")
	check(files.size() >= 4, "dialogues manquants")
	for file in files:
		if not file.ends_with(".json"):
			continue
		var data: Dictionary = zone.dialogue_box.load_dialogue(file.get_basename())
		check(not data.is_empty(), "%s illisible" % file)
		if data.is_empty():
			continue
		var nodes: Dictionary = data["nodes"]
		check(nodes.has(data.get("start", "")), "%s : nœud de départ inconnu" % file)
		for node_id in nodes:
			var node: Dictionary = nodes[node_id]
			var targets: Array = []
			if node.has("choices"):
				for choice: Dictionary in node["choices"]:
					targets.append(choice.get("next", "end"))
					if choice.has("action"):
						_check_action(file, choice["action"], waves)
			else:
				targets.append(node.get("next", "end"))
			if node.has("action"):
				_check_action(file, node["action"], waves)
			for target in targets:
				check(target == "end" or nodes.has(target), "%s/%s mène vers « %s » qui n'existe pas" % [file, node_id, target])


func test_chapter_files() -> void:
	check(Story.steps().size() >= 3, "le chapitre devrait avoir au moins 3 étapes")
	for step: Dictionary in Story.steps():
		var kind: String = step.get("type", "")
		check(kind in Story.STEP_SCENES, "étape %s : type inconnu « %s »" % [step.get("id"), kind])
		if kind == "text":
			var pages: Array = Story.load_json(step.get("text", "")).get("pages", [])
			check(not pages.is_empty(), "étape %s : aucune page de texte" % step.get("id"))
		elif kind == "zone":
			var mission := Story.load_json(step.get("mission", ""))
			check(not mission.is_empty(), "étape %s : mission illisible" % step.get("id"))
			check(FileAccess.file_exists(mission.get("level", "")), "étape %s : carte introuvable" % step.get("id"))
			var layout := FileAccess.get_file_as_string(mission.get("level", ""))
			for marker: String in mission.get("characters", {}):
				check(layout.contains(marker), "%s : repère %s absent de la carte" % [step.get("id"), marker])
				for rule: Dictionary in mission["characters"][marker].get("dialogues", []):
					check(FileAccess.file_exists("res://data/dialogues/%s.json" % rule.get("dialogue")), "dialogue manquant : %s" % rule.get("dialogue"))
			for wave: Dictionary in mission.get("waves", {}).values():
				check(layout.contains(wave.get("marker", "?")), "%s : repère de vague absent" % step.get("id"))


# --- Histoire et sauvegarde ------------------------------------------------------

func test_story_save() -> void:
	check(not Story.has_save(), "aucune sauvegarde au départ")
	Story.new_game()
	check(Story.step_index == 0 and Story.current_step().get("id") == "introduction", "la partie doit commencer par l'introduction")
	check(Story.has_save() and int(Story.load_save().get("step")) == 0, "sauvegarde attendue à l'étape 1")
	Story.complete_step()
	check(Story.current_step().get("id") == "village", "étape 2 attendue : village")
	check(Story.load_save().get("step_id") == "village", "la sauvegarde doit pointer sur le village")
	Story.complete_step()
	Story.complete_step()
	check(Story.step_index == -1 and not Story.has_save(), "fin du chapitre : sauvegarde effacée, retour au menu")


func test_story_continue() -> void:
	Story.new_game()
	Story.complete_step()  # village
	GameState.set_flag("confiance_moussa", 1)
	Story.complete_step()  # a_suivre : point de sauvegarde avec le drapeau
	GameState.reset()
	Story.step_index = -1
	check(Story.continue_game(), "Continuer devrait trouver la sauvegarde")
	check(Story.current_step().get("id") == "a_suivre", "Continuer doit reprendre à la bonne étape")
	check(GameState.get_flag("confiance_moussa", 0) == 1, "Continuer doit restaurer les choix (%s)" % [GameState.flags])


func test_story_restart() -> void:
	Story.new_game()
	Story.complete_step()  # entrée dans le village
	GameState.set_flag("met_moussa")
	GameState.set_flag("has_ak47")
	Story.restart_step()
	check(not GameState.get_flag("met_moussa") and not GameState.get_flag("has_ak47"), "recommencer doit annuler les choix faits dans la zone")
	check(Story.current_step().get("id") == "village", "recommencer doit rester dans le village")


func test_text_screen() -> void:
	var completed: Array = []
	var on_completed := func(step: Dictionary) -> void: completed.append(step.get("id", ""))
	Story.step_completed.connect(on_completed)
	Story.new_game()  # étape 1 : introduction
	var screen: Control = TEXT_SCENE.instantiate()
	add_child(screen)
	await _frames(2)
	check(screen.pages.size() == 7, "7 pages d'introduction attendues, %d trouvées" % screen.pages.size())
	check(screen.page_index == 0, "la première page doit s'afficher")
	check(Music.current == "intro_savane", "page 1 : l'ambiance de la savane (%s)" % Music.current)
	await _press_key(KEY_ENTER)  # termine le fondu
	await _press_key(KEY_ENTER)  # page suivante
	check(screen.page_index == 1, "Entrée devrait passer à la page 2 (page %d)" % (screen.page_index + 1))
	check(Music.current == "intro_radio", "page 2 : la radio du général (%s)" % Music.current)
	await _press_button(JOY_BUTTON_A)
	await _press_button(JOY_BUTTON_A)
	check(screen.page_index == 2, "Croix/A devrait passer à la page 3 (page %d)" % (screen.page_index + 1))
	check(Music.current == "intro_dispensaire", "page 3 : le dispensaire la nuit (%s)" % Music.current)
	await _press_key(KEY_ESCAPE)  # passer
	check(completed == ["introduction"], "Échap doit passer l'introduction (%s)" % [completed])
	check(Story.current_step().get("id") == "village", "après l'introduction vient le village")
	Story.step_completed.disconnect(on_completed)


func test_checkpoint_after_meeting() -> void:
	Story.new_game()
	Story.complete_step()  # étape « village », sans changer de scène
	zone.dialogue_box.start("moussa_rencontre")
	await _run_dialogue(0)
	var save := Story.load_save()
	var flags: Dictionary = save.get("flags", {})
	check(flags.get("met_moussa", false) and flags.get("has_ak47", false), "le point de sauvegarde doit retenir la rencontre et l'AK-47 (%s)" % [flags])
	check(save.get("objective") == "Vague 1/3 · Éliminer les Revenants (0/2)", "objectif sauvegardé : %s" % save.get("objective"))
	var toasts: Array = [zone.hud.get_toast_text()] + zone.hud._toast_queue
	check("Point de sauvegarde" in toasts, "le joueur doit être prévenu du point de sauvegarde (%s)" % [toasts])
	# Stanley tue 1 Revenant puis meurt : la zone repart du point de sauvegarde
	zone.level.revenants[0].take_damage(9999)
	Story.restart_step()
	zone.queue_free()
	await get_tree().process_frame
	Music.history.clear()
	zone = ZONE_SCENE.instantiate()
	zone.mission_path = VILLAGE
	zone.auto_restart = false
	add_child(zone)
	await _frames(2)
	check(zone.player.armed, "reprise : Stanley garde l'AK-47")
	check(zone.level.revenants.size() == 2, "reprise : les 2 Revenants de la vague 1 reviennent (%d)" % zone.level.revenants.size())
	check(GameState.objective == "Vague 1/3 · Éliminer les Revenants (0/2)", "reprise : objectif « %s »" % GameState.objective)
	check(zone.dialogue_for(zone.ally) == "moussa_attente", "reprise : la rencontre avec Moussa n'est pas à refaire")
	check(Music.current == "combat", "reprise : musique de combat (%s)" % Music.current)
	check(not "ambiance_village" in Music.history, "reprise : pas d'ambiance d'exploration avant le combat (%s)" % [Music.history])
	# « Continuer » depuis le menu reprend au même endroit
	GameState.reset()
	Story.step_index = -1
	check(Story.continue_game() and GameState.get_flag("has_ak47"), "Continuer doit reprendre au point de sauvegarde")
	check(Story.checkpoint_objective == "Vague 1/3 · Éliminer les Revenants (0/2)", "Continuer : objectif « %s »" % Story.checkpoint_objective)


# --- Personnages et son ----------------------------------------------------------

func _check_model(model: CharacterModel, who: String, expected: Array) -> void:
	var placeholder := model.get_node("../Placeholder") as Node3D
	var files_present := ResourceLoader.exists(model.folder.path_join(model.model_file))
	if not files_present:
		check(not model.loaded and placeholder.visible, "%s : sans fichiers, le modèle provisoire doit rester visible" % who)
		return
	check(model.loaded, "%s : le modèle Mixamo aurait dû se charger" % who)
	check(not placeholder.visible, "%s : le modèle provisoire doit être caché" % who)
	for anim_name: String in expected:
		check(model.has_animation(anim_name), "%s : animation « %s » manquante" % [who, anim_name])
	if model.loaded:
		var meshes := model.model.find_children("*", "MeshInstance3D", true, false)
		check(not meshes.is_empty(), "%s : aucun maillage dans le modèle" % who)
		var height := 0.0
		for node in meshes:
			height = maxf(height, (node as MeshInstance3D).get_aabb().size.y * model.model.scale.y)
		check(height > 1.4 and height < 2.2, "%s : taille anormale (%.2f m)" % [who, height])


func test_character_models() -> void:
	_check_model(zone.ally.model, "Moussa", ["idle", "parle", "crie", "colere", "decu"])
	var revenant := _spawn_revenant(Vector2i(8, 16))
	await _frames(2)
	_check_model(revenant.model, "Revenant", ["idle", "marche", "course", "attaque", "touche", "releve", "mort"])
	if not revenant.model.loaded:
		return
	var model := revenant.model
	check(model._info["variants"]["attaque"].size() == 3, "3 attaques différentes attendues")
	check(model.natural_speed("course") > 1.5, "la course doit avoir une vitesse naturelle (%.2f m/s)" % model.natural_speed("course"))
	check(model.natural_speed("marche") > 0.2, "la marche doit avoir une vitesse naturelle (%.2f m/s)" % model.natural_speed("marche"))
	# Poursuite : il court, et ses pieds suivent sa vitesse
	_place_player(Vector2i(2, 16), EAST)
	await _frames(30)
	check(model.current_animation() in ["course", "marche"], "le Revenant qui poursuit doit courir (%s)" % model.current_animation())
	revenant.take_damage(9999)
	await _frames(2)
	check(model.current_animation() == "mort", "animation de mort attendue (%s)" % model.current_animation())
	check(not revenant.get_node("Visual/EyeGlow").visible, "la lueur des yeux doit s'éteindre à la mort")


func test_revenant_rises() -> void:
	var revenant := _spawn_revenant(Vector2i(8, 16))
	await _frames(2)
	if not revenant.model.loaded:
		return
	_place_player(Vector2i(2, 16), EAST)
	var start := revenant.global_position
	revenant.rise()
	await _frames(60)
	check(revenant.is_rising() and revenant.model.current_animation() == "releve", "le Revenant doit d'abord se relever")
	check(revenant.global_position.distance_to(start) < 0.1, "il ne doit pas bouger pendant qu'il se relève")
	await _frames(200)
	check(not revenant.is_rising(), "il doit avoir fini de se relever")
	await _frames(30)
	check(revenant.global_position.distance_to(start) > 0.5, "une fois debout, il doit poursuivre Stanley")


func test_moussa_line_animations() -> void:
	if not zone.ally.model.loaded:
		return
	_place_player(Vector2i(11, 12), NORTH)
	zone._on_character_interacted(zone.ally)
	await get_tree().process_frame
	check(zone.ally.model.current_animation() == "crie", "« Pas un geste ! » : Moussa doit crier (%s)" % zone.ally.model.current_animation())
	zone.dialogue_box.advance()  # fin du texte
	zone.dialogue_box.advance()  # « Tu cherches des survivants ? … » (Stanley ne parle pas)
	await get_tree().process_frame
	check(zone.ally.model.current_animation() == "decu", "le village brûlé : Moussa est abattu (%s)" % zone.ally.model.current_animation())
	await _run_dialogue()
	check(zone.ally.model.current_animation() == "idle", "après la discussion, Moussa revient au repos")


const FIXTURE_VOICES := "res://tests/fixtures/voix"


## Attend en temps réel (la voix est jouée par le moteur audio, en temps réel).
func _wait_real(seconds: float, condition: Callable) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until and not condition.call():
		await get_tree().process_frame


func test_moussa_stops_after_line() -> void:
	if not zone.ally.model.loaded:
		return
	_place_player(Vector2i(11, 12), NORTH)
	zone._on_character_interacted(zone.ally)  # « Pas un geste ! … »
	await get_tree().process_frame
	check(zone.ally.model.current_animation() == "crie", "il crie pendant sa réplique")
	await _wait_real(12.0, func() -> bool: return not zone.dialogue_box.is_speaking())
	await _frames(2)
	check(zone.dialogue_box.active and zone.dialogue_box.current_text().begins_with("Pas un geste"), "le texte reste affiché")
	check(zone.ally.model.current_animation() == "idle", "réplique dite : il revient au repos au lieu de répéter son geste (%s)" % zone.ally.model.current_animation())
	await _run_dialogue()


func test_voice_line() -> void:
	zone.dialogue_box.voice_root = FIXTURE_VOICES
	GameState.set_flag("met_moussa")  # dialogue « moussa_attente »
	_place_player(Vector2i(11, 12), NORTH)
	zone._on_character_interacted(zone.ally)
	await get_tree().process_frame
	var box = zone.dialogue_box
	check(box.is_voice_playing(), "la voix off de la réplique doit jouer")
	check(Music.is_ducked(), "la musique doit s'effacer pendant le dialogue")
	if zone.ally.model.loaded:
		check(zone.ally.model.current_animation() == "crie", "Moussa gesticule pendant la voix")
	await _wait_real(3.0, func() -> bool: return not box.is_voice_playing())
	await _frames(2)
	check(not box.is_speaking(), "la voix finie, la réplique est dite")
	if zone.ally.model.loaded:
		check(zone.ally.model.current_animation() == "idle", "la voix finie, Moussa revient au repos")
	await _run_dialogue()
	check(not Music.is_ducked(), "le dialogue fini, la musique revient")


func test_narration_voice() -> void:
	Story.new_game()  # étape « introduction »
	var screen: Control = TEXT_SCENE.instantiate()
	screen.voice_root = FIXTURE_VOICES
	screen.narration_delay = 0.3
	add_child(screen)
	await _frames(2)
	check(not screen.is_narrating(), "on entend d'abord l'ambiance, la voix vient juste après")
	check(Music.is_ducked(), "l'ambiance baisse pour laisser place à la narration")
	await _wait_real(2.0, func() -> bool: return screen.is_narrating())
	check(screen.is_narrating(), "la page 1 de l'introduction doit être lue")
	await _wait_real(1.0, func() -> bool: return is_equal_approx(Music.duck_volume_db(), screen.NARRATION_DUCK_DB))
	check(is_equal_approx(Music.duck_volume_db(), screen.NARRATION_DUCK_DB),
			"sous la narration, l'ambiance baisse un peu sans disparaître (%.1f dB)" % Music.duck_volume_db())
	screen.auto_next_delay = 0.2
	await _wait_real(3.0, func() -> bool: return screen.page_index == 1)
	check(screen.page_index == 1, "la voix finie, la page suivante vient seule")
	check(not screen.is_narrating() and not Music.is_ducked(), "page 2 sans voix enregistrée : muette, ambiance à plein volume")
	await _wait_real(1.0, func() -> bool: return false)
	check(screen.page_index == 1, "sans voix, la page attend le joueur")
	screen.skip()


func test_story_texts() -> void:
	# Stanley ne parle jamais : le joueur choisit ses réponses, seul Moussa parle.
	for file in DirAccess.get_files_at("res://data/dialogues"):
		if not file.ends_with(".json"):
			continue
		var nodes: Dictionary = Story.load_json("res://data/dialogues/" + file).get("nodes", {})
		for node_id: String in nodes:
			check((nodes[node_id] as Dictionary).get("speaker", "") != "Stanley", "%s / %s : Stanley ne doit pas parler" % [file, node_id])
	# Les textes des voix off (ElevenLabs) sont à jour avec les dialogues et les pages
	var voice_data := Story.load_json("res://assets/voix/voix_off.json")
	check(not voice_data.is_empty(), "assets/voix/voix_off.json manquant : lancer tools/voice_script.gd")
	for part: Dictionary in voice_data.get("parts", []):
		var expected := {}  # fichier → texte affiché dans le jeu
		var dialogue := "res://data/dialogues/%s.json" % part["name"]
		if FileAccess.file_exists(dialogue):
			var nodes: Dictionary = Story.load_json(dialogue).get("nodes", {})
			for node_id: String in nodes:
				expected[node_id] = str((nodes[node_id] as Dictionary).get("text", ""))
		else:
			var pages: Array = Story.load_json("res://data/textes/%s.json" % part["name"]).get("pages", [])
			for i in pages.size():
				if pages[i].get("narration", true):
					expected["page_%d" % (i + 1)] = "%s. %s" % [pages[i].get("title", ""), pages[i].get("text", "")]
		var lines: Array = part["lines"]
		check(lines.size() == expected.size(), "voix off « %s » pas à jour : relancer tools/voice_script.gd" % part["name"])
		for line: Dictionary in lines:
			check(expected.get(line["file"], "") == line["source"],
					"voix off « %s/%s » pas à jour : relancer tools/voice_script.gd" % [part["name"], line["file"]])
	# Chaque page de texte a une ambiance qui existe
	for file in DirAccess.get_files_at("res://data/textes"):
		if not file.ends_with(".json"):
			continue
		var data := Story.load_json("res://data/textes/" + file)
		for page: Dictionary in data.get("pages", []):
			var scene: String = page.get("background", "")
			check(scene.is_empty() or StoryBackground.STYLES.has(scene), "%s : fond « %s » inconnu" % [file, scene])
			var track: String = page.get("music", data.get("music", "theme"))
			check(Music.has_track(track), "%s : ambiance « %s » introuvable" % [file, track])


func test_gait() -> void:
	var player := _place_player(Vector2i(7, 15), NORTH)
	var lowest := 0.0
	Input.action_press("move_forward")
	for i in 60:
		await get_tree().physics_frame
		lowest = minf(lowest, player.camera.position.y)
	check(lowest < -0.02, "la tête doit monter et descendre à chaque pas (%.3f)" % lowest)
	Input.action_release("move_forward")
	await get_tree().physics_frame
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	check(speed > 0.5, "Stanley ne doit pas s'arrêter net (%.2f m/s juste après)" % speed)
	await _frames(60)
	check(Vector2(player.velocity.x, player.velocity.z).length() < 0.1, "il doit finir par s'arrêter")
	check(absf(player.camera.position.y) < 0.02, "à l'arrêt, la tête revient au repos")
	Settings.head_bob = false  # option désactivée
	Input.action_press("move_forward")
	await _frames(40)
	Input.action_release("move_forward")
	check(player.camera.position.length() < 0.001, "sans balancement, la caméra ne bouge pas")


func test_world_sounds() -> void:
	for sound in ["pas_1", "feu", "grogne_1", "grogne_3", "cri_1", "cri_2", "rale", "frappe", "douleur"]:
		check(Sfx.stream(sound) != null, "son manquant : %s" % sound)
	# Un crépitement de feu par case brûlée de la carte
	var burnt := 0
	for row in zone.level.grid:
		burnt += row.count("B")
	check(zone.level.fire_sounds.size() == burnt, "%d cases brûlées, %d feux" % [burnt, zone.level.fire_sounds.size()])
	check(zone.level.fire_sounds.all(func(f: AudioStreamPlayer3D) -> bool: return f.playing), "les feux doivent crépiter")
	# « Tu les entends ? » : des cris depuis les 3 repères des Revenants
	zone.dialogue_box.start("moussa_rencontre")
	var steps := 0
	while zone.dialogue_box.active and not zone.dialogue_box.current_text().contains("Tu les entends") and steps < 30:
		if zone.dialogue_box.has_choices() and not zone.dialogue_box.is_typing():
			zone.dialogue_box.choose(0)
		else:
			zone.dialogue_box.advance()
		steps += 1
		await get_tree().process_frame
	check(zone.sounds_played == zone.level.marker_positions("R").size(), "on doit entendre les Revenants crier avant de les voir (%d cris)" % zone.sounds_played)
	await _run_dialogue()


func test_end_screen_dancer() -> void:
	Story.new_game()
	Story.complete_step()
	Story.complete_step()  # étape « a_suivre »
	var screen: Control = TEXT_SCENE.instantiate()
	add_child(screen)
	await _frames(2)
	check(screen.dancer == null or not screen.dancer.visible, "pas de danseur sur la première page")
	screen.next_page()
	await _frames(5)
	check(screen.dancer != null and screen.dancer.visible, "la page « Fin de la démo » doit afficher le zombie qui danse")
	if screen.dancer:
		var model: CharacterModel = screen.dancer.get_node("SubViewport/Model")
		if ResourceLoader.exists(model.folder.path_join(model.model_file)):
			check(model.loaded and model.current_animation() == "danse", "le zombie doit danser Thriller (%s)" % model.current_animation())


func test_music() -> void:
	for track in ["theme", "ambiance_village", "combat", "intro_savane", "intro_radio", "intro_dispensaire",
			"intro_attaque", "intro_route", "intro_fuite"]:
		check(Music.has_track(track), "morceau manquant : %s" % track)
	check(Music.current == "ambiance_village", "la zone doit jouer l'ambiance du village (%s)" % Music.current)
	zone.spawn_wave("revenants")
	check(Music.current == "combat", "l'apparition des Revenants doit lancer la musique de combat")
	await _clear_all_waves()
	check(Music.current == "ambiance_village", "après le combat, retour à l'ambiance du village (%s)" % Music.current)
	Settings.music_volume = 0.5
	Settings.apply()
	var bus := AudioServer.get_bus_index(Settings.MUSIC_BUS)
	check(bus != -1 and is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.5)), "le réglage Musique doit agir sur sa piste audio")


# --- Menus -----------------------------------------------------------------------

func test_main_menu() -> void:
	var menu: Node3D = MENU_SCENE.instantiate()
	add_child(menu)
	await _frames(2)
	check(not menu._continue_button.visible, "pas de sauvegarde : « Continuer » doit être caché")
	check(menu._new_button.has_focus(), "« Nouvelle partie » doit être sélectionné")
	Story.new_game()
	menu.refresh()
	check(menu._continue_button.visible and menu._continue_button.has_focus(), "avec une sauvegarde, « Continuer » doit être proposé en premier")
	check(menu._save_label.text.contains("Introduction"), "l'étape sauvegardée doit s'afficher (%s)" % menu._save_label.text)
	menu._on_new_game()
	check(menu._confirm.visible and menu._confirm_no.has_focus(), "écraser une partie doit demander confirmation, « Non » sélectionné")
	await _press_button(JOY_BUTTON_B)  # Rond / B : annuler
	check(not menu._confirm.visible and menu._new_button.has_focus(), "Rond/B doit annuler la confirmation")


func test_options() -> void:
	Settings.mouse_sensitivity = 1.7
	Settings.invert_y = true
	Settings.master_volume = 0.35
	Settings.save_settings()
	Settings.reset_to_defaults()
	Settings.load_settings()
	check(is_equal_approx(Settings.mouse_sensitivity, 1.7), "sensibilité souris relue : %.2f" % Settings.mouse_sensitivity)
	check(Settings.invert_y, "axe inversé relu")
	check(is_equal_approx(Settings.master_volume, 0.35), "volume relu : %.2f" % Settings.master_volume)
	var options := OptionsMenu.new()
	add_child(options)
	options.open()
	check(options._first_control.has_focus(), "le premier réglage doit être sélectionné")
	var slider: HSlider = options._sliders["stick_sensitivity"]
	slider.value = 2.0
	check(is_equal_approx(Settings.stick_sensitivity, 2.0), "le curseur doit régler la sensibilité manette")
	check(options._value_labels["stick_sensitivity"].text == "× 2.0", "valeur affichée : %s" % options._value_labels["stick_sensitivity"].text)
	await _press_button(JOY_BUTTON_B)
	check(not options.visible, "Rond/B doit fermer les options")


func test_pause_menu() -> void:
	var pause = zone.pause_menu
	pause.open()
	check(get_tree().paused and pause.is_open, "le menu pause devrait mettre le jeu en pause")
	check(not zone.hud.visible, "le HUD doit être masqué pendant la pause")
	pause.open_options()
	check(pause._options.visible, "le bouton Options doit ouvrir les options")
	await _press_button(JOY_BUTTON_B)
	check(not pause._options.visible and pause.is_open, "Rond/B ferme les options mais pas la pause")
	pause.close()
	check(not get_tree().paused and zone.hud.visible, "fermer le menu devrait reprendre le jeu")
	zone.dialogue_box.start("moussa_attente")
	check(not pause._can_open(), "le menu pause ne doit pas s'ouvrir pendant un dialogue")
	await _run_dialogue()


func test_prompt_device() -> void:
	_joy_button(JOY_BUTTON_A, true)
	await get_tree().process_frame
	_joy_button(JOY_BUTTON_A, false)
	await get_tree().process_frame
	check(GameInput.using_gamepad, "un bouton de manette devrait activer l'affichage manette")
	var expected := "(%s)" % GameInput.label("interact", GameInput.pad_family)
	check(GameInput.prompt("interact") == expected, "invite manette : %s" % GameInput.prompt("interact"))
	await _press_key(KEY_E)
	check(not GameInput.using_gamepad, "une touche du clavier devrait revenir à l'affichage clavier")
	check(GameInput.prompt("interact") == "[E]", "invite clavier : %s" % GameInput.prompt("interact"))


func test_pad_families() -> void:
	for pad_name in ["DualSense Wireless Controller", "PS4 Controller", "Wireless Controller", "Sony PlayStation 5 Controller"]:
		check(GameInput.family_for_name(pad_name) == "playstation", "%s devrait être reconnue comme PlayStation" % pad_name)
	for pad_name in ["Xbox Series Controller", "XInput Controller", "Generic USB Joystick"]:
		check(GameInput.family_for_name(pad_name) == "xbox", "%s devrait garder les noms Xbox" % pad_name)
	check(GameInput.label("interact", "playstation") == "Carré", "Parler = Carré sur PlayStation")
	check(GameInput.label("jump", "playstation") == "Croix", "Sauter = Croix sur PlayStation")
	check(GameInput.label("fire", "playstation") == "R2", "Tirer = R2 sur PlayStation")
	check(GameInput.label("pause", "playstation") == "Options", "Pause = Options sur PlayStation")
	check(GameInput.label("interact", "xbox") == "X", "Parler = X sur Xbox")
	for action: String in GameInput.PROMPTS:
		for device in ["desk", "xbox", "playstation"]:
			check(GameInput.label(action, device) != "?", "%s n'a pas de nom pour %s" % [action, device])
	var saved: String = GameInput.pad_family
	GameInput.pad_family = "playstation"
	zone.pause_menu.open()
	check(zone.pause_menu._pad_header.text == "MANETTE PLAYSTATION", "en-tête : %s" % zone.pause_menu._pad_header.text)
	zone.pause_menu.close()
	GameInput.pad_family = saved
