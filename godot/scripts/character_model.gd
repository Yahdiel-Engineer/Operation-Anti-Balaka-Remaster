class_name CharacterModel
extends Node3D
## Personnage animé chargé depuis un dossier de fichiers Mixamo (.fbx) :
## le modèle (téléchargé « With Skin ») et ses animations, réunies dans un
## seul AnimationPlayer sous des noms simples (idle, marche, attaque…).
##
## Chaque entrée de `animations` peut être :
##   "fichier.fbx"                         une animation
##   ["a.fbx", "b.fbx"]                    des variantes, tirées au hasard
##   {"file": "a.fbx", "reverse": true,    jouée à l'envers (ex. se relever
##    "speed": 1.3}                         à l'envers = s'effondrer), vitesse
##
## Les animations qui font avancer le personnage (« In Place » non coché) sont
## remises sur place : c'est le jeu qui déplace les personnages. Leur vitesse
## naturelle est retenue pour caler la vitesse des pas (natural_speed).
##
## Tant que les fichiers ne sont pas dans le dossier, rien n'est chargé et le
## modèle provisoire (nœud « Placeholder » voisin) reste affiché.

signal animation_finished(anim_name: String)

const LIBRARY := "jeu"

## Bibliothèques d'animations déjà construites, partagées entre les personnages
## identiques (les 3 Revenants ne chargent les fichiers qu'une fois).
static var _cache := {}
## Scènes des modèles déjà chargées (évite de relire un gros fichier à chaque
## apparition ou après une mort)
static var _scenes := {}

## Dossier des fichiers, ex. res://assets/personnages/revenant
@export_dir var folder := ""
## Fichier du personnage (With Skin), relatif au dossier
@export var model_file := ""
## Hauteur voulue en mètres : le modèle est mis à l'échelle automatiquement
@export var target_height := 1.8
## Nom de l'animation dans le jeu -> fichier(s) (voir plus haut)
@export var animations := {}
## Animations jouées en boucle (les autres ne sont jouées qu'une fois)
@export var looping := PackedStringArray(["idle", "marche", "course", "parle"])
## Animation jouée dès le chargement
@export var autoplay := "idle"

var loaded := false
var model: Node3D
var anim_player: AnimationPlayer
var skeleton: Skeleton3D
var _current := ""
var _info := {}  ## données partagées : variantes, vitesses, vitesses naturelles


func _ready() -> void:
	load_model()


## Charge le modèle et ses animations. Renvoie false si les fichiers manquent.
func load_model() -> bool:
	if loaded:
		return true
	var model_path := folder.path_join(model_file)
	if folder.is_empty() or model_file.is_empty() or not ResourceLoader.exists(model_path):
		return false
	if not _scenes.has(model_path):
		_scenes[model_path] = load(model_path)
	var packed := _scenes[model_path] as PackedScene
	if packed == null:
		push_warning("[Personnage] Impossible de lire %s" % model_path)
		return false

	model = packed.instantiate() as Node3D
	add_child(model)
	model.rotation_degrees.y = 180.0  # les modèles Mixamo regardent vers +Z, Godot vers -Z
	_fit_height()

	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	skeleton = skeletons[0] as Skeleton3D if not skeletons.is_empty() else null
	anim_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player == null:
		anim_player = AnimationPlayer.new()
		model.add_child(anim_player)

	var key := "%s|%s|%s" % [model_path, animations, looping]
	if not _cache.has(key):
		_cache[key] = _build_library()
	_info = _cache[key]
	if anim_player.has_animation_library(LIBRARY):
		anim_player.remove_animation_library(LIBRARY)
	anim_player.add_animation_library(LIBRARY, _info["library"])
	anim_player.animation_finished.connect(_on_animation_finished)

	var placeholder := get_node_or_null("../Placeholder") as Node3D
	if placeholder:
		placeholder.visible = false
	loaded = true
	play(autoplay, 0.0)
	return true


## Vrai si l'animation (ou une de ses variantes) existe.
func has_animation(anim_name: String) -> bool:
	return loaded and _info["variants"].has(anim_name)


func current_animation() -> String:
	return _current


## Vitesse de marche naturelle de l'animation (m/s), 0 si elle est sur place.
func natural_speed(anim_name: String) -> float:
	if not loaded:
		return 0.0
	return _info["natural_speed"].get(anim_name, 0.0) * model.scale.x


## Joue une animation (fondu de `blend` secondes). S'il y a des variantes, une
## est tirée au hasard. Ne relance pas celle en cours sauf si `restart`.
func play(anim_name: String, blend := 0.2, speed := 1.0, restart := false) -> void:
	if not has_animation(anim_name):
		return
	var playing: bool = anim_player.is_playing() and String(anim_player.current_animation).trim_prefix(LIBRARY + "/") in _info["variants"][anim_name]
	if playing and not restart:
		anim_player.speed_scale = speed * _info["speed"].get(String(anim_player.current_animation).trim_prefix(LIBRARY + "/"), 1.0)
		return
	var choices: Array = _info["variants"][anim_name]
	var chosen: String = choices[randi() % choices.size()]
	if restart and String(anim_player.current_animation) == LIBRARY + "/" + chosen:
		anim_player.seek(0.0, true)  # même animation : on repart du début, sans à-coup
	else:
		anim_player.play(LIBRARY + "/" + chosen, blend)  # fondu depuis la pose actuelle
	anim_player.speed_scale = speed * _info["speed"].get(chosen, 1.0)
	_current = anim_name


func _on_animation_finished(full_name: StringName) -> void:
	var finished := String(full_name).trim_prefix(LIBRARY + "/")
	for anim_name: String in _info["variants"]:
		if finished in _info["variants"][anim_name]:
			animation_finished.emit(anim_name)
			return


# --- Construction de la bibliothèque (une fois par personnage) -------------------

func _build_library() -> Dictionary:
	var library := AnimationLibrary.new()
	var info := {"library": library, "variants": {}, "speed": {}, "natural_speed": {}}
	for anim_name: String in animations:
		var entries: Array = []
		var spec: Variant = animations[anim_name]
		if spec is Array:
			entries = spec
		else:
			entries = [spec]
		var names: Array[String] = []
		for i in entries.size():
			var entry: Dictionary = entries[i] if entries[i] is Dictionary else {"file": entries[i]}
			var animation := _load_animation(folder.path_join(entry.get("file", "")))
			if animation == null:
				continue
			var variant := anim_name if i == 0 else "%s_%d" % [anim_name, i + 1]
			if entry.get("reverse", false):
				_reverse(animation)
			var travel := _strip_root_motion(animation)
			animation.loop_mode = Animation.LOOP_LINEAR if anim_name in looping else Animation.LOOP_NONE
			library.add_animation(variant, animation)
			names.append(variant)
			info["speed"][variant] = float(entry.get("speed", 1.0))
			if i == 0 and travel > 0.05 and animation.length > 0.0:
				info["natural_speed"][anim_name] = travel / animation.length
		if not names.is_empty():
			info["variants"][anim_name] = names
	print("[Personnage] %s : %d animations" % [model_file, library.get_animation_list().size()])
	return info


func _load_animation(path: String) -> Animation:
	if not ResourceLoader.exists(path):
		push_warning("[Personnage] Animation manquante : %s" % path)
		return null
	var scene := (load(path) as PackedScene).instantiate()
	var source := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var result: Animation = null
	if source:
		# Prend la plus longue des animations du fichier (« mixamo_com »),
		# en ignorant RESET et les poses fixes très courtes.
		for anim_name in source.get_animation_list():
			var candidate := source.get_animation(anim_name)
			if anim_name != "RESET" and anim_name != "Take 001" and (result == null or candidate.length > result.length):
				result = candidate
		if result:
			result = result.duplicate(true)
	scene.free()
	if result and skeleton:
		_retarget(result)
	return result


## Fait pointer les pistes de l'animation vers le squelette du personnage.
## Les noms d'os Mixamo ont parfois un préfixe différent selon le fichier
## (mixamorig_ / mixamorig5_…) : on les fait correspondre par leur nom de base.
func _retarget(animation: Animation) -> void:
	var root := anim_player.get_node(anim_player.root_node)
	var skeleton_path := String(root.get_path_to(skeleton))
	var by_base := {}
	for i in skeleton.get_bone_count():
		by_base[_base_bone_name(skeleton.get_bone_name(i))] = skeleton.get_bone_name(i)
	for track in range(animation.get_track_count() - 1, -1, -1):
		var path := animation.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var bone := path.get_concatenated_subnames()
		if skeleton.find_bone(bone) == -1:
			bone = by_base.get(_base_bone_name(bone), "")
		if bone.is_empty():
			animation.remove_track(track)  # os absent de ce personnage
			continue
		animation.track_set_path(track, NodePath("%s:%s" % [skeleton_path, bone]))


static func _base_bone_name(bone: String) -> String:
	var separator := bone.find("_")
	if bone.begins_with("mixamorig") and separator != -1:
		return bone.substr(separator + 1)
	return bone


## Remet l'animation sur place (la hanche ne se déplace plus à l'horizontale).
## Renvoie la distance qu'elle parcourait.
func _strip_root_motion(animation: Animation) -> float:
	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		if not String(animation.track_get_path(track)).ends_with("Hips"):
			continue
		var count := animation.track_get_key_count(track)
		if count < 2:
			return 0.0
		var start: Vector3 = animation.track_get_key_value(track, 0)
		var finish: Vector3 = animation.track_get_key_value(track, count - 1)
		for key in count:
			var value: Vector3 = animation.track_get_key_value(track, key)
			animation.track_set_key_value(track, key, Vector3(start.x, value.y, start.z))
		return Vector2(finish.x - start.x, finish.z - start.z).length()
	return 0.0


## Inverse le sens de l'animation (la fin devient le début).
func _reverse(animation: Animation) -> void:
	var length := animation.length
	for track in animation.get_track_count():
		var keys: Array = []
		for key in animation.track_get_key_count(track):
			keys.append([animation.track_get_key_time(track, key), animation.track_get_key_value(track, key)])
		for key in range(animation.track_get_key_count(track) - 1, -1, -1):
			animation.track_remove_key(track, key)
		for pair: Array in keys:
			animation.track_insert_key(track, length - pair[0], pair[1])


## Met le personnage à la bonne taille, les pieds au niveau du sol.
func _fit_height() -> void:
	var bounds := AABB()
	var first := true
	var to_model := model.global_transform.affine_inverse()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var box := (to_model * mesh.global_transform) * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	if first or bounds.size.y < 0.01:
		return
	var factor := target_height / bounds.size.y
	model.scale = Vector3.ONE * factor
	model.position.y = -bounds.position.y * factor
