class_name Revenant
extends CharacterBody3D
## Soldat du général Willy Malo ramené à la vie.
## Erre dans la zone, repère le joueur à vue ou au bruit des tirs, le poursuit
## en contournant les obstacles (A* sur la grille du niveau) et frappe au corps à corps.

signal died(revenant: Revenant)

enum State { WANDER, CHASE, ATTACK, DEAD }

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const EYE_HEIGHT := 1.6

@export var max_health := 120
@export var wander_speed := 0.75  ## démarche traînante de zombie
@export var chase_speed := 3.3
@export var attack_range := 1.7
@export var attack_damage := 15
@export var attack_cooldown := 1.2
@export var sight_range := 22.0
@export var memory_time := 6.0      ## secondes avant d'abandonner une piste
@export var repath_interval := 0.4

@onready var visual: Node3D = $Visual
@onready var model: CharacterModel = $Visual/Model
@onready var collision: CollisionShape3D = $CollisionShape3D

var health: int
var state := State.WANDER
var level: Node = null   # Level, typé Node pour éviter une dépendance circulaire
var player: Player = null

var _path: Array[Vector3] = []
var _target := Vector3.ZERO
var _repath_timer := 0.0
var _attack_timer := 0.0
var _wander_timer := 0.0
var _time_since_alert := INF
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _meshes: Array[MeshInstance3D] = []
var _hit_overlay: StandardMaterial3D
var _one_shot := ""  ## animation jouée une fois en cours (attaque, touche)
var _rising := false  ## en train de se relever du sol (apparition)
var _growl_timer := 0.0  ## prochain grognement
var _rise_timeout := 0.0


func _ready() -> void:
	add_to_group("enemies")
	health = max_health
	_wander_timer = randf_range(0.5, 2.0)
	_growl_timer = randf_range(1.5, 5.0)
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(node as MeshInstance3D)
	_hit_overlay = StandardMaterial3D.new()
	_hit_overlay.albedo_color = Color(1.0, 0.25, 0.1, 0.55)
	_hit_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hit_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	model.animation_finished.connect(func(anim_name: String) -> void:
		if anim_name == _one_shot:
			_one_shot = ""
		if anim_name == "releve":
			_rising = false)


func setup(level_node: Node, target: Player) -> void:
	level = level_node
	player = target


func is_alive() -> bool:
	return state != State.DEAD


## Vrai si aucun mur ne se trouve entre les yeux du Revenant et le joueur.
func can_see_player() -> bool:
	if player == null or not is_instance_valid(player) or player.is_dead:
		return false
	var eye := global_position + Vector3.UP * EYE_HEIGHT
	var chest := player.global_position + Vector3.UP * 1.2
	if eye.distance_to(chest) > sight_range:
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, chest, LAYER_WORLD | LAYER_PLAYER, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit["collider"] == player


## Appelé quand le joueur tire : le Revenant vient voir s'il est assez près.
func on_noise(where: Vector3, radius: float) -> void:
	if state != State.DEAD and global_position.distance_to(where) <= radius:
		_alert(where)


func take_damage(amount: int) -> void:
	if state == State.DEAD:
		return
	health -= amount
	_flash()
	Sfx.play_at("hit", global_position + Vector3.UP, -2.0, randf_range(0.9, 1.1))
	if health > 0 and randf() < 0.6:
		_voice("douleur", -4.0)
	if player:
		_alert(player.global_position)
	if health <= 0:
		_die()
	elif _one_shot != "attaque" and not _rising:
		_play_once("touche")


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta
	if _rising:
		_rise_timeout -= delta
		if _rise_timeout <= 0.0:
			_rising = false
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_time_since_alert += delta
	_growl_timer -= delta
	if _growl_timer <= 0.0:  # grogne de temps en temps, plus souvent en chasse
		_voice("grogne", -6.0)
		_growl_timer = randf_range(2.5, 5.0) if state == State.CHASE else randf_range(5.0, 10.0)

	var sees := can_see_player()
	if sees:
		_alert(player.global_position)

	var desired := Vector3.ZERO
	match state:
		State.WANDER:
			desired = _wander(delta)
		State.CHASE:
			desired = _chase(delta, sees)
		State.ATTACK:
			desired = _attack(sees)

	velocity.x = desired.x
	velocity.z = desired.z
	if Vector2(desired.x, desired.z).length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-desired.x, -desired.z), clampf(delta * 8.0, 0.0, 1.0))
	move_and_slide()
	_update_animation(Vector2(desired.x, desired.z).length())


## Choisit l'animation selon la vitesse (si le vrai modèle est chargé).
func _update_animation(speed: float) -> void:
	if not _one_shot.is_empty():
		return
	if speed < 0.1:
		model.play("idle")
	elif speed > wander_speed + 0.5:
		model.play("course", 0.2, _step_rate("course", speed))
	else:
		model.play("marche", 0.2, _step_rate("marche", speed))


## Vitesse de l'animation pour que les pieds suivent le déplacement réel.
func _step_rate(anim_name: String, speed: float) -> float:
	var natural := model.natural_speed(anim_name)
	return clampf(speed / natural, 0.6, 1.8) if natural > 0.05 else 1.0


## Le Revenant se relève du sol avant d'attaquer (apparition d'une vague).
func rise() -> void:
	if not model.has_animation("releve"):
		return
	_rising = true
	_rise_timeout = 6.0
	_voice("grogne", -3.0)
	_one_shot = "releve"
	model.play("releve", 0.0, 1.0, true)


func is_rising() -> bool:
	return _rising


## Joue une animation une seule fois (attaque, coup reçu) ; renvoie false si
## elle n'existe pas (modèle provisoire).
func _play_once(anim_name: String) -> bool:
	if not model.has_animation(anim_name):
		return false
	_one_shot = anim_name
	model.play(anim_name, 0.1, 1.0, true)
	return true


## Voix du Revenant (grogne, cri, frappe, douleur, rale), à sa position.
func _voice(sound: String, volume_db := 0.0) -> void:
	Sfx.play_at_variant(sound, global_position + Vector3.UP * 1.6, volume_db, randf_range(0.88, 1.08))


func _alert(where: Vector3) -> void:
	if state == State.WANDER:
		_voice("cri", 0.0)  # il a repéré Stanley
		_growl_timer = randf_range(2.0, 4.0)
	_target = where
	_time_since_alert = 0.0
	if state != State.ATTACK:
		state = State.CHASE


func _wander(delta: float) -> Vector3:
	_wander_timer -= delta
	if _wander_timer <= 0.0 and level:
		_wander_timer = randf_range(3.0, 6.0)
		var spot: Vector3 = level.random_free_position_near(global_position, 3)
		_path = level.find_path(global_position, spot)
	return _follow_path(wander_speed)


func _chase(delta: float, sees: bool) -> Vector3:
	if sees:
		var to_player := player.global_position - global_position
		to_player.y = 0.0
		if to_player.length() <= attack_range:
			state = State.ATTACK
			return Vector3.ZERO
		if to_player.length() < 6.0:
			return to_player.normalized() * chase_speed  # tout droit quand il est proche et visible
	if _time_since_alert > memory_time:
		state = State.WANDER
		_path.clear()
		return Vector3.ZERO
	_repath_timer -= delta
	if _repath_timer <= 0.0 and level:
		_repath_timer = repath_interval
		_path = level.find_path(global_position, _target)
	return _follow_path(chase_speed)


func _attack(sees: bool) -> Vector3:
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	if not sees or to_player.length() > attack_range + 0.3:
		state = State.CHASE
		return Vector3.ZERO
	rotation.y = atan2(-to_player.x, -to_player.z)
	if _attack_timer <= 0.0:
		_attack_timer = attack_cooldown
		_voice("frappe", -2.0)
		if not _play_once("attaque"):
			_lunge()
		player.take_damage(attack_damage)
	return Vector3.ZERO


func _follow_path(speed: float) -> Vector3:
	while not _path.is_empty():
		var to_next := _path[0] - global_position
		to_next.y = 0.0
		if to_next.length() < 0.35:
			_path.remove_at(0)
			continue
		return to_next.normalized() * speed
	return Vector3.ZERO


func _lunge() -> void:
	var tween := create_tween()
	tween.tween_property(visual, "position:z", -0.35, 0.12)
	tween.tween_property(visual, "position:z", 0.0, 0.25)


func _flash() -> void:
	for mesh in _meshes:
		mesh.material_overlay = _hit_overlay
	var tween := create_tween()
	tween.tween_interval(0.08)
	tween.tween_callback(func() -> void:
		for mesh in _meshes:
			mesh.material_overlay = null)


func _die() -> void:
	state = State.DEAD
	remove_from_group("enemies")
	velocity = Vector3.ZERO
	collision.set_deferred("disabled", true)
	_voice("rale", 0.0)
	_one_shot = "mort"
	_rising = false
	var eye_glow := visual.get_node_or_null("EyeGlow") as Light3D
	if eye_glow:
		eye_glow.visible = false  # plus de lueur rouge sur un corps sans vie
	if model.has_animation("mort"):
		model.play("mort", 0.1, 1.0, true)
	else:
		# Modèle provisoire : il bascule en arrière
		var tween := create_tween().set_parallel(true)
		tween.tween_property(visual, "rotation_degrees:x", -88.0, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.tween_property(visual, "position:y", 0.25, 0.6)
	died.emit(self)
