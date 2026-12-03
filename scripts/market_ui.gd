extends "res://scripts/modal_ui.gd"
# Sell & Salvage stand (Social Nexus).
# Sell: Tackle Bag items -> Coins (non-tradeable, funds your estate).
# Salvage: items -> Crowns (the trade currency). The ONLY Crowns faucet, capped per
# UTC day and paying well below what other players would pay.

var row := 0            # selected item row
var _flash := ""
var _flash_t := 9.0

func open() -> void:
	row = 0
	super.open()

func _flash_msg(s: String) -> void:
	_flash = s
	_flash_t = 0.0

func layout() -> void:
	var r := panel_rect(460, 264)
	var kinds := GameState.bag_kinds()
	row = clampi(row, 0, maxi(0, kinds.size() - 1))
	var list_top := r.position.y + 58
	var rh := 20.0
	var max_rows := int((r.size.y - 58 - 10) / rh)
	var first := clampi(row - max_rows + 1, 0, maxi(0, kinds.size() - max_rows))
	for i in range(first, mini(kinds.size(), first + max_rows)):
		var id: String = kinds[i]
		var rr := Rect2(r.position.x + 12, list_top + (i - first) * rh, r.size.x * 0.52, rh - 3)
		var idx := i
		add_button("row_" + id, rr, "", func(): row = idx; Sfx.play("tick", 1.6), true, GameState.rarity_color(id))
	# actions for the selected item
	var ax := r.position.x + 20 + r.size.x * 0.52
	var aw := r.end.x - 12 - ax
	var by := list_top
	if kinds.size() > 0:
		var id: String = kinds[row]
		var n := GameState.bag_count(id)
		var sv := GameState.sell_value(id)
		var cv := GameState.salvage_value(id)
		var left := GameState.salvage_left()
		var bw := (aw - 6) / 2.0
		add_button("sell1", Rect2(ax, by + 44, bw, 22), "Sell 1  +%d" % sv, func(): _did_sell(GameState.sell(id, 1)), true, Color("f5d77a"))
		add_button("sellall", Rect2(ax + bw + 6, by + 44, bw, 22), "Sell all  +%d" % (sv * n), func(): _did_sell(GameState.sell(id, n)), true, Color("f5d77a"))
		var can_salv := cv > 0 and left >= cv
		add_button("salv1", Rect2(ax, by + 92, bw, 22), ("Salvage 1  +%d" % cv) if cv > 0 else "No Crown value", func(): _did_salvage(GameState.salvage(id, 1)), can_salv, Color("b48cff"))
		var salv_n := mini(n, left / cv) if cv > 0 else 0
		add_button("salvall", Rect2(ax + bw + 6, by + 92, bw, 22), "Salvage %d  +%d" % [salv_n, salv_n * cv] if cv > 0 else "-", func(): _did_salvage(GameState.salvage(id, n)), can_salv, Color("b48cff"))
	var commons := 0
	for id in kinds:
		if GameState.fish(id).get("rarity", "") == "common":
			commons += GameState.bag_count(id)
	add_button("sellcommons", Rect2(ax, r.end.y - 52, aw, 22), "Sell all Commons (%d)" % commons, func(): _did_sell(GameState.sell_all_rarity("common")), commons > 0, Color("f5d77a"))
	add_button("close", Rect2(r.end.x - 34, r.position.y + 6, 26, 22), "X", close)

func _did_sell(n: int) -> void:
	if n > 0:
		Sfx.play("catch", 1.3, -4.0)
		_flash_msg("+%d Coins" % n)

func _did_salvage(n: int) -> void:
	if n > 0:
		Sfx.play("chime")
		_flash_msg("+%d Crowns" % n)
	else:
		_flash_msg("Daily salvage limit reached")

func _process(delta: float) -> void:
	_flash_t += delta
	super._process(delta)
	# keyboard/controller: moving onto a row selects it
	if visible and not InputMgr.is_touch() and sel < buttons.size():
		var key: String = buttons[sel]["key"]
		if key.begins_with("row_"):
			var i := GameState.bag_kinds().find(key.substr(4))
			if i >= 0:
				row = i

func draw_panel() -> void:
	var r := panel_rect(460, 264)
	UiDraw.panel(self, r)
	UiDraw.text(self, r.position + Vector2(14, 24), "Sell & Salvage", 16, Color("f5d77a"))
	UiDraw.text(self, r.position + Vector2(14, 42), "Tackle Bag: %d items" % GameState.bag.size(), 10, Color(1, 1, 1, 0.65))
	var kinds := GameState.bag_kinds()
	if kinds.is_empty():
		UiDraw.text(self, Vector2(r.position.x + 12 + r.size.x * 0.26, r.get_center().y), "Your Tackle Bag is empty.", 11, Color(1, 1, 1, 0.6), true)
		UiDraw.text(self, Vector2(r.position.x + 12 + r.size.x * 0.26, r.get_center().y + 14), "Go catch something!", 10, Color(1, 1, 1, 0.45), true)
	# row contents (buttons draw their frames; we draw icon + text on top later)
	var ax := r.position.x + 20 + r.size.x * 0.52
	if not kinds.is_empty():
		var id: String = kinds[clampi(row, 0, kinds.size() - 1)]
		UiDraw.text(self, Vector2(ax, r.position.y + 70), GameState.fish(id).get("name", "?"), 12, GameState.rarity_color(id))
		UiDraw.text(self, Vector2(ax, r.position.y + 84), "%s  ·  you have %d" % [GameState.rarity_label(id), GameState.bag_count(id)], 9, Color(1, 1, 1, 0.7))
		UiDraw.text(self, Vector2(ax, r.position.y + 98), "Sell for Coins (estate upgrades)", 9, Color("f5d77a"))
		UiDraw.text(self, Vector2(ax, r.position.y + 146), "Salvage for Crowns (trading)", 9, Color("d8c4ff"))
	var left := GameState.salvage_left()
	var hrs := GameState.seconds_to_reset() / 3600
	var mins := (GameState.seconds_to_reset() % 3600) / 60
	UiDraw.text(self, Vector2(ax, r.end.y - 62), "Salvage today: %d / %d Crowns left" % [left, GameState.salvage_cap()], 9, Color("d8c4ff"))
	UiDraw.text(self, Vector2(ax, r.end.y - 18), "Resets in %dh %02dm" % [hrs, mins], 9, Color(1, 1, 1, 0.5))
	if _flash_t < 1.4:
		var a := clampf(1.4 - _flash_t, 0.0, 1.0)
		UiDraw.text(self, Vector2(r.get_center().x, r.end.y + 16), _flash, 13, Color(1, 0.95, 0.7, a), true)

func _draw() -> void:
	super._draw()
	# icons and labels over the row buttons
	var show_sel := not InputMgr.is_touch()
	for b in buttons:
		var key: String = b["key"]
		if not key.begins_with("row_"):
			continue
		var id := key.substr(4)
		var rr: Rect2 = b["rect"]
		var kinds := GameState.bag_kinds()
		if kinds.find(id) == row:
			draw_rect(rr, Color(1, 1, 1, 0.08))
			draw_rect(rr, GameState.rarity_color(id), false, 1.0)
		var icon := PixelArt.fish_icon(id)
		draw_texture(icon, rr.position + Vector2(3, rr.size.y / 2.0 - icon.get_height() / 2.0))
		UiDraw.text(self, rr.position + Vector2(38, 13), GameState.fish(id).get("name", "?"), 10, GameState.rarity_color(id))
		UiDraw.text(self, Vector2(rr.end.x - 22, rr.position.y + 13), "x%d" % GameState.bag_count(id), 10, Color(1, 1, 1, 0.75))
