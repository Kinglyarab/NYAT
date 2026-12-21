extends "res://scripts/client.gd"
# Imp Intern: a hired helper on the Tycoon Floor. Walks to jammed stations and fixes
# them, and empties stations whose coin storage is filling up. Never queues or pays.

var task := ""          # "", "fix", "collect"
var task_station := ""
var _work := 0.0
var _idle := 0.0

func _update_sprite(moving: bool) -> void:
	_anim += get_process_delta_time() * (11.0 if moving else 1.5)
	var pose := ("walk_%d" % (int(_anim) % 6)) if moving else ("idle_%d" % (int(_anim) % 2))
	var view := "front" if _facing in ["SE", "SW"] else "back"
	sprite.texture = Art.tex("helper_%s_%s" % [view, pose])
	sprite.flip_h = _facing in ["SW", "NW"]
	var a := Art.anchor("helper_front_idle_0")
	sprite.offset = -a
	if sprite.flip_h:
		sprite.offset.x = -(sprite.texture.get_width() - a.x)

func _draw() -> void:
	draw_set_transform(Vector2(0, -1), 0, Vector2(1, 0.5))
	draw_circle(Vector2.ZERO, 10, Color(0.08, 0.04, 0.12, 0.32))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if _work > 0.0:
		var UiDraw := preload("res://scripts/ui_draw.gd")
		UiDraw.meter(self, Rect2(-12, -66, 24, 4), _work, Color("6fe0c8"))

# Called by the floor every frame.
func think(delta: float, busy_with: Array) -> void:
	var cfg: Dictionary = GameState.economy.get("tycoon", {}).get("helper", {})
	if task_station != "" and not GameState.stations.has(task_station):
		task = ""
		task_station = ""
	if task == "":
		_work = 0.0
		for id in GameState.stations:
			if id in busy_with:
				continue
			var st: Dictionary = GameState.stations[id]
			if st["jammed"]:
				task = "fix"
				task_station = id
				break
		if task == "":
			for id in GameState.stations:
				if id in busy_with:
					continue
				var cap := float(GameState.station_buffer_cap(id))
				if cap > 0.0 and float(GameState.stations[id]["buffer"]) >= cap * float(cfg.get("collect_at", 0.6)):
					task = "collect"
					task_station = id
					break
		if task == "":
			_idle -= delta
			if _idle <= 0.0:
				_idle = randf_range(3.0, 6.0)
				var fs := GameState.floor_size()
				go(Vector2(randf_range(1.0, fs.x - 1.0), randf_range(fs.y * 0.5, fs.y - 1.0)))
			queue_redraw()
			return
	var r := GameState.station_rect(task_station)
	var spot := Vector2(r.end.x + 0.4, r.get_center().y)
	if spot.x > GameState.floor_size().x - 0.3:
		spot = Vector2(r.position.x - 0.4, r.get_center().y)
	go(spot)
	if arrived():
		face_station(r)
		_work += delta / float(cfg.get("fix_secs", 1.6))
		if _work >= 1.0:
			if task == "fix":
				var b := GameState.station_fix(task_station)
				floor_.popup(position + Vector2(0, -74), "Fixed! +%d" % b, Color("9dffa8"))
				Sfx.play("chime", 1.2, -6.0)
			else:
				var n := GameState.station_collect(task_station)
				if n > 0:
					floor_.popup(position + Vector2(0, -74), "+%d" % n, Color("f5d77a"))
					Sfx.play("tick", 1.5, -6.0)
			task = ""
			task_station = ""
			_work = 0.0
	queue_redraw()
