class_name StoryBackground
extends Control
## Fond animé des écrans de texte (narration) : un style par page, tout dessiné
## par le code (ciel en dégradé, silhouettes, braises, poussière, brume…), ou une
## vraie vue 3D du village brûlé. Les styles changent en fondu.
##
## Styles : "savane", "radio", "dispensaire", "attaque", "route", "fuite",
## "village" (3D), "aube". Vide = fond noir.

const STYLES := {
	# ciel (haut, milieu, bas), silhouettes, particules, effets
	"savane": {"sky": ["2a1838", "c2552a", "f0a045"], "ground": "120a08", "hills": true, "trees": true,
			"sun": Color(1.0, 0.75, 0.4), "particles": "dust"},
	"radio": {"sky": ["0d0907", "2a1a10", "120c08"], "ground": "", "flicker": Color(1.0, 0.65, 0.3),
			"glow": Vector2(0.5, 0.84), "particles": "dust"},
	"dispensaire": {"sky": ["04060f", "0c1830", "101a28"], "ground": "05070a", "hills": true, "stars": true,
			"hut": true, "window": Color(1.0, 0.8, 0.45), "particles": "fireflies"},
	"attaque": {"sky": ["0a0303", "4a0f06", "b8320c"], "ground": "0a0404", "hills": true, "trees": true,
			"flashes": true, "fire": Color(1.0, 0.35, 0.08), "particles": "embers"},
	"route": {"sky": ["2c3440", "6b6e70", "8a7a6a"], "ground": "1a1714", "hills": true, "trees": true,
			"mist": true, "eyes": true, "particles": "ash"},
	"fuite": {"sky": ["02030a", "0a1226", "141c2c"], "ground": "040508", "hills": true, "stars": true,
			"moon": true, "grass": true, "particles": "fireflies"},
	"village": {"view3d": true, "particles": "ash"},
	"aube": {"sky": ["3a4a6a", "d08a5a", "f2c27a"], "ground": "1a120c", "hills": true, "trees": true,
			"sun": Color(1.0, 0.85, 0.55), "particles": "dust"},
}
const FADE := 1.2

var style := ""
var _time := 0.0
var _alpha := 1.0
var _rng := RandomNumberGenerator.new()
var _trees: Array = []      ## [x (0..1), taille]
var _stars: Array = []      ## [Vector2 (0..1), éclat]
var _flash := 0.0           ## éclair d'un coup de feu à l'horizon
var _flash_x := 0.5
var _eyes: Array = []       ## [Vector2, vie] paires d'yeux rouges dans la brume
var _particles: CPUParticles2D
var _shade: Control
var _view: SubViewportContainer  ## vue 3D du village
var _camera: Camera3D
var _village_center := Vector3.ZERO
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 7
	for i in 9:
		_trees.append([_rng.randf(), _rng.randf_range(0.7, 1.3)])
	for i in 90:
		_stars.append([Vector2(_rng.randf(), _rng.randf() * 0.55), _rng.randf_range(0.3, 1.0)])
	_particles = CPUParticles2D.new()
	_particles.texture = _soft_dot()
	_particles.emitting = false
	add_child(_particles)
	_shade = Control.new()  # par-dessus tout (même la vue 3D) : garde le texte lisible
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.draw.connect(func() -> void: _draw_shade(_shade, size))
	add_child(_shade)


## Passe au style `name` en fondu ("" = noir).
func show_style(name: String) -> void:
	if name == style:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_alpha, _alpha, 0.0, FADE * 0.5 if not style.is_empty() else 0.01)
	_tween.tween_callback(_apply.bind(name))
	_tween.tween_method(_set_alpha, 0.0, 1.0, FADE)


func _set_alpha(value: float) -> void:
	_alpha = value
	modulate.a = value
	queue_redraw()


func _apply(name: String) -> void:
	style = name
	_eyes.clear()
	_setup_particles(STYLES.get(name, {}).get("particles", ""))
	if name == "village":
		_show_village()
	elif _view:
		_view.visible = false
	queue_redraw()
	_shade.queue_redraw()


func _process(delta: float) -> void:
	if style.is_empty():
		return
	_time += delta
	var spec: Dictionary = STYLES.get(style, {})
	if spec.get("flashes", false):
		_flash = maxf(0.0, _flash - delta * 5.0)
		if _rng.randf() < delta * 0.9:
			_flash = _rng.randf_range(0.5, 1.0)
			_flash_x = _rng.randf()
	if spec.get("eyes", false):
		if _eyes.size() < 3 and _rng.randf() < delta * 0.35:
			_eyes.append([Vector2(_rng.randf_range(0.08, 0.92), _rng.randf_range(0.66, 0.78)), 0.0])
		for eye: Array in _eyes:
			eye[1] += delta
		_eyes = _eyes.filter(func(eye: Array) -> bool: return eye[1] < 4.0)
	if style == "village" and _camera:
		var angle := _time * 0.06 + 0.6
		_camera.position = _village_center + Vector3(cos(angle) * 30.0, 13.0, sin(angle) * 30.0)
		_camera.look_at(_village_center + Vector3(0.0, 1.0, 0.0))
	queue_redraw()
	_shade.queue_redraw()


func _draw() -> void:
	var spec: Dictionary = STYLES.get(style, {})
	var s := size
	if spec.is_empty():
		if style != "village":
			draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.015, 0.01))
		return
	if spec.get("view3d", false):
		return  # la vue 3D (enfant) couvre tout
	var sky: Array = spec["sky"]
	_gradient(self, Rect2(0, 0, s.x, s.y * 0.6), Color.html(sky[0]), Color.html(sky[1]))
	_gradient(self, Rect2(0, s.y * 0.6, s.x, s.y * 0.4), Color.html(sky[1]), Color.html(sky[2]))
	var horizon := s.y * 0.72
	if spec.get("stars", false):
		for star: Array in _stars:
			var twinkle := 0.6 + 0.4 * sin(_time * 2.0 + star[1] * 20.0)
			draw_circle(star[0] * s, 1.2 + star[1], Color(1, 1, 1, 0.5 * star[1] * twinkle))
	if spec.has("sun"):
		var sun: Color = spec["sun"]
		var at := Vector2(s.x * 0.68, horizon - s.y * 0.06 + sin(_time * 0.05) * 4.0)
		for k in 6:
			draw_circle(at, s.y * (0.05 + 0.05 * k), Color(sun, 0.08 / (k + 1)))
		draw_circle(at, s.y * 0.05, Color(sun, 0.9))
	if spec.get("moon", false):
		var at := Vector2(s.x * 0.25, s.y * 0.2)
		draw_circle(at, s.y * 0.09, Color(0.7, 0.8, 1.0, 0.06))
		draw_circle(at, s.y * 0.04, Color(0.85, 0.9, 1.0, 0.85))
	if spec.has("fire"):  # l'incendie rougeoie à l'horizon
		var fire: Color = spec["fire"]
		for k in 5:
			var x := s.x * (0.15 + 0.18 * k)
			var power := 0.7 + 0.3 * sin(_time * (3.0 + k) + k * 2.0)
			draw_circle(Vector2(x, horizon), s.y * 0.2, Color(fire, 0.09 * power))
			draw_circle(Vector2(x, horizon), s.y * 0.08, Color(fire, 0.12 * power))
	if spec.get("flashes", false) and _flash > 0.0:
		var at := Vector2(s.x * _flash_x, horizon)
		draw_circle(at, s.y * 0.18 * _flash, Color(1.0, 0.7, 0.3, 0.18 * _flash))
	if spec.has("glow"):
		var flicker: Color = spec["flicker"]
		var power := 0.75 + 0.15 * sin(_time * 7.0) + 0.1 * sin(_time * 17.0)
		var at: Vector2 = spec["glow"] * s
		for k in 7:
			draw_circle(at, s.y * (0.06 + 0.07 * k), Color(flicker, 0.05 * power / (1 + k * 0.6)))
		_draw_radio(at, s, power)
	var ground_hex: String = spec.get("ground", "")
	var ground := Color.html(ground_hex) if not ground_hex.is_empty() else Color(0, 0, 0, 0)
	if spec.get("hills", false):
		_draw_hills(s, horizon, ground)
	if spec.get("hut", false):
		_draw_hut(s, horizon, ground, spec.get("window", Color.WHITE))
	if spec.get("trees", false):
		for tree: Array in _trees:
			_draw_acacia(Vector2(tree[0] * s.x, horizon + s.y * 0.02), s.y * 0.12 * tree[1], ground)
	if spec.get("grass", false):
		for i in 140:
			var x := float(i) / 140.0 * s.x
			var sway := sin(_time * 1.3 + i * 0.7) * 6.0
			draw_line(Vector2(x, s.y), Vector2(x + sway, s.y - 40.0 - 30.0 * absf(sin(i * 1.7))), ground, 3.0)
	if spec.get("mist", false):  # bancs de brume qui respirent au ras du sol
		for k in 4:
			var y := horizon - s.y * 0.03 + s.y * 0.05 * k
			var mist := Color(0.78, 0.78, 0.75, 0.10 + 0.05 * sin(_time * 0.4 + k * 1.7))
			_gradient(self, Rect2(0, y - 30.0, s.x, 30.0), Color(mist, 0.0), mist)
			_gradient(self, Rect2(0, y, s.x, 30.0), mist, Color(mist, 0.0))
	for eye: Array in _eyes:  # des yeux rouges qui s'allument dans la brume, puis s'éteignent
		var life: float = eye[1]
		var glow := clampf(minf(life, 4.0 - life), 0.0, 1.0)
		var at: Vector2 = eye[0] * s
		for side in [-1, 1]:
			draw_circle(at + Vector2(side * 7.0, 0.0), 6.0, Color(1.0, 0.1, 0.05, 0.25 * glow))
			draw_circle(at + Vector2(side * 7.0, 0.0), 2.2, Color(1.0, 0.25, 0.1, 0.9 * glow))


## Assombrit les bords et le centre (là où le texte s'écrit) pour qu'il reste lisible.
func _draw_shade(canvas: CanvasItem, s: Vector2) -> void:
	if style.is_empty():
		return
	var band := Rect2(0, s.y * 0.28, s.x, s.y * 0.36)
	var dark := Color(0, 0, 0, 0.5)
	_gradient(canvas, Rect2(0, band.position.y - 90, s.x, 90), Color(0, 0, 0, 0), dark)
	canvas.draw_rect(band, dark)
	_gradient(canvas, Rect2(0, band.end.y, s.x, 90), dark, Color(0, 0, 0, 0))
	_gradient(canvas, Rect2(0, s.y - 90, s.x, 90), Color(0, 0, 0, 0), Color(0, 0, 0, 0.6))


func _gradient(canvas: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	var points := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	canvas.draw_polygon(points, PackedColorArray([top, top, bottom, bottom]))


func _draw_hills(s: Vector2, horizon: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 41:
		var x := float(i) / 40.0 * s.x
		points.append(Vector2(x, horizon - 18.0 * sin(i * 0.45) - 10.0 * sin(i * 1.3 + 1.0)))
	points.append(Vector2(s.x, s.y))
	points.append(Vector2(0, s.y))
	draw_colored_polygon(points, color)


## Acacia : tronc fin et couronne plate, la silhouette de la savane.
func _draw_acacia(foot: Vector2, height: float, color: Color) -> void:
	var top := foot - Vector2(0.0, height)
	draw_line(foot, top, color, maxf(2.0, height * 0.06))
	draw_line(top + Vector2(0, height * 0.2), top + Vector2(-height * 0.25, -height * 0.05), color, maxf(1.5, height * 0.03))
	draw_line(top + Vector2(0, height * 0.25), top + Vector2(height * 0.3, -height * 0.02), color, maxf(1.5, height * 0.03))
	var crown := PackedVector2Array()
	for i in 17:
		var a := PI * float(i) / 16.0
		crown.append(top + Vector2(-cos(a) * height * 0.6, -sin(a) * height * 0.16 - height * 0.02))
	draw_colored_polygon(crown, color)


## Le dispensaire : une case au toit de tôle, une fenêtre éclairée qui vacille.
func _draw_hut(s: Vector2, horizon: float, color: Color, window: Color) -> void:
	var base := Vector2(s.x * 0.62, horizon + s.y * 0.1)
	var w := s.y * 0.36
	var h := s.y * 0.15
	draw_rect(Rect2(base.x, base.y - h, w, h), color)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-20, -h), base + Vector2(w + 20, -h), base + Vector2(w * 0.5, -h - s.y * 0.07)]), color)
	var light := 0.75 + 0.2 * sin(_time * 3.0) + 0.05 * sin(_time * 11.0)
	var pane := Rect2(base.x + w * 0.62, base.y - h * 0.7, w * 0.18, h * 0.35)
	for k in 5:
		draw_circle(pane.get_center(), s.y * (0.03 + 0.03 * k), Color(window, 0.05 * light / (1 + k)))
	draw_rect(pane, Color(window, 0.85 * light))


## Le poste de radio, posé dans la pénombre, son cadran qui luit.
func _draw_radio(at: Vector2, s: Vector2, power: float) -> void:
	var body := Rect2(at.x - s.y * 0.17, at.y - s.y * 0.07, s.y * 0.34, s.y * 0.15)
	draw_rect(body, Color(0.07, 0.045, 0.03))
	var dial := Rect2(body.position + Vector2(body.size.x * 0.08, body.size.y * 0.18), Vector2(body.size.x * 0.5, body.size.y * 0.28))
	draw_rect(dial, Color(1.0, 0.7, 0.35, 0.55 * power))
	var needle := dial.position.x + dial.size.x * (0.5 + 0.3 * sin(_time * 0.3))
	draw_line(Vector2(needle, dial.position.y), Vector2(needle, dial.end.y), Color(0.2, 0.05, 0.0), 2.0)
	for k in 5:
		draw_circle(Vector2(body.end.x - body.size.x * 0.2, body.position.y + body.size.y * (0.25 + 0.13 * k)), 2.0, Color(0, 0, 0, 0.6))


## Particules du style : poussière dans la lumière, lucioles, braises, cendre.
func _setup_particles(kind: String) -> void:
	var p := _particles
	p.emitting = false
	if kind.is_empty():
		return
	var s := get_viewport_rect().size
	p.position = Vector2(s.x / 2.0, s.y / 2.0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = s / 2.0
	p.gravity = Vector2.ZERO
	p.direction = Vector2(1, 0)
	p.spread = 180.0
	match kind:
		"dust":
			p.amount = 70
			p.lifetime = 9.0
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 14.0
			p.scale_amount_min = 0.08
			p.scale_amount_max = 0.2
			p.color = Color(1.0, 0.85, 0.6, 0.35)
		"fireflies":
			p.amount = 28
			p.lifetime = 6.0
			p.initial_velocity_min = 6.0
			p.initial_velocity_max = 18.0
			p.scale_amount_min = 0.12
			p.scale_amount_max = 0.25
			p.color = Color(0.85, 1.0, 0.45, 0.8)
		"embers":
			p.amount = 120
			p.lifetime = 4.0
			p.emission_rect_extents = Vector2(s.x / 2.0, 10.0)
			p.position = Vector2(s.x / 2.0, s.y + 10.0)
			p.direction = Vector2(0, -1)
			p.spread = 25.0
			p.initial_velocity_min = 90.0
			p.initial_velocity_max = 220.0
			p.scale_amount_min = 0.08
			p.scale_amount_max = 0.22
			p.color = Color(1.0, 0.55, 0.15, 0.9)
		"ash":
			p.amount = 60
			p.lifetime = 10.0
			p.gravity = Vector2(6.0, 12.0)
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 10.0
			p.scale_amount_min = 0.06
			p.scale_amount_max = 0.14
			p.color = Color(0.8, 0.8, 0.8, 0.4)
	p.color_ramp = _fade_ramp()
	p.preprocess = p.lifetime  # déjà en mouvement dès l'apparition
	p.restart()
	p.emitting = true


## Vue 3D : le village brûlé (la vraie carte du jeu), survolé lentement.
func _show_village() -> void:
	if _view == null:
		_view = SubViewportContainer.new()
		_view.stretch = true
		_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var viewport := SubViewport.new()
		viewport.own_world_3d = true
		viewport.audio_listener_enable_3d = false  # l'ambiance sonore vient déjà de la musique
		_view.add_child(viewport)
		var level := Level.new()
		viewport.add_child(level)
		level.build()
		_village_center = Vector3(level.width * Level.TILE / 2.0, 0.0, level.height * Level.TILE / 2.0)
		_camera = Camera3D.new()
		_camera.fov = 55.0
		viewport.add_child(_camera)
		_camera.current = true
		add_child(_view)
		move_child(_view, 0)
	_view.visible = true


func _fade_ramp() -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.2, Color(1, 1, 1, 1))
	ramp.add_point(0.8, Color(1, 1, 1, 1))
	return ramp


## Petit point lumineux aux bords doux (texture des particules).
static func _soft_dot() -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	return texture
