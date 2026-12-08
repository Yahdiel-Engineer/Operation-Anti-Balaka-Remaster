extends Node3D
## Une zone jouable. Tout son contenu vient d'un fichier de mission
## (data/missions/*.json) : la carte, Stanley armé ou non, les personnages et
## leurs dialogues, les vagues d'ennemis et les objectifs. Ce script relie le
## tout et réagit aux actions déclenchées par les dialogues.
##
## Actions de dialogue reconnues :
##   "give_weapon"        Stanley reçoit l'AK-47
##   "spawn:<vague>"      fait apparaître une vague d'ennemis (ex. spawn:revenants)
##   "checkpoint"         point de sauvegarde : mourir reprend ici, pas au début
##   "end_zone"           termine la zone et passe à l'étape suivante de l'histoire

const DEFAULT_MISSION := "res://data/missions/village.json"

## Mission à jouer. Vide = celle de l'étape en cours de l'histoire.
@export_file("*.json") var mission_path := ""
@export var auto_restart := true  ## recommence la zone après la mort (désactivé dans les tests)
@export var end_delay := 4.0      ## secondes entre la fin de zone et l'étape suivante

@onready var level: Level = $Level
@onready var player: Player = $Player
@onready var hud: CanvasLayer = $HUD
@onready var dialogue_box: CanvasLayer = $DialogueBox
@onready var pause_menu: CanvasLayer = $PauseMenu

var mission: Dictionary = {}
var characters := {}   ## repère sur la carte -> Ally
var ally: Ally         ## premier personnage de la zone
var waves := {}        ## id de vague -> {"total", "killed", "enemies"}
var wave_pause := 5.0  ## secondes de répit entre deux vagues
var _wave_timer: Tween
var finished := false
var _talking_to: Ally = null  ## personnage en pleine discussion
var sounds_played := 0  ## sons de réplique joués depuis des repères (pour les tests)


func _ready() -> void:
	if mission_path.is_empty():
		mission_path = Story.current_step().get("mission", DEFAULT_MISSION)
	mission = Story.load_json(mission_path)
	GameState.restore(Story.checkpoint_flags)
	print("[Zone] %s (%s)" % [mission.get("title", "?"), mission_path])

	level.layout_path = mission.get("level", level.layout_path)
	level.build()
	player.global_position = level.player_spawn
	player.set_armed(bool(mission.get("armed", true)) or GameState.get_flag("has_ak47"))

	for marker: String in mission.get("characters", {}):
		var character := level.spawn_character(marker, mission["characters"][marker])
		if character == null:
			continue
		character.interacted.connect(_on_character_interacted)
		characters[marker] = character
		if ally == null:
			ally = character

	hud.bind_player(player)
	pause_menu.dialogue_box = dialogue_box
	pause_menu.player = player
	pause_menu.hud = hud
	player.died.connect(_on_player_died)
	GameState.action_requested.connect(_on_action_requested)
	# Le HUD s'efface pendant les discussions ; à la fermeture, on bloque un
	# instant les actions pour que la touche qui ferme ne relance pas tout.
	dialogue_box.dialogue_started.connect(func(_id: String) -> void: hud.visible = false)
	dialogue_box.dialogue_finished.connect(func(_id: String) -> void:
		hud.visible = true
		player.block_actions(0.3)
		_talking_to = null
		for character: Ally in characters.values():
			character.set_talking(false))
	dialogue_box.line_shown.connect(func(line: Dictionary) -> void:
		if _talking_to:
			_talking_to.on_line(line)
		if line.has("sound"):
			play_line_sound(line["sound"]))
	dialogue_box.speaking_finished.connect(func(line: Dictionary) -> void:
		if _talking_to:
			_talking_to.on_line_end(line))

	# Reprise à un point de sauvegarde : objectif et vagues en cours sont rétablis
	var resumed_objective := Story.checkpoint_objective
	GameState.set_objective(resumed_objective if not resumed_objective.is_empty() else mission.get("start_objective", ""))
	if not _resume_waves():
		_play_music("explore")  # pas de combat en cours : musique d'exploration


## Dialogue à lancer pour un personnage : la première règle dont le drapeau
## est vrai (ou qui n'a pas de condition) l'emporte.
func dialogue_for(character: Ally) -> String:
	for rule: Dictionary in character.dialogue_rules:
		if rule.has("if") and not GameState.get_flag(rule["if"]):
			continue
		return rule.get("dialogue", "")
	return ""


func _on_character_interacted(character: Ally) -> void:
	if dialogue_box.active or Story.is_changing_scene():
		return
	var id := dialogue_for(character)
	_talking_to = character
	if id.is_empty() or not dialogue_box.start(id):
		_talking_to = null


func _on_action_requested(action: String) -> void:
	if action == "give_weapon":
		_give_weapon()
	elif action.begins_with("spawn:"):
		spawn_wave(action.trim_prefix("spawn:"))
	elif action == "checkpoint":
		Story.save_checkpoint()
		hud.show_toast("Point de sauvegarde")
	elif action == "end_zone":
		end_zone()
	else:
		push_warning("Action de dialogue inconnue : %s" % action)


func _give_weapon() -> void:
	if player.armed:
		return
	GameState.set_flag("has_ak47")
	player.set_armed(true)
	Sfx.play("reload")
	hud.show_toast("AK-47 récupéré  ·  %s Tirer  ·  %s Recharger" % [GameInput.prompt("fire"), GameInput.prompt("reload")])


## Fait apparaître une vague. `resume` : la vague avait déjà commencé avant le
## point de sauvegarde, on la fait réapparaître en entier.
func spawn_wave(wave_id: String, resume := false) -> void:
	var definition: Dictionary = mission.get("waves", {}).get(wave_id, {})
	if definition.is_empty():
		push_warning("Vague inconnue : %s" % wave_id)
		return
	var flag := "vague_%s_apparue" % wave_id
	if GameState.get_flag(flag) and not resume:
		return
	if not resume:
		GameState.set_flag(flag)
	var enemies := level.spawn_enemies(definition.get("marker", "R"), player)
	waves[wave_id] = {"total": enemies.size(), "killed": 0, "enemies": enemies}
	var stats: Dictionary = definition.get("stats", {})  # vagues plus dures : plus rapides, plus solides…
	for enemy in enemies:
		for stat: String in stats:
			enemy.set(stat, stats[stat])
		enemy.health = enemy.max_health
		enemy.died.connect(_on_enemy_died.bind(wave_id))
		enemy.rise()  # les soldats tombés se relèvent
	if not resume:
		print("[Combat] Vague « %s » : %d Revenants" % [wave_id, enemies.size()])
	_update_wave_objective(wave_id)  # chaque Revenant grogne en se relevant
	_play_music("combat")


func _on_enemy_died(_enemy: Revenant, wave_id: String) -> void:
	var wave: Dictionary = waves[wave_id]
	wave["killed"] += 1
	print("[Combat] Ennemi éliminé (%d/%d)" % [wave["killed"], wave["total"]])
	if wave["killed"] < wave["total"]:
		_update_wave_objective(wave_id)
		return
	GameState.set_flag("vague_%s_terminee" % wave_id)
	var cleared: Dictionary = mission["waves"][wave_id].get("on_cleared", {})
	var flags: Dictionary = cleared.get("set", {})
	for flag: String in flags:
		GameState.set_flag(flag, flags[flag])
	if cleared.has("objective"):
		GameState.set_objective(cleared["objective"])
	if cleared.has("message"):
		hud.show_toast(cleared["message"])
	if cleared.get("resupply", false):
		player.resupply()
	var next: String = cleared.get("next_wave", "")
	if next.is_empty():
		_play_music("explore")
		return
	# Vague suivante après une courte pause (la musique de combat continue) ;
	# en cas de mort pendant la pause, on reprend directement à cette vague.
	Story.save_checkpoint()
	if _wave_timer:
		_wave_timer.kill()
	_wave_timer = create_tween()
	_wave_timer.tween_interval(maxf(wave_pause, 0.001))
	_wave_timer.tween_callback(spawn_wave.bind(next))


func _update_wave_objective(wave_id: String) -> void:
	var template: String = mission["waves"][wave_id].get("objective", "")
	if not template.is_empty():
		var wave: Dictionary = waves[wave_id]
		GameState.set_objective(template.format({"killed": wave["killed"], "total": wave["total"]}))


## Fait réapparaître les vagues qui étaient en cours au point de sauvegarde.
## Renvoie true si un combat reprend.
func _resume_waves() -> bool:
	var definitions: Dictionary = mission.get("waves", {})
	# On décide tout avant de faire apparaître quoi que ce soit (sinon une vague
	# lancée ici serait vue « en cours » plus loin dans la boucle et doublée)
	var to_spawn: Array[String] = []  # vagues en cours au point de sauvegarde
	var fresh: Array[String] = []     # vagues suivantes, pas encore commencées
	for wave_id: String in definitions:
		if GameState.get_flag("vague_%s_apparue" % wave_id) and not GameState.get_flag("vague_%s_terminee" % wave_id):
			to_spawn.append(wave_id)
		elif GameState.get_flag("vague_%s_terminee" % wave_id):
			# Mort pendant la pause entre deux vagues : la suivante arrive tout de suite
			var next: String = definitions[wave_id].get("on_cleared", {}).get("next_wave", "")
			if not next.is_empty() and not GameState.get_flag("vague_%s_apparue" % next):
				fresh.append(next)
	for wave_id in to_spawn:
		spawn_wave(wave_id, true)
	for wave_id in fresh:
		spawn_wave(wave_id)
	return not (to_spawn.is_empty() and fresh.is_empty())


## Son déclenché par une réplique : "sound": "nom" (joué tel quel), ou
## {"name": "cri", "marker": "R"} : joué depuis chaque repère de la carte, l'un
## après l'autre (ex. les Revenants qu'on entend avant de les voir).
func play_line_sound(spec: Variant) -> void:
	if spec is String:
		Sfx.play_variant(spec)
		return
	var definition: Dictionary = spec
	var spots := level.marker_positions(definition.get("marker", ""))
	if spots.is_empty():
		Sfx.play_variant(definition.get("name", ""))
		return
	for i in spots.size():
		var where: Vector3 = spots[i] + Vector3.UP * 1.6
		var timer := get_tree().create_timer(0.35 + i * 0.7, true)  # continue pendant le dialogue
		timer.timeout.connect(Sfx.play_at_variant.bind(definition.get("name", ""), where, 2.0, randf_range(0.85, 1.05)))
	sounds_played += spots.size()


## Joue la musique de la mission pour une ambiance (« explore », « combat »).
func _play_music(mood: String) -> void:
	var track: String = mission.get("music", {}).get(mood, "")
	if not track.is_empty():
		Music.play(track)


## Fin de zone : message, puis étape suivante de l'histoire après `end_delay`.
func end_zone() -> void:
	if finished:
		return
	finished = true
	GameState.set_flag("%s_termine" % mission.get("id", "zone"))
	var message: Array = mission.get("end_message", ["ZONE TERMINÉE", ""])
	GameState.set_objective("")
	hud.show_message(message[0], message[1] if message.size() > 1 else "")
	var tween := create_tween()
	tween.tween_interval(end_delay)
	tween.tween_callback(_leave_zone)


## Passe à l'étape suivante, mais seulement une fois la discussion en cours
## terminée (on peut encore parler à Moussa pendant le message de fin).
func _leave_zone() -> void:
	if dialogue_box.active:
		await dialogue_box.dialogue_finished
	Story.complete_step()


func _on_player_died() -> void:
	print("[Combat] Stanley est tombé")
	hud.show_death()
	if not auto_restart:
		return
	var tween := create_tween()
	tween.tween_interval(3.0)
	tween.tween_callback(Story.restart_step)
