extends SceneTree
## Inspecte les fichiers de personnages (FBX Mixamo) : squelette, taille,
## animations, et déplacement de la racine (animation « In Place » ou non).
## Lancement :
##   tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tools/inspect_models.gd


func _init() -> void:
	_scan("res://assets/personnages")
	quit()


func _scan(folder: String) -> void:
	for sub in DirAccess.get_directories_at(folder):
		_scan(folder.path_join(sub))
	for file in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() == "fbx":
			_inspect(folder.path_join(file))


func _inspect(path: String) -> void:
	var packed := load(path) as PackedScene
	if packed == null:
		print("ILLISIBLE  ", path)
		return
	var root := packed.instantiate() as Node3D
	var skeletons := root.find_children("*", "Skeleton3D", true, false)
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	var info := "%s\n   " % path.trim_prefix("res://assets/personnages/")
	if skeletons.is_empty():
		info += "pas de squelette"
	else:
		var skeleton := skeletons[0] as Skeleton3D
		info += "squelette %s : %d os (ex. %s) | chemin %s" % [skeleton.name, skeleton.get_bone_count(),
			skeleton.get_bone_name(0), root.get_path_to(skeleton)]
	if not meshes.is_empty():
		var height := 0.0
		for node in meshes:
			var mesh := node as MeshInstance3D
			height = maxf(height, mesh.get_aabb().size.y)
		info += "\n   %d maillage(s), hauteur brute %.2f" % [meshes.size(), height]
	var player := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player:
		for anim_name in player.get_animation_list():
			var animation := player.get_animation(anim_name)
			info += "\n   animation « %s » : %.2f s, %d pistes%s" % [anim_name, animation.length,
				animation.get_track_count(), _root_motion(animation)]
	print(info)
	root.free()


## Déplacement horizontal de la hanche entre le début et la fin de l'animation.
func _root_motion(animation: Animation) -> String:
	for track in animation.get_track_count():
		var path := String(animation.track_get_path(track))
		if animation.track_get_type(track) == Animation.TYPE_POSITION_3D and path.ends_with("Hips"):
			var keys := animation.track_get_key_count(track)
			if keys < 2:
				return ""
			var first: Vector3 = animation.track_get_key_value(track, 0)
			var last: Vector3 = animation.track_get_key_value(track, keys - 1)
			var moved := Vector2(last.x - first.x, last.z - first.z).length()
			return ", hanche déplacée de %.1f (%s)" % [moved, path.get_slice(":", 0)]
	return ""
