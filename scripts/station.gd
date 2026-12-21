extends Node2D
# A station on the Tycoon Floor (visual side; the numbers live in GameState).
# Shows: animated machine, coins-ready badge, Overdrive glow, Smooth Sailing shimmer,
# and a jam that looks different per station type:
#   phase_desync (Quantum Synthesizer): sparks, smoke, red strobe
#   slime_overflow (Slime Vat): a spreading green puddle with drips
#   paperwork (Intake Desk): forms flying everywhere and a paper pile
# ACTION: fix if jammed, otherwise open the station panel.

var station_id := ""
var sprite: Sprite2D
var frames: Array = []
var light: PointLight2D
var sparks: CPUParticles2D
var smoke: CPUParticles2D
var _t := 0.0
var jam_id := ""
var role := ""
var papers: CPUParticles2D
var _base_color := Color(0.4, 1.0, 0.95)
var top_offset := Vector2(0, -96)   # where the badge floats, relative to the node

func setup(id: String, spr: Sprite2D, w: Node2D) -> void:
	station_id = id
	sprite = spr
	var d: Dictionary = GameState.station_def(id)
	var art: String = d.get("art", "station_quantum")
	jam_id = d.get("jam", {}).get("id", "")
	role = d.get("role", "")
	_base_color = {"slime_vat": Color(0.5, 1.0, 0.4), "containment_pylon": Color(0.7, 0.55, 1.0), "reception_desk": Color(0.5, 0.9, 1.0)}.get(GameState.station_type(id), Color(0.4, 1.0, 0.95))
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
	papers = _particles(Color(0.97, 0.96, 0.92), 16, 1.4, 50.0, Vector2(0, 40))
	papers.position = light.position + Vector2(0, 10)
	papers.scale_amount_min = 2.0
	papers.scale_amount_max = 3.0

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
	sparks.emitting = jammed and jam_id == "phase_desync"
	papers.emitting = jammed and jam_id == "paperwork"
	smoke.emitting = (jammed and jam_id == "phase_desync") or (over and float(st["chaos"]) > 70.0)
	if jammed:
		light.color = Color(1.0, 0.3, 0.25)
		light.energy = 0.6 + 0.5 * absf(sin(_t * 8.0))
	elif over:
		light.color = Color(1.0, 0.6, 0.3)
		light.energy = 1.0 + 0.2 * sin(_t * 6.0)
	else:
		light.color = _base_color
		light.energy = 0.8 + (0.3 * sin(_t * 3.0) if smooth else 0.0)
	queue_redraw()

func _draw() -> void:
	var st: Dictionary = GameState.stations.get(station_id, {})
	if st.is_empty():
		return
	var p := light.position + Vector2(0, -56)
	var bob := sin(_t * 3.0) * 2.0
	if st["jammed"] and jam_id == "slime_overflow":
		_draw_puddle()
	elif st["jammed"] and jam_id == "paperwork":
		_draw_paper_pile()
	if role == "support":
		return
	if st["jammed"]:
		# alarm bubble
		var c := p + Vector2(0, bob)
		draw_circle(c, 11, Color("241528"))
		draw_circle(c, 9, Color("ff5a44") if int(_t * 4) % 2 == 0 else Color("c8382a"))
		draw_rect(Rect2(c + Vector2(-1.5, -6), Vector2(3, 8)), Color.WHITE)
		draw_rect(Rect2(c + Vector2(-1.5, 3), Vector2(3, 3)), Color.WHITE)
		return
	var n := int(st["buffer"])
	if n <= 0:
		return
	var font := preload("res://scripts/ui_draw.gd").font()
	var s := str(n)
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var box := Rect2(p + Vector2(-(w + 22) / 2.0, -9 + bob), Vector2(w + 22, 17))
	draw_rect(box.grow(1), Color("241528"))
	draw_rect(box, Color(0.16, 0.11, 0.21, 0.92))
	var full := n >= GameState.station_buffer_cap(station_id)
	draw_rect(box, Color("f5d77a") if full else Color("a8783a"), false, 1.0)
	var cc := box.position + Vector2(9, 8.5)
	draw_circle(cc, 5, Color("241528"))
	draw_circle(cc, 4, Color("e8b84a"))
	draw_circle(cc, 2, Color("f5d77a"))
	draw_string(font, box.position + Vector2(17, 12.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("f5d77a"))

func _front_point() -> Vector2:
	# screen point just in front of the station's lit (+gy) face, relative to this node
	var r := GameState.station_rect(station_id)
	var g := Vector2(r.get_center().x, r.end.y + 0.15)
	return Vector2((g.x - g.y) * 32.0, (g.x + g.y) * 16.0) - position

func _draw_puddle() -> void:
	var p := _front_point()
	var grow := clampf((GameState.now_unix() - int(GameState.stations[station_id]["jammed_at"])) / 8.0 + 0.4, 0.4, 1.0)
	var rx := 30.0 * grow
	draw_set_transform(p, 0, Vector2(1, 0.5))
	draw_circle(Vector2.ZERO, rx + 2, Color("2a6a2a"))
	draw_circle(Vector2.ZERO, rx, Color("4fc84a"))
	draw_circle(Vector2(-rx * 0.3, -rx * 0.25), rx * 0.35, Color("8fe878"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for i in 3:
		var dy := fmod(_t * 30.0 + i * 13.0, 36.0)
		draw_circle(p + Vector2(-10 + i * 10, -40 + dy), 2, Color("6fe05a"))

func _draw_paper_pile() -> void:
	var p := _front_point()
	for i in 7:
		var o := Vector2((i % 4) * 7 - 10, -(i / 4) * 4 + (i % 2) * 2)
		draw_rect(Rect2(p + o - Vector2(5, 3), Vector2(10, 6)), Color("241528"))
		draw_rect(Rect2(p + o - Vector2(4, 2), Vector2(8, 4)), Color("f2f0ea"))
		draw_rect(Rect2(p + o - Vector2(3, 1), Vector2(5, 1)), Color("8a8478"))
