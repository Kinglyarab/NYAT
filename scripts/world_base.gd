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
	s.offset = -Art.anchor(key) + (front - centre)
	objects.add_child(s)
	if solid and fp != Vector2.ZERO:
		blocks.append(Rect2(g, fp))
	var lo = Art.light_offset(key)
	if lo != null:
		s.set_meta("light_pos", front + lo)
	return s

func add_hanging(tex_name: String, g: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.tex(tex_name)
	s.centered = false
	s.position = g2s(g)
	s.offset = -Art.anchor(tex_name)
	overhead.add_child(s)
	var lo = Art.light_offset(tex_name)
	if lo != null:
		s.set_meta("light_pos", g2s(g) + lo)
	return s

func add_block(r: Rect2) -> void:
	blocks.append(r)

func add_interactable(r: Rect2, prompt: Variant, cb: Callable) -> void:   # prompt: String or Callable -> String
	interactables.append({"rect": r, "prompt": prompt, "call": cb})

func add_light(pos: Vector2, color: Color, energy: float, scale_: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = PixelArt.light_tex()
	l.position = pos
	l.color = color
	l.energy = energy
	l.texture_scale = scale_
	add_child(l)
	return l

func light_at(s: Sprite2D, color: Color, energy: float, scale_: float) -> void:
	if s.has_meta("light_pos"):
		add_light(s.get_meta("light_pos"), color, energy, scale_)

func set_ambient(c: Color) -> void:
	var m := CanvasModulate.new()
	m.color = c
	add_child(m)

func animate(sprite: Sprite2D, frames: Array, fps: float) -> void:
	_animated.append({"sprite": sprite, "frames": frames, "fps": fps})

func _process(delta: float) -> void:
	_anim_t += delta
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
