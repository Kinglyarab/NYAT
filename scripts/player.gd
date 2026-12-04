extends Node2D
# The avatar on the isometric grid. Position lives in grid space (gpos); the node's
# screen position is derived from it. Four diagonal facings: two drawn views
# ("front" = facing down-right, "back" = facing up-right), mirrored for the others.

const WorldBase := preload("res://scripts/world_base.gd")

const SPEED := 100.0       # screen px/s
const SPEED_X := SPEED     # (kept for the walk-cycle timing)
const ACCEL := 30.0       # reach full speed in ~0.1s
const DECEL := 45.0       # stop almost instantly when the stick/key is released

# facing name -> grid direction
const DIRS := {"SE": Vector2(1, 0), "SW": Vector2(0, 1), "NE": Vector2(0, -1), "NW": Vector2(-1, 0)}

var world: Node2D
var gpos := Vector2.ZERO
var facing := "SE"
var frozen := false
var sitting := false
var seat_kind := ""        # "furniture" or "flex"
var seat_raise := 5.0
signal stood_up
var _vel := Vector2.ZERO    # screen-space velocity
var _anim_t := 0.0
var _frame := 0
var sprite: Sprite2D

func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.centered = false
	add_child(sprite)
	_update_sprite()

func _draw() -> void:
	draw_set_transform(Vector2(0, -1), 0, Vector2(1, 0.5))
	draw_circle(Vector2.ZERO, 10, Color(0, 0, 0, 0.3))

func place(g: Vector2) -> void:
	gpos = g
	position = WorldBase.g2s(gpos)

func facing_vec() -> Vector2:
	return DIRS[facing]

func screen_facing() -> Vector2:
	return WorldBase.g2s(facing_vec()).normalized()

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO if frozen else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if sitting:
		if input.length() > 0.3:
			stand_up()
		else:
			return
	# Diagonal input follows the floor grid: up+right walks straight along a grid
	# axis (the way piers, walls and rugs run) instead of a 45-degree screen line.
	var target := Vector2.ZERO
	if input != Vector2.ZERO:
		target = Vector2(input.x, input.y * 0.5).normalized() * SPEED * minf(input.length(), 1.0)
	var rate := ACCEL if input != Vector2.ZERO else DECEL
	_vel = _vel.lerp(target, 1.0 - exp(-rate * delta))
	if _vel.length() < 8.0 and input == Vector2.ZERO:
		_vel = Vector2.ZERO
	if _vel != Vector2.ZERO:
		var dg := WorldBase.s2g(_vel * delta)
		var moved := false
		if world.walkable(gpos + dg):
			gpos += dg
			moved = true
		else:
			# slide along grid axes
			if world.walkable(gpos + Vector2(dg.x, 0)):
				gpos.x += dg.x
				moved = true
			if world.walkable(gpos + Vector2(0, dg.y)):
				gpos.y += dg.y
				moved = true
		if not moved:
			_vel *= 0.5
		position = WorldBase.g2s(gpos)
	if input.length() > 0.2:
		_set_facing_from(input)
	if _vel.length() > 12.0:
		_anim_t += delta * (_vel.length() / SPEED_X) * 8.0
		_frame = [1, 0, 2, 0][int(_anim_t) % 4]
	else:
		_anim_t = 0.0
		_frame = 0
	_update_sprite()

func _set_facing_from(s: Vector2) -> void:
	var right := facing in ["SE", "NE"]
	if absf(s.x) > 0.25 * s.length():
		right = s.x > 0
	var down := facing in ["SE", "SW"]
	if absf(s.y) > 0.25 * s.length():
		down = s.y > 0
	if down:
		facing = "SE" if right else "SW"
	else:
		facing = "NE" if right else "NW"

func _update_sprite() -> void:
	if sprite == null:
		return
	var view := "front" if facing in ["SE", "SW"] else "back"
	var f := 3 if sitting else _frame
	sprite.texture = Art.tex("avatar_%s_%d" % [view, f])
	sprite.flip_h = facing in ["SW", "NW"]
	var a := Art.anchor("avatar_front_0")
	sprite.offset = -a
	if sprite.flip_h:
		sprite.offset.x = -(sprite.texture.get_width() - a.x)
	if sitting:
		sprite.offset.y -= seat_raise

func face(dir: String) -> void:
	facing = dir
	_update_sprite()

func sit_on(g: Vector2, dir := "SE", raise := 5.0, kind := "furniture") -> void:
	sitting = true
	seat_kind = kind
	seat_raise = raise
	_vel = Vector2.ZERO
	place(g)
	facing = dir
	queue_redraw()
	_update_sprite()

func stand_up() -> void:
	sitting = false
	sprite.position = Vector2.ZERO
	var kind := seat_kind
	seat_kind = ""
	if kind == "flex":
		_update_sprite()
		stood_up.emit()
		return
	# step off the seat toward where the seat faces
	var step := gpos + facing_vec() * 0.6
	if world.walkable(step):
		place(step)
	else:
		for d in DIRS.values():
			if world.walkable(gpos + d * 0.6):
				place(gpos + d * 0.6)
				break
	_update_sprite()
	stood_up.emit()

# Grid point in front of the avatar, used for interactions and casting.
func front_point(dist: float = 0.7) -> Vector2:
	return gpos + facing_vec() * dist
