extends Node
## Prend des captures d'écran du jeu (vérification visuelle).
## Lancement (avec fenêtre, pas en --headless) :
##   tools\godot\Godot_v4.7.2-stable_win64_console.exe --path godot res://tests/screenshot.tscn -- --no-capture --out=C:/chemin/dossier [--pad=playstation]

const MENU_SCENE := preload("res://scenes/main_menu.tscn")
const TEXT_SCENE := preload("res://scenes/text_screen.tscn")
const ZONE_SCENE := preload("res://scenes/zone.tscn")

var _out_dir := "user://screenshots"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.trim_prefix("--out=")
		elif arg.begins_with("--pad="):  # ex. --pad=playstation : affiche les boutons de cette manette
			GameInput.pad_family = arg.trim_prefix("--pad=")
			GameInput.using_gamepad = true
	DirAccess.make_dir_recursive_absolute(_out_dir)
	process_mode = Node.PROCESS_MODE_ALWAYS
	Story.auto_navigate = false  # on montre les écrans un par un, sans enchaîner
	Story.save_path = "user://test_captures.json"
	Story.delete_save()
	await _capture_all()
	Story.delete_save()
	Story.quit_game()  # comme le bouton « Quitter » : coupe musique et sons avant de fermer


func _capture_all() -> void:
	# 1. Menu principal
	var menu := MENU_SCENE.instantiate()
	add_child(menu)
	await _wait(90)
	await _shot("1_menu_principal")
	menu.queue_free()
	await _wait(2)

	# 2. Introduction
	Story.new_game()
	var intro := TEXT_SCENE.instantiate()
	add_child(intro)
	intro.auto_next_delay = 9999.0  # on change de page nous-mêmes
	for page in intro.pages.size():  # chaque page, avec son fond animé
		await _wait(150)
		await _shot("2_introduction_page_%d" % (page + 1))
		if page < intro.pages.size() - 1:
			intro.next_page()
	intro.queue_free()
	await _wait(2)

	# 3. Arrivée au village, sans arme
	var zone := ZONE_SCENE.instantiate()
	zone.mission_path = "res://data/missions/village.json"
	zone.auto_restart = false
	add_child(zone)
	var player: Player = zone.player
	var level: Level = zone.level
	_place(player, level, Vector2i(11, 12), 0.0)
	await _wait(40)
	await _shot("3_village_sans_arme")

	# 4. Moussa donne l'AK-47 (choix de réponse)
	var box = zone.dialogue_box
	box.start("moussa_rencontre")
	while box.active and not (box.has_choices() and box.current_text().contains("AK")):
		if box.has_choices():
			box.choose(0)
		else:
			box.advance()
		await get_tree().process_frame
	box.advance()
	await _wait(10)
	await _shot("4_moussa_donne_ak")
	while box.active:
		if box.has_choices():
			box.choose(0)
		else:
			box.advance()
		await get_tree().process_frame

	# 5. Un Revenant se relève, puis court vers Stanley, puis tombe
	_place(player, level, Vector2i(2, 16), -PI / 2.0)
	var revenant: Revenant = level.spawn_revenant(level.cell_to_world(Vector2i(6, 16)), player)
	revenant.rotation.y = PI / 2.0
	revenant.rise()
	await _wait(70)
	await _shot("5a_revenant_se_releve")
	await _wait_until(func() -> bool: return not revenant.is_rising(), 400)
	revenant.global_position = level.cell_to_world(Vector2i(9, 16))
	await _wait(25)
	await _shot("5b_revenant_court")
	revenant.take_damage(9999)
	await _wait(90)
	await _shot("5c_revenant_mort")

	# 5d. Gros plan sur un Revenant, au soleil, puis en pleine attaque
	_place(player, level, Vector2i(5, 14), -PI / 2.0)
	var close: Revenant = level.spawn_revenant(level.cell_to_world(Vector2i(7, 14)), player)
	close.set_physics_process(false)
	close.rotation.y = PI / 2.0  # face à Stanley
	await _wait(40)
	await _shot("5d_revenant_gros_plan")
	close.model.play("attaque", 0.1, 1.0, true)
	await _wait(25)
	await _shot("5e_revenant_attaque")
	close.queue_free()

	# 6. Menu pause, puis options
	zone.pause_menu.open()
	await _wait(10)
	await _shot("6_pause")
	zone.pause_menu.open_options()
	await _wait(10)
	await _shot("7_options")
	zone.queue_free()
	await _wait(2)

	# 8. Fin de la démo : le zombie danse Thriller
	Story.complete_step()
	Story.complete_step()  # étape « a_suivre »
	var outro := TEXT_SCENE.instantiate()
	add_child(outro)
	await _wait(5)
	outro.next_page()
	await _wait(150)
	await _shot("8_fin_danseur")


func _place(player: Player, level: Level, cell: Vector2i, yaw: float) -> void:
	player.global_position = level.cell_to_world(cell)
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	player.head.rotation = Vector3.ZERO


func _wait_until(condition: Callable, max_frames: int) -> void:
	for i in max_frames:
		if condition.call():
			return
		await get_tree().process_frame


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(shot_name + ".png")
	image.save_png(path)
	print("Capture : ", path)
