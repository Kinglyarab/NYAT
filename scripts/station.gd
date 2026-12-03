extends Node2D
# A tycoon station placed in the sanctuary (visual side; the numbers live in GameState).
# Shows: animated machine, coins-ready badge, Overdrive glow, jam sparks + smoke,
# Smooth Sailing shimmer. ACTION: fix if jammed, otherwise open the station panel.

var station_id := ""
var sprite: Sprite2D
var frames: Array = []
var light: PointLight2D
var sparks: CPUParticles2D
var smoke: CPUParticles2D
var _t := 0.0
var top_offset := Vector2(0, -96)   # where the badge floats, relative to the node

func setup(id: String, spr: Sprite2D, w: Node2D) -> void:
	station_id = id
	sprite = spr
	var art: String = GameState.station_def(id).get("art", "station_quantum")
	for i in 4:
		frames.append(Art.tex("%s_%d" % [art, i]))
	position = spr.position
	z_index = 5
	light = PointLight2D.new()
	light.texture = PixelArt.light_tex()
	light.texture_scale = 0.55
	light.energy = 0.8
	light.color = Color(0.4, 1.0, 0.95)
	var lp = spr.get_meta("light_pos") if spr.has_meta("light_pos") else spr.position + Vector2(0, -60)
	light.position = lp - position
	add_child(light)
	sparks = _particles(Color(1.0, 0.85, 0.3), 14, 0.5, 60.0, Vector2(0, 120))
	sparks.position = light.position + Vector2(10, 10)
	smoke = _particles(Color(0.35, 0.33, 0.38, 0.8), 10, 1.6, 14.0, Vector2(0, -12))
	smoke.position = light.position + Vector2(0, -20)
	smoke.scale_amount_min = 3.0
	smoke.scale_amount_max = 6.0

func _particles(col: Color, amount: int, life: float, speed: float, grav: Vector2) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = life
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = grav
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var g := Gradient.new()
	g.set_color(0, col)
	g.set_color(1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = g
	p.emitting = false
	add_child(p)
	return p

func _process(delta: float) -> void:
	_t += delta
	var st: Dictionary = GameState.stations.get(station_id, {})
	if st.is_empty():
		return
	var jammed: bool = st["jammed"]
	var over: bool = st["mode"] == "overdrive"
	var smooth: bool = GameState.now_unix() < int(st["smooth_until"])
	var fps := 0.0 if jammed else (10.0 if over else 5.0)
	sprite.texture = frames[int(_t * fps) % frames.size()]
	sprite.modulate = Color(1, 0.75, 0.7) if jammed and int(_t * 4) % 2 == 0 else Color.WHITE
	sparks.emitting = jammed
	smoke.emitting = jammed or (over and float(st["chaos"]) > 70.0)
	if jammed:
		light.color = Color(1.0, 0.3, 0.25)
		light.energy = 0.6 + 0.5 * absf(sin(_t * 8.0))
	elif over:
		light.color = Color(1.0, 0.6, 0.3)
		light.energy = 1.0 + 0.2 * sin(_t * 6.0)
	else:
		light.color = Color(0.4, 1.0, 0.95)
		light.energy = 0.8 + (0.3 * sin(_t * 3.0) if smooth else 0.0)
	queue_redraw()

func _draw() -> void:
	var st: Dictionary = GameState.stations.get(station_id, {})
	if st.is_empty():
		return
	var p := light.position + Vector2(0, -56)
	var bob := sin(_t * 3.0) * 2.0
	if st["jammed"]:
		# alarm bubble
		var c := p + Vector2(0, bob)
		draw_circle(c, 11, Color("1e1520"))
		draw_circle(c, 9, Color("ff5a44") if int(_t * 4) % 2 == 0 else Color("c8382a"))
		draw_rect(Rect2(c + Vector2(-1.5, -6), Vector2(3, 8)), Color.WHITE)
		draw_rect(Rect2(c + Vector2(-1.5, 3), Vector2(3, 3)), Color.WHITE)
		return
	var n := int(st["buffer"])
	if n <= 0:
		return
	var font := ThemeDB.fallback_font
	var s := str(n)
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var box := Rect2(p + Vector2(-(w + 22) / 2.0, -9 + bob), Vector2(w + 22, 17))
	draw_rect(box.grow(1), Color("1e1520"))
	draw_rect(box, Color(0.16, 0.11, 0.21, 0.92))
	var full := n >= GameState.station_buffer_cap(station_id)
	draw_rect(box, Color("f5d77a") if full else Color("a8783a"), false, 1.0)
	var cc := box.position + Vector2(9, 8.5)
	draw_circle(cc, 5, Color("1e1520"))
	draw_circle(cc, 4, Color("e8b84a"))
	draw_circle(cc, 2, Color("f5d77a"))
	draw_string(font, box.position + Vector2(17, 12.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("f5d77a"))
