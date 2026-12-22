extends "res://scripts/world_base.gd"
# The Tycoon Floor: your Chaos Management Agency.
# Stations are placed on the grid (GameState.stations). Clients walk in through the
# door, check in at an Intake Desk, queue at a station that matches their job, get
# served, pay and leave. Jams stall service; waiting too long costs Hype.
# Build mode (build_ui.gd) buys and moves stations through this floor.

const StationScript := preload("res://scripts/station.gd")
const ClientScript := preload("res://scripts/client.gd")

var main: Node
var astar := AStarGrid2D.new()
var station_sprites: Dictionary = {}    # id -> Sprite2D
var station_nodes: Dictionary = {}      # id -> station.gd
var queues: Dictionary = {}             # id -> Array of clients (front first)
var clients: Array = []
var fx_layer: Node2D
var popups: Array = []                  # [{pos, text, col, t}]
var build_overlay: Node2D
var paused_for_build := false
var _spawn_t := 2.0
var helpers: Array = []
# Rush Hour (see GameState.finish_rush): a short burst of fast clients with a combo
var rush_on := false
var rush_t := 0.0
var rush_served := 0
var rush_walkouts := 0
var rush_earned := 0
var combo := 0
var _rank_t := 0.0
const HelperScript := preload("res://scripts/helper.gd")
var _rng := RandomNumberGenerator.new()
var _station_layer_props: Array = []

func build() -> void:
	_rng.randomize()
	Looks.warm_cast()
	bg_name = "bg_space"
	set_room("agency_%d" % int(GameState.tycoon["floor"]), "room_agency_%d" % int(GameState.tycoon["floor"]))
	# portal home
	var pg := GameState.portal_back_corner()
	var frames := []
	for i in 6:
		frames.append(Art.tex("prop_portal_biz_%d" % i))
	var portal := add_prop("prop_portal_biz_0", pg, true, "prop_portal_0")
	animate(portal, frames, 8.0)
	var pfp := Art.footprint("prop_portal_0")
	add_interactable(Rect2(pg + Vector2(0, pfp.y), Vector2(pfp.x, 0.7)), "Back to your Sanctuary",
		func(): main.go_to("sanctuary", "agency"))
	spawns["default"] = pg + Vector2(pfp.x / 2.0, pfp.y + 0.8)
	spawns["portal"] = spawns["default"]
	spawns["build"] = spawns["default"]

	fx_layer = Node2D.new()
	fx_layer.z_index = 40
	fx_layer.draw.connect(_draw_fx)
	add_child(fx_layer)

	set_ambient(Color(0.6, 0.55, 0.74))
	add_room_lights("agency_%d" % int(GameState.tycoon["floor"]))
	light_at(portal, Color(1.0, 0.6, 0.25), 0.8, 0.7)
	var fs := GameState.floor_size()
	# soft overhead fill so the working floor stays readable
	for x in range(3, int(fs.x), 5):
		add_light(g2s(Vector2(x, fs.y * 0.55)), Color(1.0, 0.86, 0.66), 0.4, 1.6, 0.02, 0.0)
	add_motes("dust", 30)
	refresh_stations()

# (Re)creates every station's sprite, visuals, collision and interaction.
func refresh_stations() -> void:
	for spr in station_sprites.values():
		spr.queue_free()
	for n in station_nodes.values():
		n.queue_free()
	station_sprites.clear()
	station_nodes.clear()
	var portal_block: Rect2 = Rect2(GameState.portal_back_corner(), Art.footprint("prop_portal_0"))
	blocks = [portal_block]
	interactables = interactables.filter(func(it): return not it.get("station", false))
	for id in GameState.stations:
		var art: String = GameState.station_def(id).get("art", "station_quantum")
		var spr := add_prop("%s_0" % art, GameState.station_pos(id))
		station_sprites[id] = spr
		var node := StationScript.new()
		add_child(node)
		node.setup(id, spr, self)
		station_nodes[id] = node
		var sid: String = id
		var it := {"rect": GameState.station_rect(id).grow(0.35), "station": true,
			"prompt": func() -> String: return _station_prompt(sid),
			"call": func(): main.use_station(sid)}
		interactables.append(it)
		if not queues.has(id):
			queues[id] = []
	for id in queues.keys():
		if not GameState.stations.has(id):
			queues.erase(id)
	_rebuild_astar()
	# send everyone to re-pick where to stand
	for c in clients:
		c._dest = Vector2.INF

func _station_prompt(id: String) -> String:
	var st: Dictionary = GameState.stations[id]
	var d := GameState.station_def(id)
	if st["jammed"]:
		return "%s! %s" % [d["jam"]["name"], d["jam"]["fix"]]
	var n := int(st["buffer"])
	return d.get("name", id) + ("  ·  collect %d Coins" % n if n > 0 else "")

# ---------------------------------------------------------------- pathfinding

func _rebuild_astar() -> void:
	var fs := GameState.floor_size()
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, int(fs.x * 2), int(fs.y * 2))
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for j in int(fs.y * 2):
		for i in int(fs.x * 2):
			var c := Vector2((i + 0.5) / 2.0, (j + 0.5) / 2.0)
			var solid := c.x < 0.2 or c.y < 0.2 or c.x > fs.x - 0.2 or c.y > fs.y - 0.2
			for b in blocks:
				if (b as Rect2).grow(0.15).has_point(c):
					solid = true
			astar.set_point_solid(Vector2i(i, j), solid)

func _cell(g: Vector2) -> Vector2i:
	var fs := GameState.floor_size()
	return Vector2i(clampi(int(g.x * 2), 0, int(fs.x * 2) - 1), clampi(int(g.y * 2), 0, int(fs.y * 2) - 1))

func _free_cell(g: Vector2) -> Vector2i:
	var c := _cell(g)
	if not astar.is_point_solid(c):
		return c
	for r in range(1, 4):
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				var n := c + Vector2i(di, dj)
				if astar.region.has_point(n) and not astar.is_point_solid(n):
					return n
	return c

func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var cells := astar.get_id_path(_free_cell(from), _free_cell(to))
	var out := PackedVector2Array()
	for k in range(1, cells.size()):
		out.append((Vector2(cells[k]) + Vector2(0.5, 0.5)) / 2.0)
	out.append(to)
	return out

func reachable(to: Vector2) -> bool:
	var path := astar.get_id_path(_free_cell(GameState.door_point()), _free_cell(to))
	return path.size() > 0

# Would a station of `type` at `pos` be a legal placement? Grid rules from GameState,
# plus every client spot (old and new) must stay reachable from the door.
func candidate_ok(type: String, pos: Vector2, ignore_id := "") -> bool:
	if not GameState.can_place(type, pos, ignore_id):
		return false
	var saved := blocks.duplicate()
	var cand := Rect2(pos, GameState.type_footprint(type))
	blocks = [Rect2(GameState.portal_back_corner(), Art.footprint("prop_portal_0")), cand]
	for id in GameState.stations:
		if id != ignore_id:
			blocks.append(GameState.station_rect(id))
	_rebuild_astar()
	var ok := true
	for id in GameState.stations:
		if id == ignore_id or GameState.station_def(id).get("role", "") == "support":
			continue
		if not reachable(service_spot(id, 0)):
			ok = false
	if ok and GameState.type_def(type).get("role", "") != "support":
		ok = reachable(Vector2(cand.position.x + cand.size.x * 0.5, cand.end.y + 0.42))
	blocks = saved
	_rebuild_astar()
	return ok

# Every client spot must stay reachable from the door.
func layout_ok() -> bool:
	for id in GameState.stations:
		if GameState.station_def(id).get("role", "") == "support":
			continue
		if not reachable(service_spot(id, 0)):
			return false
	return true

# ---------------------------------------------------------------- spots & queues

func service_spot(id: String, slot: int) -> Vector2:
	var r := GameState.station_rect(id)
	var cap := GameState.station_capacity(id)
	var fx := 0.5 if cap == 1 else (0.28 if slot == 0 else 0.72)
	return Vector2(r.position.x + r.size.x * fx, r.end.y + 0.42)

func queue_spot(id: String, k: int) -> Vector2:
	var base := service_spot(id, 0)
	var fs := GameState.floor_size()
	for dir in [Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)]:
		var p: Vector2 = base + dir * 0.75 * (k + 1)
		if p.x > 0.3 and p.y > 0.3 and p.x < fs.x - 0.3 and p.y < fs.y - 0.3 and not astar.is_point_solid(_cell(p)):
			return p
	return base + Vector2(0.4 * (k + 1), 0.4 * (k + 1))

func _load(id: String) -> float:
	return float(queues.get(id, []).size()) / float(GameState.station_capacity(id))

func _pick(role: String, job := "") -> String:
	var best := ""
	var best_load := INF
	for id in GameState.stations:
		var d := GameState.station_def(id)
		if d.get("role", "") != role:
			continue
		if job != "" and d.get("job", "") != job:
			continue
		var l := _load(id)
		if l < best_load:
			best_load = l
			best = id
	return best

func _job_types() -> Array:
	var out: Array = []
	for id in GameState.stations:
		var d := GameState.station_def(id)
		if d.get("role", "") == "service" and not (d.get("job", "") in out):
			out.append(d["job"])
	return out

# ---------------------------------------------------------------- clients

func _tcfg() -> Dictionary:
	return GameState.economy.get("tycoon", {})

func max_clients() -> int:
	var arr: Array = _tcfg().get("max_clients", [4])
	return int(arr[clampi(int(GameState.tycoon["floor"]), 0, arr.size() - 1)]) + (int(GameState.rush_cfg().get("extra_clients", 4)) if rush_on else 0)

func arrival_secs() -> float:
	var k := float(GameState.tycoon["hype"]) / 100.0
	var s := lerpf(float(_tcfg().get("arrival_secs_low_hype", 13)), float(_tcfg().get("arrival_secs_high_hype", 4)), k)
	return s * (float(GameState.rush_cfg().get("arrival_mult", 0.3)) if rush_on else 1.0)

func can_rush() -> bool:
	return GameState.unlocked("rush") and not rush_on and GameState.rush_wait() <= 0 and _pick("intake") != "" and not paused_for_build

func start_rush() -> bool:
	if not can_rush():
		return false
	rush_on = true
	rush_t = float(GameState.rush_cfg().get("secs", 60))
	rush_served = 0
	rush_walkouts = 0
	rush_earned = 0
	combo = 0
	_spawn_t = 0.2
	Sfx.play("new_entry", 1.3)
	main.hud.banner("Rush Hour!", "Fees x%.1f  ·  keep the combo going, no walk-outs" % float(GameState.rush_cfg().get("fee_mult", 1.5)))
	return true

func _end_rush() -> void:
	rush_on = false
	var res := GameState.finish_rush(rush_served, rush_walkouts, rush_earned)
	Sfx.play("new_entry" if res["grade"] in ["S", "A"] else "catch")
	main.hud.show_result("Rush Hour: %s" % res["grade"], [
		"Clients served: %d" % rush_served,
		"Walk-outs: %d" % rush_walkouts,
		"Earned: %d Coins" % rush_earned,
		"Grade bonus: +%d Coins" % res["bonus"],
	], res["grade"])

func _sync_helpers() -> void:
	while helpers.size() < int(GameState.tycoon.get("helpers", 0)):
		var h := HelperScript.new()
		h.floor_ = self
		objects.add_child(h)
		h.place(GameState.door_point() + Vector2(0.6, -0.4 * helpers.size()))
		helpers.append(h)

var _cast: Array = []

func spawn_client() -> Node2D:
	var c := ClientScript.new()
	c.floor_ = self
	if _cast.is_empty():                 # deal the cast like cards: no twins in the queue
		_cast = range(Looks.CAST)
		_cast.shuffle()
	c.palette = _cast.pop_back()
	c.patience_max = float(_tcfg().get("patience_secs", 45))
	c.patience = c.patience_max
	objects.add_child(c)
	c.place(GameState.door_point())
	clients.append(c)
	return c

func _process(delta: float) -> void:
	super._process(delta)
	for p in popups:
		p["t"] += delta
	popups = popups.filter(func(p): return p["t"] < 1.2)
	fx_layer.queue_redraw()
	if paused_for_build or (main != null and main.busy):
		return
	_rank_t += delta
	if _rank_t > 0.5:
		_rank_t = 0.0
		GameState.check_rank_up()
		_sync_helpers()
	for h in helpers:
		var others: Array = []
		for o in helpers:
			if o != h and o.task_station != "":
				others.append(o.task_station)
		h.think(delta, others)
	if rush_on:
		rush_t -= delta
		if rush_t <= 0.0:
			_end_rush()
	if _pick("intake") != "":
		_spawn_t -= delta
		if _spawn_t <= 0.0 and clients.size() < max_clients():
			spawn_client()
			_spawn_t = arrival_secs() * _rng.randf_range(0.75, 1.25)
	for c in clients.duplicate():
		_update_client(c, delta)

func _update_client(c, delta: float) -> void:
	match c.state:
		c.S.TO_INTAKE, c.S.INTAKE:
			if c.target_station == "" or not GameState.stations.has(c.target_station):
				c.target_station = _pick("intake")
				if c.target_station == "":
					_leave(c, false)
					return
				queues[c.target_station].append(c)
			_queue_step(c, delta)
		c.S.TO_JOB, c.S.JOB:
			if c.target_station == "" or not GameState.stations.has(c.target_station):
				c.target_station = _pick("service", c.job)
				if c.target_station == "":
					_leave(c, true)
					return
				queues[c.target_station].append(c)
			_queue_step(c, delta)
		c.S.LEAVING:
			c.go(GameState.door_point())
			if c.arrived() or c.gpos.distance_to(GameState.door_point()) < 0.2:
				clients.erase(c)
				c.queue_free()

func _queue_step(c, delta: float) -> void:
	var sid: String = c.target_station
	var q: Array = queues[sid]
	var idx := q.find(c)
	var cap := GameState.station_capacity(sid)
	var st: Dictionary = GameState.stations[sid]
	if idx < cap:
		c.go(service_spot(sid, idx))
	else:
		c.go(queue_spot(sid, idx - cap))
	var at_counter: bool = idx < cap and c.arrived()
	c.serving = at_counter
	if at_counter:
		c.face_station(GameState.station_rect(sid))
		if c.state == c.S.TO_INTAKE:
			c.state = c.S.INTAKE
		elif c.state == c.S.TO_JOB:
			c.state = c.S.JOB
		if not st["jammed"]:
			c.progress += delta / GameState.service_secs(sid)
			if c.progress >= 1.0:
				_complete(c, sid)
				return
	if not at_counter or st["jammed"]:
		c.patience -= delta * (1.5 if st["jammed"] else 1.0)
		if c.patience <= 0.0:
			c.angry = true
			combo = 0
			if rush_on:
				rush_walkouts += 1
			GameState.add_hype(float(_tcfg().get("hype_walkout", -6)))
			popup(c.position + Vector2(0, -98), "Walked out", Color("ff8a8a"))
			_leave(c, false)

func _complete(c, sid: String) -> void:
	queues[sid].erase(c)
	c.serving = false
	c.progress = 0.0
	var fee := GameState.client_fee(sid)
	if c.state == c.S.INTAKE:
		if (GameState.has_milestone(sid, "vip_desk") or GameState.unlocked("vip")) and _rng.randf() < float(_tcfg().get("vip_chance", 0.15)):
			c.vip = true
		GameState.client_paid(sid, fee)
		popup(c.position + Vector2(0, -98), "+%d" % fee, Color("f5d77a"))
		Sfx.play("tick", 1.5, -6.0)
		var jobs := _job_types()
		if jobs.is_empty():
			_leave(c, true)
			return
		c.job = jobs[_rng.randi_range(0, jobs.size() - 1)]
		c.state = c.S.TO_JOB
		c.target_station = ""
		c.patience = c.patience_max
	else:
		if c.vip:
			fee *= int(_tcfg().get("vip_mult", 3))
		combo += 1
		if rush_on:
			var rc := GameState.rush_cfg()
			var cm := 1.0 + float(rc.get("combo_step", 0.05)) * minf(combo - 1, float(rc.get("combo_cap", 10)))
			fee = int(round(fee * float(rc.get("fee_mult", 1.5)) * cm))
			rush_served += 1
			rush_earned += fee
			if combo >= 3:
				popup(c.position + Vector2(0, -114), "Combo x%d" % combo, Color("ffb0e0"))
		GameState.client_paid(sid, fee, true)
		GameState.add_hype(float(_tcfg().get("hype_served", 3)))
		popup(c.position + Vector2(0, -98), ("VIP +%d" if c.vip else "+%d") % fee, Color("ffd84a") if c.vip else Color("f5d77a"))
		Sfx.play("catch", 1.4, -8.0)
		c.happy_t = 1.0
		_leave(c, true)

func _leave(c, _happy: bool) -> void:
	if c.target_station != "" and queues.has(c.target_station):
		queues[c.target_station].erase(c)
	c.target_station = ""
	c.serving = false
	c.state = c.S.LEAVING

func hire_helper() -> void:
	if GameState.hire_helper():
		_sync_helpers()
		Sfx.play("new_entry", 1.1)
		main.hud.toast("An Imp Intern joined the agency: fixes jams and empties full stations")
	else:
		Sfx.play("miss", 0.8)
		main.hud.toast("An Imp Intern costs %d Coins" % GameState.helper_price())

func clear_clients() -> void:
	for c in clients:
		c.queue_free()
	clients.clear()
	for id in queues:
		queues[id] = []

# ---------------------------------------------------------------- fx

func popup(pos: Vector2, text: String, col: Color) -> void:
	popups.append({"pos": pos, "text": text, "col": col, "t": 0.0})

func _draw_fx() -> void:
	var font := preload("res://scripts/ui_draw.gd").font()
	for p in popups:
		var a := clampf(1.2 - p["t"], 0.0, 1.0)
		var pos: Vector2 = p["pos"] + Vector2(0, -p["t"] * 22.0)
		var s: String = p["text"]
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var col: Color = p["col"]
		fx_layer.draw_string(font, pos + Vector2(-w / 2.0 + 1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0, 0, 0, 0.7 * a))
		fx_layer.draw_string(font, pos + Vector2(-w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(col.r, col.g, col.b, a))
