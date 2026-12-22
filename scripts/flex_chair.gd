extends Node2D
# A flex chair placed under the avatar when they press Sit (X). Lives in the room's
# y-sorted layer, 1px "behind" the avatar so the avatar always draws on top.
# kind "static": one sprite. kind "crescent": Crescent Dream Swing with a swaying
# swing, bobbing moon, nebula cloud, sparkles, orbiting stars and shooting stars.

const WorldBase := preload("res://scripts/world_base.gd")

var chair_id := ""
var data: Dictionary = {}
var player: Node2D
var flip := false
var _t := 0.0

# crescent parts
var moon: Sprite2D
var swing: Sprite2D
var cloud: Sprite2D
var sparkles: CPUParticles2D
var glow: PointLight2D
var _shoot_t := 2.0
var _shoot_pos := Vector2.ZERO

const SWING_LEN := 62.0

func setup(id: String, p: Node2D) -> void:
	chair_id = id
	data = GameState.chair(id)
	player = p
	flip = p.facing in ["SW", "NW"]
	position = p.position + Vector2(0, -1)
	if data.get("kind", "static") == "crescent":
		_build_crescent()
	else:
		_build_static(data.get("art", "prop_chair"))

func _build_static(art: String) -> void:
	var s := Sprite2D.new()
	s.texture = Art.tex(art)
	s.centered = false
	var fp := Art.footprint(art)
	var a := Art.anchor(art)
	# footprint centre sits under the avatar; the anchor is the footprint's front corner
	var front := WorldBase.g2s(fp / 2.0) + Vector2(0, 1)
	var k := Art.apply_density(s, art)
	front /= k
	s.offset = -a + front
	if flip:
		s.flip_h = true
		s.offset.x = -(s.texture.get_width() - a.x) - front.x
	add_child(s)

func _build_crescent() -> void:
	var seat_z: float = data.get("seat_raise", 14)
	var pivot := Vector2(0, -(seat_z + SWING_LEN + 2.0))
	cloud = Sprite2D.new()
	cloud.texture = Art.tex("chair_crescent_cloud")
	cloud.centered = false
	cloud.offset = -Art.anchor("chair_crescent_cloud") + Vector2(0, 6)
	add_child(cloud)
	swing = Sprite2D.new()
	swing.texture = Art.tex("chair_crescent_swing")
	swing.centered = false
	swing.offset = -Art.anchor("chair_crescent_swing")
	swing.position = pivot
	add_child(swing)
	moon = Sprite2D.new()
	moon.texture = Art.tex("chair_crescent_moon")
	moon.centered = false
	moon.offset = -Art.anchor("chair_crescent_moon")
	moon.position = pivot
	moon.flip_h = flip
	if flip:
		moon.offset.x = -(moon.texture.get_width() - Art.anchor("chair_crescent_moon").x)
	add_child(moon)
	glow = PointLight2D.new()
	glow.texture = PixelArt.light_tex()
	glow.color = Color(0.75, 0.6, 1.0)
	glow.energy = 0.9
	glow.texture_scale = 0.55
	glow.position = pivot + Vector2(0, -20)
	add_child(glow)
	sparkles = CPUParticles2D.new()
	sparkles.amount = 22
	sparkles.lifetime = 2.2
	sparkles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparkles.emission_rect_extents = Vector2(34, 46)
	sparkles.position = Vector2(0, -60)
	sparkles.direction = Vector2(0, -1)
	sparkles.spread = 25.0
	sparkles.gravity = Vector2.ZERO
	sparkles.initial_velocity_min = 4.0
	sparkles.initial_velocity_max = 12.0
	sparkles.scale_amount_min = 1.0
	sparkles.scale_amount_max = 2.0
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(0.8, 0.7, 1, 0))
	g.add_point(0.25, Color(1, 0.95, 0.8, 1))
	g.add_point(0.6, Color(0.7, 0.9, 1, 0.9))
	sparkles.color_ramp = g
	sparkles.z_index = 1
	add_child(sparkles)

func _process(delta: float) -> void:
	_t += delta
	if moon == null:
		return
	# moon bob + swing sway, and carry the avatar with the seat
	var bob := sin(_t * 1.8) * 1.5
	var ang := sin(_t * 1.6) * 0.11
	var seat_z: float = data.get("seat_raise", 14)
	var pivot := Vector2(0, -(seat_z + SWING_LEN + 2.0) + bob)
	moon.position = pivot
	moon.rotation = ang * 0.25
	swing.position = pivot
	swing.rotation = ang
	glow.position = pivot + Vector2(0, -20)
	glow.energy = 0.85 + sin(_t * 2.3) * 0.12
	cloud.position = Vector2(sin(_t * 0.7) * 2.0, 0)
	if player != null and is_instance_valid(player) and player.sprite != null:
		var seat_off := Vector2(-sin(ang) * SWING_LEN, cos(ang) * SWING_LEN - SWING_LEN)
		player.sprite.position = seat_off + Vector2(0, bob)
	_shoot_t -= delta
	if _shoot_t < -0.5:
		_shoot_t = randf_range(2.5, 5.0)
		_shoot_pos = Vector2(randf_range(-50, 10), randf_range(-150, -120))
	queue_redraw()

func _draw() -> void:
	if moon == null:
		return
	var c := moon.position + Vector2(0, -22)
	# three little stars orbiting the moon
	for i in 3:
		var a := _t * 1.3 + i * TAU / 3.0
		var p := c + Vector2(cos(a) * 38.0, sin(a) * 12.0)
		var tw := 0.6 + 0.4 * sin(_t * 5.0 + i)
		var col: Color = [Color("fff6c8"), Color("9fe8ff"), Color("ffb8f0")][i]
		col.a = tw
		_star(p, 3.0 + tw, col)
	# shooting star
	if _shoot_t < 0.0:
		var k := -_shoot_t / 0.5
		var head := _shoot_pos + Vector2(70, 26) * k
		draw_line(head, head - Vector2(18, 7), Color(1, 1, 1, 0.8 * (1.0 - k)), 1.5)
		draw_circle(head, 1.5, Color(1, 1, 0.9, 1.0 - k))

func _star(p: Vector2, r: float, col: Color) -> void:
	draw_rect(Rect2(p - Vector2(0.5, r), Vector2(1, r * 2)), col)
	draw_rect(Rect2(p - Vector2(r, 0.5), Vector2(r * 2, 1)), col)
	draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 1, col.a))
