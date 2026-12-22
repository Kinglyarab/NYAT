extends Node2D
# The avatar on the isometric grid. Position lives in grid space (gpos); the node's
# screen position is derived from it. Four diagonal facings: two drawn views
# ("front" = facing down-right, "back" = facing up-right), mirrored for the others.

const WorldBase := preload("res://scripts/world_base.gd")

const SPEED := 104.0       # screen px/s
const ACCEL := 26.0        # reach full speed in ~0.12s: quick, with a hint of weight
const DECEL := 42.0        # stop almost instantly when the stick/key is released
const STRIDE := 6.7        # screen px travelled per walk frame (keeps feet from sliding)

const SIT_DROP := 13.0       # hips, not feet, rest at seat height (world px)

# facing name -> grid direction
const DIRS := {"SE": Vector2(1, 0), "SW": Vector2(0, 1), "NE": Vector2(0, -1), "NW": Vector2(-1, 0)}

var world: Node2D
var gpos := Vector2.ZERO
var facing := "SE"
var frozen := false
var sitting := false
var fishing := false        # holding the rod out
var cheer := 0.0            # seconds left of the happy face after a good catch
var seat_kind := ""        # "furniture" or "flex"
var seat_raise := 5.0
signal stood_up
var _vel := Vector2.ZERO    # screen-space velocity
var _anim_t := 0.0
var _frame := 0
var _pose := "idle_0"
var _idle_t := 0.0
var _was_moving := false
var _hop := 0.0            # little 1-2 px lift when setting off
var _last_dir := Vector2.ZERO
var dust: Node2D           # world-space dust puffs (footsteps, starts, stops, turns)
var sprite: Sprite2D

var _sheet: Dictionary = {}

func wear(look: Dictionary) -> void:
	_sheet = Looks.compose(look)
	_update_sprite()

func _ready() -> void:
	_sheet = Looks.compose(GameState.look)
	sprite = Sprite2D.new()
	sprite.centered = false
	add_child(sprite)
	_update_sprite()

func _draw() -> void:
	draw_set_transform(Vector2(0, -1), 0, Vector2(1, 0.5))
	draw_circle(Vector2.ZERO, 14, Color(0.08, 0.04, 0.12, 0.34))

func _puff(n: int, spread := 5.0) -> void:
	if dust == null and world != null:
		dust = preload("res://scripts/dust.gd").new()
		world.floor_layer.add_child(dust)
	if dust != null:
		dust.puff(position, n, spread)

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
	var speed := _vel.length()
	var moving := speed > 12.0
	if moving:
		var prev := int(_anim_t)
		_anim_t += speed * delta / STRIDE
		_frame = int(_anim_t) % 8
		_pose = "walk_%d" % _frame
		if int(_anim_t) != prev and _frame % 4 == 0:
			_puff(1, 2.0)                      # a foot lands
			Sfx.play("tick", 0.7 + randf() * 0.25, -14.0)
		var dir := _vel.normalized()
		if not _was_moving:
			_hop = 1.0
			_puff(3)
		elif _last_dir != Vector2.ZERO and dir.dot(_last_dir) < 0.2:
			_puff(3)                           # sharp turn
		_last_dir = dir
		_idle_t = 0.0
	else:
		if _was_moving:
			_puff(2)
		_anim_t = 0.0
		_idle_t += delta
		_pose = "idle_%d" % (int(_idle_t * 1.6) % 2)
		if fmod(_idle_t, 3.7) > 3.56:
			_pose = "blink"
		_last_dir = Vector2.ZERO
	_was_moving = moving
	_hop = maxf(0.0, _hop - delta * 9.0)
	cheer = maxf(0.0, cheer - delta)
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
	if sprite == null or _sheet.is_empty():
		return
	var view := "front" if facing in ["SE", "SW"] else "back"
	var pose := "sit" if sitting else _pose
	var up := 0.0
	if sitting:
		up = seat_raise - SIT_DROP
	elif fishing:
		pose = "fish_happy" if cheer > 0.0 else "fish"
	elif _hop > 0.0:
		up = roundf(sin(_hop * PI) * 4.0) / 2.0
	Looks.pose(sprite, _sheet, view, pose, facing in ["SW", "NW"], up)
	# seated: slide forward so the shins hang off the front of the seat
	sprite.position = screen_facing() * 5.0 if sitting else Vector2.ZERO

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
