extends "res://scripts/modal_ui.gd"
# Station panel: collect (automatic when opened), Chill / Overdrive, upgrade.

var station_id := ""
var _collected := 0
var _flash := ""
var _flash_t := 9.0

func open_for(id: String) -> void:
	station_id = id
	_collected = GameState.station_collect(id)
	if _collected > 0:
		Sfx.play("catch", 1.2, -3.0)
		_flash = "+%d Coins collected" % _collected
		_flash_t = 0.0
	open()

func layout() -> void:
	if station_id == "":
		return
	var r := panel_rect(400, 232)
	var st: Dictionary = GameState.stations[station_id]
	var bw := (r.size.x - 36) / 2.0
	var y := r.position.y + 132
	add_button("chill", Rect2(r.position.x + 12, y, bw, 24), "Chill" + ("  (on)" if st["mode"] == "chill" else ""),
		func(): GameState.station_set_mode(station_id, "chill"); Sfx.play("tick", 1.2), true, Color("7fe0c0"))
	add_button("over", Rect2(r.position.x + 24 + bw, y, bw, 24), "Overdrive" + ("  (on)" if st["mode"] == "overdrive" else ""),
		func(): GameState.station_set_mode(station_id, "overdrive"); Sfx.play("tick", 0.8), true, Color("ff9a4a"))
	var cost := GameState.station_upgrade_cost(station_id)
	var label := "Max level" if cost < 0 else "Upgrade to Lv %d  ·  %d Coins" % [int(st["level"]) + 1, cost]
	add_button("upgrade", Rect2(r.position.x + 12, y + 34, r.size.x - 24, 24), label,
		func(): _upgrade(), cost >= 0 and GameState.coins >= cost, Color("f5d77a"))
	add_button("close", Rect2(r.end.x - 34, r.position.y + 6, 26, 22), "X", close)

func _upgrade() -> void:
	if GameState.station_upgrade(station_id):
		Sfx.play("new_entry", 1.2, -4.0)
		_flash = "Upgraded to level %d!" % int(GameState.stations[station_id]["level"])
		_flash_t = 0.0

func _process(delta: float) -> void:
	_flash_t += delta
	super._process(delta)

func draw_panel() -> void:
	var r := panel_rect(400, 232)
	var d := GameState.station_def(station_id)
	var st: Dictionary = GameState.stations[station_id]
	UiDraw.panel(self, r)
	UiDraw.text(self, r.position + Vector2(14, 24), "%s  ·  Lv %d" % [d.get("name", station_id), int(st["level"])], 15, Color("f5d77a"))
	var rate := GameState.station_rate(station_id, true)
	var cap := GameState.station_buffer_cap(station_id)
	var x := r.position.x + 14
	UiDraw.text(self, Vector2(x, r.position.y + 46), "Making %.0f Coins / min" % rate, 11, Color("f2e6c8"))
	UiDraw.text(self, Vector2(x, r.position.y + 64), "Storage", 10, Color(1, 1, 1, 0.7))
	UiDraw.meter(self, Rect2(x + 52, r.position.y + 56, r.size.x - 80, 9), float(st["buffer"]) / maxf(1.0, cap), Color("e8b84a"))
	UiDraw.text(self, Vector2(r.end.x - 14 - 60, r.position.y + 78), "%d / %d" % [int(st["buffer"]), cap], 9, Color(1, 1, 1, 0.6))
	if st["mode"] == "overdrive":
		UiDraw.text(self, Vector2(x, r.position.y + 96), "Chaos", 10, Color("ff9a4a"))
		UiDraw.meter(self, Rect2(x + 52, r.position.y + 88, r.size.x - 80, 9), float(st["chaos"]) / 100.0, Color("ff6a3a"))
		UiDraw.text(self, Vector2(x, r.position.y + 118), "Overdrive: +%d%% Coins, but it jams. Walk up and fix it fast for a bonus." % int(float(d.get("overdrive_bonus", 0.5)) * 100), 9, Color(1, 1, 1, 0.65))
	else:
		UiDraw.text(self, Vector2(x, r.position.y + 100), "Chill: steady Coins, never jams, keeps earning while you're away.", 9, Color(1, 1, 1, 0.65))
	var smooth_left := int(st["smooth_until"]) - GameState.now_unix()
	if smooth_left > 0:
		UiDraw.text(self, Vector2(r.end.x - 14 - 150, r.position.y + 46), "Smooth Sailing %d:%02d" % [smooth_left / 60, smooth_left % 60], 10, Color("7fe0c0"))
	UiDraw.text(self, Vector2(r.get_center().x, r.end.y - 10), "Coins: %d" % GameState.coins, 10, Color("f5d77a"), true)
	if _flash_t < 1.6:
		var a := clampf(1.6 - _flash_t, 0.0, 1.0)
		UiDraw.text(self, Vector2(r.get_center().x, r.end.y + 16), _flash, 13, Color(1, 0.95, 0.7, a), true)
