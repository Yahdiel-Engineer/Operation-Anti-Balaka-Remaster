class_name Level
extends Node3D
## Construit une zone en 3D à partir d'une carte en texte (data/levels/*.txt),
## avec la lumière, le ciel, et la grille de déplacement des ennemis (A*).

const TILE := 2.0  ## taille d'une case en mètres
const REVENANT_SCENE := preload("res://scenes/revenant.tscn")
const ALLY_SCENE := preload("res://scenes/ally.tscn")

## Caractères infranchissables (pour la recherche de chemin)
const SOLID := "#HBTc"

@export_file("*.txt") var layout_path := "res://data/levels/village.txt"

var grid: Array[String] = []
var width := 0
var height := 0
var astar := AStarGrid2D.new()
var player_spawn := Vector3.ZERO
## Repères posés sur la carte (P, M, R… : toute lettre qui n'est ni un décor ni
## du sol) -> liste des positions où ils apparaissent.
var markers := {}
var revenants: Array[Revenant] = []
var solid_count := 0

var _body: StaticBody3D
var _embers: Array[OmniLight3D] = []
## Crépitement du feu, un par case brûlée : plus fort quand on s'approche
var fire_sounds: Array[AudioStreamPlayer3D] = []
var _time := 0.0
var _materials := {}
var _meshes := {}


func build() -> void:
	_load_layout()
	_make_materials()
	_build_environment()
	_build_ground()
	_build_cells()
	_build_astar()


# --- Conversions grille <-> monde --------------------------------------------

func cell_to_world(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + 0.5) * TILE, 0.0, (cell.y + 0.5) * TILE)


func world_to_cell(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / TILE), floori(pos.z / TILE))


func is_walkable(cell: Vector2i) -> bool:
	return astar.is_in_boundsv(cell) and not astar.is_point_solid(cell)


## Chemin (liste de points du monde) pour aller de `from` à `to` en contournant les obstacles.
func find_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var start := world_to_cell(from)
	var goal := world_to_cell(to)
	if not is_walkable(start) or not is_walkable(goal):
		return points
	var cells := astar.get_id_path(start, goal)
	for i in range(1, cells.size()):
		points.append(cell_to_world(cells[i]))
	if not points.is_empty():
		points[-1] = Vector3(to.x, 0.0, to.z)
	return points


func random_free_position_near(pos: Vector3, radius: int) -> Vector3:
	var center := world_to_cell(pos)
	for attempt in 12:
		var cell := center + Vector2i(randi_range(-radius, radius), randi_range(-radius, radius))
		if is_walkable(cell):
			return cell_to_world(cell)
	return pos


# --- Personnages -------------------------------------------------------------

func marker_positions(marker: String) -> Array:
	return markers.get(marker, [])


## Place un personnage (défini dans la mission) sur son repère, tourné vers Stanley.
func spawn_character(marker: String, definition: Dictionary) -> Ally:
	var spots := marker_positions(marker)
	if spots.is_empty():
		push_warning("Repère « %s » absent de la carte %s" % [marker, layout_path])
		return null
	var character: Ally = ALLY_SCENE.instantiate()
	character.display_name = definition.get("name", "?")
	character.rank = definition.get("rank", "")
	character.dialogue_rules = definition.get("dialogues", [])
	add_child(character)
	character.global_position = spots[0]
	var to_player: Vector3 = player_spawn - spots[0]
	character.rotation.y = atan2(-to_player.x, -to_player.z)
	return character


## Fait apparaître un Revenant sur chaque repère `marker` de la carte.
func spawn_enemies(marker: String, player: Player) -> Array[Revenant]:
	var spawned: Array[Revenant] = []
	for where: Vector3 in marker_positions(marker):
		spawned.append(spawn_revenant(where, player))
	return spawned


func spawn_revenant(where: Vector3, player: Player) -> Revenant:
	var revenant: Revenant = REVENANT_SCENE.instantiate()
	add_child(revenant)
	revenant.global_position = where
	revenant.setup(self, player)
	revenants.append(revenant)
	return revenant


func _process(delta: float) -> void:
	# Les braises des cases brûlées vacillent
	_time += delta
	for i in _embers.size():
		_embers[i].light_energy = 1.4 + 0.35 * sin(_time * 11.0 + i * 1.7) + 0.25 * sin(_time * 23.0 + i)


# --- Construction ------------------------------------------------------------

func _load_layout() -> void:
	grid.clear()
	var text := FileAccess.get_file_as_string(layout_path)
	if text.is_empty():
		push_error("Carte introuvable ou vide : %s" % layout_path)
		return
	for raw in text.split("\n"):
		var line := raw.strip_edges(false, true)
		if line.is_empty() or line.begins_with(";"):
			continue
		grid.append(line)
		width = maxi(width, line.length())
	height = grid.size()


func _cell_char(x: int, y: int) -> String:
	var row := grid[y]
	return row[x] if x < row.length() else "."


func _make_materials() -> void:
	_materials["ground"] = _material(Color(0.52, 0.25, 0.14), true, 0.08)   # latérite rouge
	_materials["wall"] = _material(Color(0.6, 0.4, 0.25), true, 0.35)
	_materials["hut"] = _material(Color(0.72, 0.52, 0.34), true, 0.35)
	_materials["roof"] = _material(Color(0.7, 0.58, 0.3), true, 0.5)        # paille
	_materials["burnt"] = _material(Color(0.13, 0.1, 0.09), true, 0.5)
	_materials["trunk"] = _material(Color(0.3, 0.2, 0.12), false, 1.0)
	_materials["leaves"] = _material(Color(0.12, 0.28, 0.11), false, 1.0)
	_materials["crate"] = _material(Color(0.46, 0.33, 0.2), false, 1.0)

	_meshes["wall"] = _box_mesh(Vector3(TILE, 2.6, TILE), "wall")
	_meshes["hut"] = _box_mesh(Vector3(TILE, 2.8, TILE), "hut")
	_meshes["roof"] = _box_mesh(Vector3(TILE + 0.35, 0.25, TILE + 0.35), "roof")
	_meshes["burnt"] = _box_mesh(Vector3(TILE, 1.5, TILE), "burnt")
	_meshes["crate"] = _box_mesh(Vector3(1.1, 1.1, 1.1), "crate")
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.2
	trunk.bottom_radius = 0.3
	trunk.height = 3.2
	trunk.material = _materials["trunk"]
	_meshes["trunk"] = trunk
	var leaves := SphereMesh.new()
	leaves.radius = 1.7
	leaves.height = 2.6
	leaves.material = _materials["leaves"]
	_meshes["leaves"] = leaves


func _material(color: Color, noisy: bool, noise_scale: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	if noisy:
		# Texture de bruit pour casser l'aspect « plastique » des couleurs unies
		var noise := FastNoiseLite.new()
		noise.frequency = 0.08
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.72, 0.72, 0.72))
		ramp.set_color(1, Color(1.0, 1.0, 1.0))
		var texture := NoiseTexture2D.new()
		texture.noise = noise
		texture.seamless = true
		texture.color_ramp = ramp
		material.albedo_texture = texture
		material.uv1_triplanar = true
		material.uv1_scale = Vector3.ONE * noise_scale
	return material


func _box_mesh(size: Vector3, material_name: String) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _materials[material_name]
	return mesh


func _build_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.13, 0.14, 0.28)
	sky_material.sky_horizon_color = Color(0.86, 0.46, 0.24)
	sky_material.ground_horizon_color = Color(0.45, 0.25, 0.15)
	sky_material.ground_bottom_color = Color(0.08, 0.06, 0.05)
	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.5, 0.32, 0.22)
	env.fog_density = 0.012
	env.fog_sky_affect = 0.35  # garde le dégradé du ciel visible
	env.glow_enabled = true

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.68, 0.42)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-18.0, -55.0, 0.0)  # soleil bas : crépuscule
	add_child(sun)


func _build_ground() -> void:
	var size := Vector2(width * TILE, height * TILE)
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = _materials["ground"]
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.position = Vector3(size.x / 2.0, 0.0, size.y / 2.0)
	add_child(ground)

	# Brousse autour de la zone, jusqu'à l'horizon (décor seulement, sans collision)
	var outskirts := PlaneMesh.new()
	outskirts.size = Vector2(600.0, 600.0)
	outskirts.material = _materials["ground"]
	var outside := MeshInstance3D.new()
	outside.mesh = outskirts
	outside.position = Vector3(size.x / 2.0, -0.02, size.y / 2.0)
	add_child(outside)

	_body = StaticBody3D.new()
	_body.name = "Collisions"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(size.x, 1.0, size.y)
	_add_shape(floor_shape, Vector3(size.x / 2.0, -0.5, size.y / 2.0))


func _build_cells() -> void:
	markers.clear()
	for y in height:
		for x in width:
			var c := _cell_char(x, y)
			var base := cell_to_world(Vector2i(x, y))
			match c:
				"#":
					_add_block("wall", base, 2.6)
				"H":
					_add_block("hut", base, 2.8)
					_add_mesh(_meshes["roof"], base + Vector3(0.0, 2.9, 0.0))
				"B":
					_add_block("burnt", base, 1.5)
					var ember := OmniLight3D.new()
					ember.light_color = Color(1.0, 0.45, 0.15)
					ember.omni_range = 4.5
					ember.position = base + Vector3(0.0, 1.8, 0.0)
					add_child(ember)
					_embers.append(ember)
					_add_fire_sound(ember.position)
				"T":
					_add_mesh(_meshes["trunk"], base + Vector3(0.0, 1.6, 0.0))
					_add_mesh(_meshes["leaves"], base + Vector3(0.0, 3.7, 0.0))
					var trunk_shape := CylinderShape3D.new()
					trunk_shape.radius = 0.35
					trunk_shape.height = 3.2
					_add_shape(trunk_shape, base + Vector3(0.0, 1.6, 0.0))
				"c":
					_add_mesh(_meshes["crate"], base + Vector3(0.0, 0.55, 0.0))
					var crate_shape := BoxShape3D.new()
					crate_shape.size = Vector3(1.1, 1.1, 1.1)
					_add_shape(crate_shape, base + Vector3(0.0, 0.55, 0.0))
				".", " ":
					pass
				_:
					# Toute autre lettre est un repère (P = départ, M = Moussa, R = Revenant…)
					if not markers.has(c):
						markers[c] = []
					markers[c].append(base)
			if c in SOLID:
				solid_count += 1
	player_spawn = marker_positions("P")[0] if markers.has("P") else cell_to_world(Vector2i(1, 1))


func _add_fire_sound(where: Vector3) -> void:
	var fire := AudioStreamPlayer3D.new()
	fire.stream = Sfx.stream("feu")
	fire.bus = Settings.EFFECTS_BUS
	fire.volume_db = -14.0
	fire.unit_size = 2.5
	fire.max_distance = 16.0
	fire.autoplay = true
	fire.position = where
	add_child(fire)
	fire_sounds.append(fire)


func _add_block(kind: String, base: Vector3, block_height: float) -> void:
	_add_mesh(_meshes[kind], base + Vector3(0.0, block_height / 2.0, 0.0))
	var shape := BoxShape3D.new()
	shape.size = Vector3(TILE, block_height, TILE)
	_add_shape(shape, base + Vector3(0.0, block_height / 2.0, 0.0))


func _add_mesh(mesh: Mesh, where: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = where
	add_child(instance)


func _add_shape(shape: Shape3D, where: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = where
	_body.add_child(collision)


func _build_astar() -> void:
	astar.region = Rect2i(0, 0, width, height)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in height:
		for x in width:
			if _cell_char(x, y) in SOLID:
				astar.set_point_solid(Vector2i(x, y), true)
