extends "res://scripts/modal_ui.gd"
# Station panel: collects stored Coins when opened, shows what the station does for
# clients, its synergies and milestone upgrades, and switches Chill / Overdrive.

var station_id := ""
var _collected := 0
var _flash := ""
var _flash_t := 9.0

const W := 430.0
const H := 262.0

func open_for(id: String) -> void:
	station_id = id
	_collected = GameState.station_collect(id)
	if _collected > 0:
		Sfx.play("catch", 1.2, -3.0)
		_flash = "+%d Coins collected" % _collected
		_flash_t = 0.0
	open()

func _support() -> bool:
	return GameState.station_def(station_id).get("role", "") == "support"

func layout() -> void:
	if station_id == "":
		return
	var r := panel_rect(W, H)
	var st: Dictionary = GameState.stations[station_id]
	var y := r.end.y - 62
	var bw := (r.size.x - 36) / 2.0
	if not _support():
		add_button("chill", Rect2(r.position.x + 12, y, bw, 24), "Chill" + ("  (on)" if st["mode"] == "chill" else ""),
			func(): GameState.station_set_mode(station_id, "chill"); Sfx.play("tick", 1.2), true, Color("7fe0c0"))
		add_button("over", Rect2(r.position.x + 24 + bw, y, bw, 24), "Overdrive" + ("  (on)" if st["mode"] == "overdrive" else ""),
			func(): GameState.station_set_mode(station_id, "overdrive"); Sfx.play("tick", 0.8), true, Color("ff9a4a"))
	var cost := GameState.station_upgrade_cost(station_id)
	var label := "Max level" if cost < 0 else "Upgrade to Lv %d  ·  %d Coins" % [int(st["level"]) + 1, cost]
	add_button("upgrade", Rect2(r.position.x + 12, y + 30, r.size.x - 24, 24), label,
		func(): _upgrade(), cost >= 0 and GameState.coins >= cost, Color("f5d77a"))
	add_button("close", Rect2(r.end.x - 34, r.position.y + 6, 26, 22), "X", close)

func _upgrade() -> void:
	var before := _milestone_count()
	if GameState.station_upgrade(station_id):
		Sfx.play("new_entry", 1.2, -4.0)
		_flash = "Upgraded to level %d!" % int(GameState.stations[station_id]["level"])
		if _milestone_count() > before:
			_flash = "Milestone unlocked: %s!" % _last_milestone_name()
		_flash_t = 0.0

func _milestone_count() -> int:
	var n := 0
	var ms: Dictionary = GameState.station_def(station_id).get("milestones", {})
	for lvl in ms:
		if int(GameState.stations[station_id]["level"]) >= int(lvl):
			n += 1
	return n

func _last_milestone_name() -> String:
	var ms: Dictionary = GameState.station_def(station_id).get("milestones", {})
	var best := ""
	var best_l := 0
	for lvl in ms:
		if int(GameState.stations[station_id]["level"]) >= int(lvl) and int(lvl) > best_l:
			best_l = int(lvl)
			best = ms[lvl]["name"]
	return best

func _process(delta: float) -> void:
	_flash_t += delta
	super._process(delta)

func draw_panel() -> void:
	var r := panel_rect(W, H)
	var d := GameState.station_def(station_id)
	var st: Dictionary = GameState.stations[station_id]
	UiDraw.panel(self, r)
	var title := "%s  ·  Lv %d" % [d.get("name", station_id), int(st["level"])]
	if _support():
		title = d.get("name", station_id)
	UiDraw.text(self, r.position + Vector2(14, 24), title, 14, Color("f5d77a"))
	var x := r.position.x + 14
	var y := r.position.y + 44
	match d.get("role", ""):
		"service":
			UiDraw.text(self, Vector2(x, y), "%d Coins per client  ·  %.1fs per job  ·  serves %d at once" % [GameState.client_fee(station_id), GameState.service_secs(station_id), GameState.station_capacity(station_id)], 10, Color("f2e6c8"))
		"intake":
			UiDraw.text(self, Vector2(x, y), "%d Coins per check-in  ·  %.1fs per client" % [GameState.client_fee(station_id), GameState.service_secs(station_id)], 10, Color("f2e6c8"))
		_:
			UiDraw.text(self, Vector2(x, y), d.get("blurb", ""), 10, Color("f2e6c8"))
	y += 16
	if float(d.get("coins_per_min", 0)) > 0:
		var cap := GameState.station_buffer_cap(station_id)
		UiDraw.text(self, Vector2(x, y), "Passive %.0f Coins/min" % GameState.station_rate(station_id, true), 9, Color(1, 1, 1, 0.7))
		UiDraw.meter(self, Rect2(x + 118, y - 8, r.size.x - 200, 8), float(st["buffer"]) / maxf(1.0, cap), Color("e8b84a"))
		UiDraw.text(self, Vector2(r.end.x - 76, y), "%d/%d" % [int(st["buffer"]), cap], 9, Color(1, 1, 1, 0.6))
		y += 16
	if st["mode"] == "overdrive" and not _support():
		UiDraw.text(self, Vector2(x, y), "Chaos", 9, Color("ff9a4a"))
		UiDraw.meter(self, Rect2(x + 118, y - 8, r.size.x - 200, 8), float(st["chaos"]) / 100.0, Color("ff6a3a"))
		y += 14
		UiDraw.text(self, Vector2(x, y), "Overdrive: faster jobs, +%d%% passive, but it jams (%s)." % [int(float(d.get("overdrive_bonus", 0.5)) * 100), d.get("jam", {}).get("name", "")], 9, Color(1, 1, 1, 0.6))
	elif not _support():
		UiDraw.text(self, Vector2(x, y), "Chill: steady, never jams, keeps earning while you're away.", 9, Color(1, 1, 1, 0.6))
	y += 16
	var syns := GameState.synergies(station_id)
	if syns.is_empty():
		UiDraw.text(self, Vector2(x, y), "No synergies. Place it next to a partner station in Build mode.", 9, Color(1, 1, 1, 0.45))
	else:
		var parts: PackedStringArray = []
		for sy in syns:
			parts.append("%s (%s)" % [sy["name"], sy["text"]])
		UiDraw.text(self, Vector2(x, y), "Synergy: " + ", ".join(parts), 9, Color("ffd84a"))
	y += 14
	var ms: Dictionary = d.get("milestones", {})
	var lvls: Array = ms.keys()
	lvls.sort_custom(func(a, b): return int(a) < int(b))
	for lvl in lvls:
		var m: Dictionary = ms[lvl]
		var got := int(st["level"]) >= int(lvl)
		UiDraw.text(self, Vector2(x, y), "%s Lv %s  %s: %s" % ["[x]" if got else "[ ]", lvl, m["name"], m["text"]], 9, Color("7fd36b") if got else Color(1, 1, 1, 0.55))
		y += 12
	var smooth_left := int(st["smooth_until"]) - GameState.now_unix()
	if smooth_left > 0:
		UiDraw.text(self, Vector2(r.end.x - 150, r.position.y + 24), "Smooth Sailing %d:%02d" % [smooth_left / 60, smooth_left % 60], 10, Color("7fe0c0"))
	if _flash_t < 1.8:
		var a := clampf(1.8 - _flash_t, 0.0, 1.0)
		UiDraw.text(self, Vector2(r.get_center().x, r.end.y + 16), _flash, 13, Color(1, 0.95, 0.7, a), true)
