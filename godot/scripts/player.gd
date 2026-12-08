class_name Player
extends CharacterBody3D
## Stanley Ndingbe, vu à la première personne.
## Déplacement, regard (souris ou stick droit), tir à l'AK-47, rechargement,
## interaction avec les personnages et dégâts reçus.

signal health_changed(current: int, maximum: int)
signal damaged(amount: int)
signal died
signal ammo_changed(in_mag: int, reserve: int)
signal reload_state_changed(reloading: bool)
signal hit_confirmed
signal interact_target_changed(label: String)
signal armed_changed(armed: bool)

# Couches de collision (voir godot/README.md)
const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_ENEMIES := 4
const LAYER_INTERACT := 8

@export_group("Déplacement")
@export var walk_speed := 4.0
@export var sprint_speed := 6.5
@export var acceleration := 9.0   ## démarrage progressif
@export var deceleration := 11.0  ## arrêt progressif (on ne s'arrête pas net)

@export_group("Démarche")
@export var steps_per_meter := 0.55  ## foulées par mètre parcouru
@export var bob_height := 0.045      ## mouvement vertical de la tête à chaque pas
@export var bob_sway := 0.03         ## balancement gauche-droite
@export var jump_velocity := 4.2

@export_group("Regard")
@export var mouse_sensitivity := 0.0025  ## radians par pixel
@export var stick_sensitivity := 2.8     ## radians par seconde, stick à fond
@export var max_pitch_degrees := 80.0

@export_group("Santé")
@export var max_health := 100

@export_group("Arme (AK-47)")
@export var damage := 20
@export var fire_interval := 0.11
@export var magazine_size := 30
@export var reserve_ammo := 90
@export var reload_time := 2.0
@export var weapon_range := 80.0
@export var noise_radius := 25.0  ## les Revenants dans ce rayon entendent le tir

@export_group("Interaction")
@export var interact_distance := 2.8

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var weapon_model: Node3D = $Head/Camera3D/WeaponModel
@onready var muzzle_light: OmniLight3D = $Head/Camera3D/WeaponModel/MuzzleLight

var health: int
var in_mag: int
var is_dead := false
var controls_enabled := true
var armed := true  ## faux tant que Stanley n'a pas d'arme

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _fire_cooldown := 0.0
var _reloading := false
var _reload_timer := 0.0
var _flash_timer := 0.0
var _interact_target: Node = null
var _weapon_rest := Vector3.ZERO
var _actions_blocked_until := 0  # en millisecondes (Time.get_ticks_msec)
var _bob_time := 0.0        # avance d'une demi-période (PI) à chaque pas
var _bob_amount := 0.0      # 0 à l'arrêt, 1 en marchant, plus en courant
var _weapon_bob := Vector3.ZERO
var _land_dip := 0.0        # flexion des jambes à l'atterrissage
var _was_on_floor := true
var _fall_speed := 0.0
var _full_reserve := 0  ## munitions de réserve au départ (ravitaillement)


## Ravitaillement entre deux vagues : santé et munitions au maximum.
func resupply() -> void:
	if is_dead:
		return
	health = max_health
	in_mag = magazine_size
	reserve_ammo = maxi(reserve_ammo, _full_reserve)
	health_changed.emit(health, max_health)
	ammo_changed.emit(in_mag, reserve_ammo)
	Sfx.play("reload")


func _ready() -> void:
	add_to_group("player")
	health = max_health
	in_mag = magazine_size
	_full_reserve = reserve_ammo
	_weapon_rest = weapon_model.position
	muzzle_light.visible = false
	GameInput.set_mouse_captured(true)


## Donne ou retire l'AK-47 (modèle visible, tir et rechargement possibles).
func set_armed(value: bool) -> void:
	armed = value
	weapon_model.visible = value
	armed_changed.emit(value)


## Ignore tir, saut, rechargement et interaction pendant `seconds`.
## Appelé à la fermeture d'un dialogue ou du menu pause : sans ça, la touche
## qui ferme le dialogue (Carré / E = « parler ») le relancerait aussitôt.
func block_actions(seconds: float) -> void:
	_actions_blocked_until = Time.get_ticks_msec() + int(seconds * 1000.0)


func _actions_allowed() -> bool:
	return controls_enabled and not is_dead and Time.get_ticks_msec() >= _actions_blocked_until


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or is_dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look((event as InputEventMouseMotion).relative * mouse_sensitivity * Settings.mouse_sensitivity)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta

	var move := Vector2.ZERO
	if controls_enabled and not is_dead:
		var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if stick != Vector2.ZERO:
			_look(stick * stick_sensitivity * Settings.stick_sensitivity * delta)
		move = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if Input.is_action_just_pressed("jump") and is_on_floor() and _actions_allowed():
			velocity.y = jump_velocity

	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	var wish := (transform.basis * Vector3(move.x, 0.0, move.y)) * speed
	var rate := acceleration if wish.length() > 0.1 else deceleration
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).lerp(wish, clampf(rate * delta, 0.0, 1.0))
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		_fall_speed = maxf(_fall_speed, -velocity.y)
	move_and_slide()

	_update_gait(delta, move)
	_update_weapon(delta)
	_update_interaction()


## Démarche : la tête monte et descend à chaque pas, balance légèrement,
## s'incline en pas chassé ; bruit de pas à chaque foulée, flexion à
## l'atterrissage. C'est ce qui évite l'impression de glisser.
func _update_gait(delta: float, move: Vector2) -> void:
	var grounded := is_on_floor()
	if grounded and not _was_on_floor:
		if _fall_speed > 2.5:
			_land_dip = clampf(_fall_speed * 0.015, 0.03, 0.14)
			Sfx.play_variant("pas", -12.0, 0.85)
		_fall_speed = 0.0
	_was_on_floor = grounded

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var moving := grounded and horizontal_speed > 0.4
	var target := clampf(horizontal_speed / walk_speed, 0.0, 1.6) if moving else 0.0
	_bob_amount = lerpf(_bob_amount, target, clampf(delta * 8.0, 0.0, 1.0))
	if moving:
		var before := _bob_time
		_bob_time += delta * horizontal_speed * steps_per_meter * PI
		if floori(before / PI) != floori(_bob_time / PI):  # un nouveau pas
			Sfx.play_variant("pas", -22.0 + 3.0 * minf(_bob_amount, 1.5), randf_range(0.9, 1.1))

	var bob := Vector3.ZERO
	var tilt := 0.0
	if Settings.head_bob:
		bob = Vector3(cos(_bob_time) * bob_sway, -absf(sin(_bob_time)) * bob_height, 0.0) * _bob_amount
		tilt = -move.x * deg_to_rad(1.6)
	_land_dip = move_toward(_land_dip, 0.0, delta * 0.6)
	camera.position = bob + Vector3(0.0, -_land_dip, 0.0)
	camera.rotation.z = lerpf(camera.rotation.z, tilt, clampf(delta * 6.0, 0.0, 1.0))
	# L'arme suit le pas avec un léger décalage
	_weapon_bob = Vector3(cos(_bob_time) * 0.006, absf(sin(_bob_time)) * 0.008, 0.0) * _bob_amount


func _look(amount: Vector2) -> void:
	rotate_y(-amount.x)
	head.rotate_x(amount.y if Settings.invert_y else -amount.y)
	var limit := deg_to_rad(max_pitch_degrees)
	head.rotation.x = clampf(head.rotation.x, -limit, limit)


# --- Arme --------------------------------------------------------------------

func is_reloading() -> bool:
	return _reloading


func _update_weapon(delta: float) -> void:
	_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			muzzle_light.visible = false
	# L'arme revient doucement en place après le recul
	weapon_model.position = weapon_model.position.lerp(_weapon_rest + _weapon_bob, clampf(delta * 14.0, 0.0, 1.0))

	if _reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()
		return
	if not _actions_allowed() or not armed:
		return

	if Input.is_action_pressed("fire") and _fire_cooldown <= 0.0:
		if in_mag > 0:
			_shoot()
		elif reserve_ammo > 0:
			start_reload()
		elif Input.is_action_just_pressed("fire"):
			Sfx.play("empty")


func _shoot() -> void:
	in_mag -= 1
	_fire_cooldown = fire_interval
	ammo_changed.emit(in_mag, reserve_ammo)
	Sfx.play("shot", -4.0, randf_range(0.95, 1.05))
	muzzle_light.visible = true
	_flash_timer = 0.05
	weapon_model.position = _weapon_rest + Vector3(0.0, 0.012, 0.07)  # recul visuel
	head.rotation.x = minf(head.rotation.x + 0.008, deg_to_rad(max_pitch_degrees))  # le canon remonte

	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * weapon_range
	var query := PhysicsRayQueryParameters3D.create(from, to, LAYER_WORLD | LAYER_ENEMIES | LAYER_INTERACT, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit["collider"]
		if collider is Node and (collider as Node).is_in_group("enemies") and collider.has_method("take_damage"):
			collider.call("take_damage", damage)
			hit_confirmed.emit()
		else:
			_spawn_impact(hit["position"], hit["normal"])
	# Le bruit du tir alerte les Revenants proches
	get_tree().call_group("enemies", "on_noise", global_position, noise_radius)


func start_reload() -> void:
	if _reloading or is_dead or in_mag >= magazine_size or reserve_ammo <= 0:
		return
	_reloading = true
	_reload_timer = reload_time
	Sfx.play("reload")
	reload_state_changed.emit(true)
	var tween := create_tween()
	tween.tween_property(weapon_model, "rotation_degrees:x", -35.0, 0.3)
	tween.tween_interval(maxf(reload_time - 0.6, 0.0))
	tween.tween_property(weapon_model, "rotation_degrees:x", 0.0, 0.3)


func _finish_reload() -> void:
	var taken := mini(magazine_size - in_mag, reserve_ammo)
	in_mag += taken
	reserve_ammo -= taken
	_reloading = false
	reload_state_changed.emit(false)
	ammo_changed.emit(in_mag, reserve_ammo)


func _spawn_impact(where: Vector3, normal: Vector3) -> void:
	var puff := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.5, 0.33, 0.22, 0.9)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	puff.mesh = mesh
	get_parent().add_child(puff)
	puff.global_position = where + normal * 0.03
	var tween := puff.create_tween().set_parallel(true)
	tween.tween_property(puff, "scale", Vector3.ONE * 3.0, 0.4)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.4)
	tween.chain().tween_callback(puff.queue_free)


# --- Interaction -------------------------------------------------------------

func _update_interaction() -> void:
	var target := _find_interact_target()
	if target != _interact_target:
		_interact_target = target
		var label := ""
		if target:
			label = target.call("get_interact_label") if target.has_method("get_interact_label") else "Interagir"
		interact_target_changed.emit(label)
	if not _actions_allowed():
		return
	# Sur manette, X sert à la fois à parler et à recharger : parler passe avant.
	if Input.is_action_just_pressed("interact") and _interact_target:
		_interact_target.call("interact", self)
		return
	if Input.is_action_just_pressed("reload") and armed:
		start_reload()


func _find_interact_target() -> Node:
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * interact_distance
	var query := PhysicsRayQueryParameters3D.create(from, to, LAYER_WORLD | LAYER_INTERACT, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var collider: Object = hit["collider"]
	if collider is Node and collider.has_method("interact"):
		return collider as Node
	return null


# --- Santé -------------------------------------------------------------------

func take_damage(amount: int) -> void:
	if is_dead:
		return
	health = maxi(health - amount, 0)
	Sfx.play("hurt")
	damaged.emit(amount)
	health_changed.emit(health, max_health)
	if health == 0:
		_die()


func _die() -> void:
	is_dead = true
	controls_enabled = false
	muzzle_light.visible = false
	var tween := create_tween().set_parallel(true)
	tween.tween_property(head, "position:y", 0.35, 0.8)
	tween.tween_property(head, "rotation:z", 0.6, 0.8)
	died.emit()
