extends Node2D
# Little dust puffs kicked up by feet. Lives in world space (on the floor layer)
# so puffs stay where they were made while the avatar walks on.

var _puffs: Array = []   # [{p: Vector2, v: Vector2, t: float, life: float, s: float}]

func _ready() -> void:
	z_index = 1
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m

func puff(at: Vector2, n: int, spread := 5.0) -> void:
	for i in n:
		_puffs.append({
			"p": at + Vector2(randf_range(-spread, spread), randf_range(-1.5, 1.5)),
			"v": Vector2(randf_range(-9, 9), randf_range(-12, -4)),
			"t": 0.0, "life": randf_range(0.28, 0.5), "s": float(randi_range(2, 3)),
		})

func _process(delta: float) -> void:
	if _puffs.is_empty():
		return
	for q in _puffs:
		q["t"] += delta
		q["p"] += q["v"] * delta
		q["v"] *= 1.0 - delta * 4.0
	_puffs = _puffs.filter(func(q): return q["t"] < q["life"])
	queue_redraw()

func _draw() -> void:
	for q in _puffs:
		var k: float = q["t"] / q["life"]
		var s: float = maxf(1.0, roundf(q["s"] * (1.0 - k * 0.6)))
		var pos: Vector2 = (q["p"] as Vector2).round()
		draw_rect(Rect2(pos - Vector2(s, s) / 2.0, Vector2(s, s)), Color(0.93, 0.86, 0.78, 0.5 * (1.0 - k)))
