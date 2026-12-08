extends Node
## Vérifie que quitter le jeu ne laisse aucun son en mémoire : le menu principal
## tourne (avec sa musique), puis on quitte comme le bouton « Quitter ».
## Lancement : ... --headless --path godot res://tests/quit_check.tscn
## La sortie ne doit contenir ni « leaked » ni « still in use ».


func _ready() -> void:
	add_child(load("res://scenes/main_menu.tscn").instantiate())
	for i in 60:
		await get_tree().process_frame
	Story.quit_game()
