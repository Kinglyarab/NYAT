extends Node2D
# A client of the agency. Walks in through the door, checks in at an Intake Desk,
# gets a job (a coloured orb over their head), queues at a matching station,
# gets served, pays, and leaves. Runs out of patience if kept waiting.
# The Tycoon Floor (tycoon.gd) owns queues and tells clients where to stand.

const WorldBase := preload("res://scripts/world_base.gd")
const SPEED := 1.7          # tiles / s

enum S { TO_INTAKE, INTAKE, TO_JOB, JOB, LEAVING, GONE }

var floor_: Node            # tycoon.gd
var palette := 0
var gpos := Vector2.ZERO
var state: int = S.TO_INTAKE
var target_station := ""    # station id currently queued at / served by
var job := ""               # job type ("quantum", "slime") after check-in
var vip := false
var patience := 45.0
var patience_max := 45.0
var progress := 0.0         # service progress 0..1
var serving := false
var angry := false
var happy_t := 0.0
var _path: PackedVector2Array = PackedVector2Array()
var _dest := Vector2.INF
var _facing := "SE"
var _anim := 0.0
var sprite: Sprite2D

func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.centered = false
	add_child(sprite)
	_update_sprite(false)

func place(g: Vector2) -> void:
	gpos = g
	position = WorldBase.g2s(g)

# Walk to a grid point (re-paths only when the destination changes).
func go(dest: Vector2) -> void:
	if dest.distance_to(_dest) < 0.05:
		return
	_dest = dest
	_path = floor_.find_path(gpos, dest)

func arrived() -> bool:
	return _dest != Vector2.INF and gpos.distance_to(_dest) < 0.08

func _process(delta: float) -> void:
	happy_t = maxf(0.0, happy_t - delta)
	var moving := false
	if not _path.is_empty():
		var next := _path[0]
		var to := next - gpos
		var step := SPEED * delta
		if to.length() <= step:
			gpos = next
			_path.remove_at(0)
		else:
			gpos += to.normalized() * step
		moving = true
		var sv := WorldBase.g2s(to)
		var right := sv.x >= 0
		var down := sv.y >= 0
		_facing = ("SE" if right else "SW") if down else ("NE" if right else "NW")
		position = WorldBase.g2s(gpos)
	elif _dest != Vector2.INF and gpos.distance_to(_dest) > 0.02 and gpos.distance_to(_dest) < 0.6:
		# final nudge onto the exact spot (path cells are half-tile)
		gpos = gpos.move_toward(_dest, SPEED * delta)
		position = WorldBase.g2s(gpos)
	_update_sprite(moving)
	queue_redraw()

func _update_sprite(moving: bool) -> void:
	_anim += get_process_delta_time() * (11.0 if moving else 1.5)
	var pose := ("walk_%d" % (int(_anim) % 6)) if moving else ("idle_%d" % (int(_anim) % 2))
	var view := "front" if _facing in ["SE", "SW"] else "back"
	sprite.texture = Art.tex("client_%d_%s_%s" % [palette, view, pose])
	sprite.flip_h = _facing in ["SW", "NW"]
	var a := Art.anchor("client_0_front_idle_0")
	sprite.offset = -a
	if sprite.flip_h:
		sprite.offset.x = -(sprite.texture.get_width() - a.x)

func face_station(station_rect: Rect2) -> void:
	var c := station_rect.get_center()
	var sv := WorldBase.g2s(c - gpos)
	_facing = ("SE" if sv.x >= 0 else "SW") if sv.y >= 0 else ("NE" if sv.x >= 0 else "NW")

func _draw() -> void:
	draw_set_transform(Vector2(0, -1), 0, Vector2(1, 0.5))
	draw_circle(Vector2.ZERO, 10, Color(0.08, 0.04, 0.12, 0.32))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var head := Vector2(0, -70)
	if angry:
		_bubble(head, Color("ff5a44"))
		draw_rect(Rect2(head + Vector2(-1, -6), Vector2(2, 7)), Color.WHITE)
		draw_rect(Rect2(head + Vector2(-1, 3), Vector2(2, 2)), Color.WHITE)
		return
	if happy_t > 0.0:
		var hp := head + Vector2(0, -(1.0 - happy_t) * 10.0)
		_heart(hp, Color(1, 0.4, 0.55, clampf(happy_t * 2.0, 0.0, 1.0)))
		return
	if job != "" and state in [S.TO_JOB, S.JOB]:
		var col := Color("4fc3e8") if job == "quantum" else Color("6fe05a")
		var bob := sin(Time.get_ticks_msec() / 250.0) * 1.5
		draw_circle(head + Vector2(0, bob), 6, Color("1e1520"))
		draw_circle(head + Vector2(0, bob), 5, col)
		draw_circle(head + Vector2(-2, bob - 2), 1.5, Color(1, 1, 1, 0.8))
		if vip:
			draw_rect(Rect2(head + Vector2(-5, bob - 10), Vector2(10, 3)), Color("ffd84a"))
	elif state == S.TO_INTAKE or state == S.INTAKE:
		draw_rect(Rect2(head + Vector2(-4, -5), Vector2(8, 10)), Color("1e1520"))
		draw_rect(Rect2(head + Vector2(-3, -4), Vector2(6, 8)), Color("f2f0ea"))
		draw_rect(Rect2(head + Vector2(-2, -2), Vector2(4, 1)), Color("8a8478"))
		draw_rect(Rect2(head + Vector2(-2, 0), Vector2(4, 1)), Color("8a8478"))
	if serving:
		var r := Rect2(head + Vector2(-12, 10), Vector2(24, 3))
		draw_rect(r.grow(1), Color("1e1520"))
		draw_rect(Rect2(r.position, Vector2(r.size.x * progress, r.size.y)), Color("7dff8a"))
	elif patience < patience_max * 0.6 and state != S.LEAVING:
		var r2 := Rect2(head + Vector2(-12, 10), Vector2(24, 3))
		var k := patience / patience_max
		draw_rect(r2.grow(1), Color("1e1520"))
		draw_rect(Rect2(r2.position, Vector2(r2.size.x * k, r2.size.y)), Color(1.0, 0.3 + k, 0.2))

func _bubble(p: Vector2, col: Color) -> void:
	draw_circle(p, 8, Color("1e1520"))
	draw_circle(p, 7, col)

func _heart(p: Vector2, col: Color) -> void:
	draw_circle(p + Vector2(-2.5, -1), 3, col)
	draw_circle(p + Vector2(2.5, -1), 3, col)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-5.5, 0), p + Vector2(5.5, 0), p + Vector2(0, 6)]), col)
