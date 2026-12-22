extends Node2D
# Isometric room plumbing shared by the Sanctuary and the Pond.
# Gameplay positions are in GRID space (1 unit = 1 tile). Screen space comes from:
#     screen = ((gx - gy) * 32, (gx + gy) * 16)
# Grid (0,0) is the world node's origin. Collision is grid-based (no physics engine):
# blocked rectangles from furniture footprints plus a per-room walkable() rule.

var size := Vector2(12, 10)
var objects: Node2D        # y-sorted: props + player
var floor_layer: Node2D
var overhead: Node2D       # hanging things drawn above everyone
var blocks: Array = []     # Array of Rect2 in grid space
var interactables: Array = []   # [{rect: Rect2 (grid), prompt: String, call: Callable}]
var spawns: Dictionary = {}     # name -> Vector2 (grid)
var bounds := Rect2()           # screen-space rect of the room art, for the camera
var bg_name := "bg_space"
var _animated: Array = []
var _anim_t := 0.0

const PLAYER_R := 0.2

func _init() -> void:
	floor_layer = Node2D.new()
	add_child(floor_layer)
	objects = Node2D.new()
	objects.y_sort_enabled = true
	add_child(objects)
	overhead = Node2D.new()
	overhead.z_index = 20
	add_child(overhead)

static func g2s(g: Vector2) -> Vector2:
	return Vector2((g.x - g.y) * 32.0, (g.x + g.y) * 16.0)

static func s2g(s: Vector2) -> Vector2:
	return Vector2(s.x / 64.0 + s.y / 32.0, s.y / 32.0 - s.x / 64.0)

func set_room(room_name: String, tex_name: String) -> Sprite2D:
	var r := Art.room(room_name)
	var o: Array = r.get("origin", [0, 0])
	var s := Sprite2D.new()
	s.texture = Art.tex(tex_name)
	s.centered = false
	s.position = -Vector2(o[0], o[1])
	floor_layer.add_child(s)
	bounds = Rect2(s.position, s.texture.get_size())
	var sz: Array = r.get("size", [12, 10])
	size = Vector2(sz[0], sz[1])
	return s

func add_overlay(tex_name: String, room_name: String) -> Sprite2D:
	var o: Array = Art.room(room_name).get("origin", [0, 0])
	var s := Sprite2D.new()
	s.texture = Art.tex(tex_name)
	s.centered = false
	s.position = -Vector2(o[0], o[1])
	floor_layer.add_child(s)
	return s

# Places a baked prop with its footprint's back corner at grid `g`.
# The node sits at the footprint centre (that's what y-sorting compares), and the
# texture is offset so its anchor lands on the footprint's front corner.
func add_prop(tex_name: String, g: Vector2, solid := true, sprite_key := "") -> Sprite2D:
	var key := sprite_key if sprite_key != "" else tex_name
	var fp := Art.footprint(key)
	var s := Sprite2D.new()
	s.texture = Art.tex(tex_name)
	s.centered = false
	var front := g2s(g + fp)
	var centre := g2s(g + fp / 2.0)
	s.position = centre
	var k := Art.apply_density(s, key)
	s.offset = -Art.anchor(key) + (front - centre) / k
	objects.add_child(s)
	if solid and fp != Vector2.ZERO:
		blocks.append(Rect2(g, fp))
	var lo = Art.light_offset(key)
	if lo != null:
		s.set_meta("light_pos", front + lo * k)
	return s

func add_hanging(tex_name: String, g: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.tex(tex_name)
	s.centered = false
	s.position = g2s(g)
	var k := Art.apply_density(s, tex_name)
	s.offset = -Art.anchor(tex_name)
	overhead.add_child(s)
	var lo = Art.light_offset(tex_name)
	if lo != null:
		s.set_meta("light_pos", g2s(g) + lo * k)
	return s

func add_block(r: Rect2) -> void:
	blocks.append(r)

func add_interactable(r: Rect2, prompt: Variant, cb: Callable) -> void:   # prompt: String or Callable -> String
	interactables.append({"rect": r, "prompt": prompt, "call": cb})

# ---- lighting and atmosphere
# The room art is painted "fully lit"; CanvasModulate darkens it to a cool dusk and
# each lamp adds a warm PointLight2D on top (warm light against cool shadow is what
# makes the rooms feel cosy). Every light also gets a soft additive halo, a cheap
# stand-in for bloom, and breathes a little so nothing looks frozen.

const GLOW := {
	"amber": Color(1.0, 0.72, 0.38), "violet": Color(0.66, 0.48, 1.0), "cyan": Color(0.4, 0.86, 1.0),
	"pink": Color(1.0, 0.45, 0.72), "teal": Color(0.32, 0.92, 0.78), "green": Color(0.5, 1.0, 0.45),
	"gold": Color(1.0, 0.86, 0.46), "white": Color(0.9, 0.94, 1.0),
}
var _lights: Array = []    # [{light, halo, energy, phase, flicker}]
var glow_layer: Node2D

func _glow_layer() -> Node2D:
	if glow_layer == null:
		glow_layer = Node2D.new()
		glow_layer.z_index = 25
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		glow_layer.material = m
		add_child(glow_layer)
	return glow_layer

func add_light(pos: Vector2, color: Color, energy: float, scale_: float, flicker := 0.05, halo := 0.2) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = PixelArt.light_tex()
	l.position = pos
	l.color = color
	l.energy = energy
	l.texture_scale = scale_
	add_child(l)
	var h: Sprite2D = null
	if halo > 0.0:
		h = Sprite2D.new()
		h.texture = PixelArt.light_tex()
		h.use_parent_material = true
		h.position = pos
		h.scale = Vector2.ONE * scale_ * 0.5
		h.modulate = Color(color.r, color.g, color.b, halo * minf(energy, 1.2))
		_glow_layer().add_child(h)
	_lights.append({"light": l, "halo": h, "energy": energy, "phase": randf() * TAU, "flicker": flicker,
		"alpha": halo * minf(energy, 1.2)})
	return l

func light_at(s: Sprite2D, color: Color, energy: float, scale_: float) -> void:
	if s.has_meta("light_pos"):
		add_light(s.get_meta("light_pos"), color, energy, scale_)

# Lights baked into the room art (wall lanterns, windows, neon), listed in meta.json.
func add_room_lights(room_name: String, gain := 1.0) -> void:
	for l in Art.room(room_name).get("lights", []):
		var col: Color = GLOW.get(l[2], GLOW["amber"])
		add_light(Vector2(l[0], l[1]), col, float(l[3]) * gain, float(l[4]), 0.07 if l[2] == "amber" else 0.03)

func set_ambient(c: Color) -> void:
	var m := CanvasModulate.new()
	m.color = c
	add_child(m)

# Animated cosmic water over a baked mask (see shaders/water.gdshader).
func add_water(mask_name: String, room_name: String, palette: String, center: Vector2, radii: Vector2) -> Sprite2D:
	var s := add_overlay(mask_name, room_name)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	var o: Array = Art.room(room_name).get("origin", [0, 0])
	mat.set_shader_parameter("origin", Vector2(o[0], o[1]))
	mat.set_shader_parameter("center", center)
	mat.set_shader_parameter("radii", radii)
	var w: Dictionary = Art.meta.get("water", {}).get(palette, {})
	for key in ["pal", "alt"]:
		var arr := PackedVector3Array()
		for hx in w.get(key, []):
			var c := Color(hx)
			arr.append(Vector3(c.r, c.g, c.b))
		mat.set_shader_parameter(key, arr)
	s.material = mat
	return s

# Drifting specks: dust in lamplight, fireflies, cave spores, falling petals.
func add_motes(kind: String, amount := 40) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = bounds.size * 0.46
	p.position = bounds.get_center() + Vector2(0, -20)
	p.direction = Vector2(0.3, -1)
	p.spread = 60.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 7.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var g := Gradient.new()
	var col: Color = {"dust": Color(1.0, 0.86, 0.6), "firefly": Color(0.86, 1.0, 0.5), "spore": Color(0.5, 1.0, 0.92),
		"star": Color(0.86, 0.8, 1.0), "petal": Color(1.0, 0.72, 0.84)}.get(kind, Color.WHITE)
	g.set_color(0, Color(col.r, col.g, col.b, 0.0))
	g.add_point(0.25, Color(col.r, col.g, col.b, 0.75 if kind != "dust" else 0.4))
	g.add_point(0.6, Color(col.r, col.g, col.b, 0.2))
	g.add_point(0.8, Color(col.r, col.g, col.b, 0.7 if kind != "dust" else 0.35))
	g.set_color(g.get_point_count() - 1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = g
	if kind == "petal":
		p.direction = Vector2(-0.6, 1)
		p.initial_velocity_min = 6.0
		p.initial_velocity_max = 12.0
	p.z_index = 26
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	if kind != "petal":
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	add_child(p)
	return p

func animate(sprite: Sprite2D, frames: Array, fps: float) -> void:
	_animated.append({"sprite": sprite, "frames": frames, "fps": fps})

func _process(delta: float) -> void:
	_anim_t += delta
	for e in _lights:
		var k: float = 1.0 + (sin(_anim_t * 2.3 + e["phase"]) * 0.6 + sin(_anim_t * 7.1 + e["phase"] * 3.0) * 0.4) * e["flicker"]
		e["light"].energy = e["energy"] * k
		if e["halo"] != null:
			e["halo"].modulate.a = e["alpha"] * k
	for a in _animated:
		var frames: Array = a["frames"]
		a["sprite"].texture = frames[int(_anim_t * a["fps"]) % frames.size()]

# ---- collision / queries (grid space)

func in_area(g: Vector2) -> bool:
	# rooms: the floor rectangle minus a small margin; the pond overrides this
	return g.x >= PLAYER_R and g.y >= PLAYER_R and g.x <= size.x - PLAYER_R and g.y <= size.y - PLAYER_R

func walkable(g: Vector2) -> bool:
	if not in_area(g):
		return false
	for b in blocks:
		if (b as Rect2).grow(PLAYER_R).has_point(g):
			return false
	return not is_water(g)

func find_interactable(g: Vector2) -> Variant:
	var best = null
	var best_d := INF
	for it in interactables:
		var r: Rect2 = it["rect"]
		if r.grow(0.25).has_point(g):
			var d := r.get_center().distance_to(g)
			if d < best_d:
				best_d = d
				best = it
	return best

func is_water(_g: Vector2) -> bool:
	return false

func pond_id() -> String:
	return ""
