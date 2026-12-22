extends "res://scripts/modal_ui.gd"
# Character creator / wardrobe. Left: the character, live. Right: tabs, items, colours.
# Opens by itself for a new character, later from the Wardrobe button (V, controller L3).

signal look_changed(look: Dictionary)

var look: Dictionary = {}
var first_time := false
var tab := "body"
var _before: Dictionary = {}
var _sheet: Dictionary = {}
var _last: Dictionary = {}
var _view := 0            # 0 front right, 1 front left, 2 back left, 3 back right
var _walk := false
var _done := false
var _rng := RandomNumberGenerator.new()

func start(current: Dictionary, new_character: bool) -> void:
	look = Looks.clean(current)
	_before = look.duplicate(true)
	first_time = new_character
	tab = "body"
	_view = 0
	_walk = false
	_done = false
	_rng.randomize()
	_sheet = Looks.compose(look)
	open()

func close() -> void:
	if visible and not _done and not first_time and JSON.stringify(look) != JSON.stringify(_before):
		look = _before                      # backing out undoes the changes
		look_changed.emit(look)
	super.close()

func _finish() -> void:
	_done = true
	Sfx.play("chime")
	look_changed.emit(look)
	close()

func _apply() -> void:
	_last = _sheet      # keep the old texture alive until the next redraw, or it flashes white
	_sheet = Looks.compose(look)
	Sfx.play("tick", 1.2, -8.0)

func _tabs() -> Array:
	var t: Array = [["body", "Body"], ["face", "Face"]]
	for s in Looks.slots():
		t.append([s["id"], s["label"]])
	return t

func _slot() -> Dictionary:
	for s in Looks.slots():
		if s["id"] == tab:
			return s
	return {}

func _frame() -> Rect2:
	return panel_rect(624, 344)

func _left() -> Rect2:
	var r := _frame()
	return Rect2(r.position + Vector2(10, 34), Vector2(176, r.size.y - 78))

func _right() -> Rect2:
	var r := _frame()
	return Rect2(r.position + Vector2(196, 34), Vector2(r.size.x - 208, r.size.y - 44))

# Everything the current tab offers: [{key, value, tex, label}]
func _choices() -> Array:
	var out: Array = []
	match tab:
		"body":
			for b in [["m", "Male"], ["f", "Female"]]:
				var l := look.duplicate(true)
				l["items"]["hair"] = str(l["items"]["hair"]).replace("hair_" + l["body"], "hair_" + b[0])
				l["body"] = b[0]
				out.append({"key": "it_" + b[0], "value": b[0], "tex": Looks.thumb(l, "body", ""), "label": b[1]})
		"face":
			for e in Looks.db["expressions"]:
				var l := look.duplicate(true)
				l["expr"] = e[0]
				out.append({"key": "it_" + e[0], "value": e[0], "tex": Looks.thumb(l, "", ""), "label": e[1]})
		_:
			if _slot().get("optional", false):
				out.append({"key": "it_none", "value": "", "tex": null, "label": "None"})
			for id in Looks.items_for(tab, look["body"]):
				out.append({"key": "it_" + id, "value": id, "tex": Looks.thumb(look, tab, id), "label": Looks.item_name(id, look["body"])})
	return out

func _current() -> String:
	if tab == "body":
		return look["body"]
	if tab == "face":
		return look["expr"]
	return look["items"][tab]

func _palette() -> Array:
	if tab == "body":
		return Looks.cfg["skin"]
	if tab == "face":
		return Looks.cfg["eyes"]
	return Looks.cfg[_slot()["colors"]] if _current() != "" else []

func _color() -> String:
	if tab == "body":
		return look["skin"]
	if tab == "face":
		return look["eyes"]
	return look["colors"][tab]

func pick_tab(t: String) -> void:
	tab = t
	if t == "back":
		_view = 3
	elif _view >= 2:
		_view = 0
	Sfx.play("tick", 1.0, -8.0)

func pick(value: String) -> void:
	if tab == "body":
		if look["body"] != value:
			# swap to the matching haircut number so the new body starts with its own style
			look["items"]["hair"] = str(look["items"]["hair"]).replace("hair_" + look["body"], "hair_" + value)
			look["body"] = value
	elif tab == "face":
		look["expr"] = value
	else:
		look["items"][tab] = value
	_apply()

func pick_color(hexc: String) -> void:
	if tab == "body":
		look["skin"] = hexc
	elif tab == "face":
		look["eyes"] = hexc
	else:
		look["colors"][tab] = hexc
	_apply()

func randomise() -> void:
	look = Looks.random_look(_rng, look["body"])
	_apply()

var _grid: Array = []      # laid-out choices, for drawing
var _swatch: Array = []

func layout() -> void:
	var r := _frame()
	var L := _left()
	var R := _right()
	if not first_time:
		add_button("x", Rect2(r.end.x - 34, r.position.y + 7, 26, 22), "x", close)
	# tabs, two rows
	var tabs := _tabs()
	var tw := (R.size.x - 5 * 4.0) / 6.0
	for i in tabs.size():
		var tr := Rect2(R.position.x + (i % 6) * (tw + 4), R.position.y + (i / 6) * 26, tw, 22)
		add_button("tab_" + tabs[i][0], tr, tabs[i][1], pick_tab.bind(tabs[i][0]), true, Color("ff9a4a") if tabs[i][0] == tab else UiDraw.TRIM)
	# choices
	_grid = _choices()
	var top := R.position.y + 60
	var cols := 8 if _grid.size() > 5 else _grid.size()
	var cw := (R.size.x - 7 * 5.0) / 8.0 if _grid.size() > 5 else minf(74.0, (R.size.x - 4 * 5.0) / 5.0)
	var ch := 62.0 if _grid.size() > 5 else 84.0
	for i in _grid.size():
		var c := Rect2(R.position.x + (i % cols) * (cw + 5), top + (i / cols) * (ch + 5), cw, ch)
		_grid[i]["rect"] = c
		add_button(_grid[i]["key"], c, "", pick.bind(_grid[i]["value"]))
	# colours
	_swatch = []
	var pal := _palette()
	var sy := top + 150
	for i in pal.size():
		var s := Rect2(R.position.x + (i % 10) * 30, sy + (i / 10) * 29, 26, 25)
		_swatch.append({"rect": s, "hex": pal[i]})
		add_button("col_" + pal[i], s, "", pick_color.bind(pal[i]))
	# preview controls and the way out
	var by := r.end.y - 36
	add_button("turn_l", Rect2(L.position.x, by, 34, 26), "<", func(): _view = posmod(_view - 1, 4))
	add_button("walk", Rect2(L.position.x + 40, by, 96, 26), "Stand" if _walk else "Walk", func(): _walk = not _walk)
	add_button("turn_r", Rect2(L.position.x + 142, by, 34, 26), ">", func(): _view = posmod(_view + 1, 4))
	add_button("random", Rect2(R.end.x - 212, by, 100, 26), "Surprise me", randomise, true, Color("c8a0ff"))
	add_button("done", Rect2(R.end.x - 104, by, 104, 26), "Start playing" if first_time else "Save look", _finish, true, Color("7fc86a"))

func draw_panel() -> void:
	var r := _frame()
	UiDraw.panel(self, r)
	UiDraw.text(self, r.position + Vector2(14, 24), "Create your character" if first_time else "Wardrobe", 16, Color("f5d77a"))
	var L := _left()
	UiDraw.rrect(self, L.grow(1), UiDraw.INK, 4)
	UiDraw.rrect(self, L, Color("2c2444"), 3)
	draw_rect(Rect2(L.position.x + 3, L.end.y - 44, L.size.x - 6, 41), Color("3a2c50"))
	var foot := Vector2(L.get_center().x, L.end.y - 18)
	draw_set_transform(foot, 0, Vector2(1, 0.42))
	draw_circle(Vector2.ZERO, 40, Color("5a4470"))
	draw_circle(Vector2.ZERO, 30, Color(0.08, 0.04, 0.14, 0.5))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if _sheet.is_empty():
		return
	var pose := "walk_%d" % (int(_t * 11.0) % 8) if _walk else ("blink" if fmod(_t, 3.4) > 3.26 else "idle_%d" % (int(_t * 1.6) % 2))
	var tex: Texture2D = _sheet["%s_%s" % ["front" if _view < 2 else "back", pose]]
	var z := 2.0
	var a := Vector2(Looks.db["anchor"][0], Looks.db["anchor"][1])
	var flip := _view in [1, 2]
	draw_set_transform(foot, 0, Vector2(-z if flip else z, z))
	draw_texture(tex, -a)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw() -> void:
	super._draw()
	var cur := _current()
	for b in buttons:
		if b["key"] == "tab_" + tab:
			draw_rect((b["rect"] as Rect2).grow(-1), Color(1.0, 0.55, 0.12, 0.42))
	for g in _grid:
		var c: Rect2 = g["rect"]
		var on: bool = g["value"] == cur
		if on:
			draw_rect(c.grow(-1), Color("7a5a3a"))
			draw_rect(c, UiDraw.TRIM, false, 2.0)
		if g["tex"] == null:
			UiDraw.text(self, c.get_center() + Vector2(0, 4), "None", 10, UiDraw.CREAM, true)
			continue
		var tx: Texture2D = g["tex"]
		var room := Rect2(c.position + Vector2(3, 3), c.size - Vector2(6, 6))
		if _grid.size() <= 5:
			room.size.y -= 12
			UiDraw.text(self, Vector2(c.get_center().x, c.end.y - 5), g["label"] if UiDraw.text_w(g["label"], 8) < c.size.x - 4 else g["label"].get_slice(" ", 1), 8, UiDraw.CREAM, true)
		var k := minf(room.size.x / tx.get_width(), room.size.y / tx.get_height())
		var sz := tx.get_size() * k
		draw_texture_rect(tx, Rect2(room.get_center() - sz / 2.0, sz), false)
	var R := _right()
	var y := R.position.y + 60 + 144
	for g in _grid:
		if g["value"] == cur:
			UiDraw.text(self, Vector2(R.position.x, y), g["label"], 11, Color("f5d77a"), false, true)
	var hint: String = {"body": "Skin tone", "face": "Eye colour"}.get(tab, "Colour")
	if not _swatch.is_empty():
		UiDraw.text(self, Vector2(R.end.x - UiDraw.text_w(hint, 9), y), hint, 9, UiDraw.MUTED)
	for s in _swatch:
		var q: Rect2 = (s["rect"] as Rect2).grow(-3)
		UiDraw.rrect(self, q, Color(s["hex"]), 2)
		if s["hex"] == _color():
			draw_rect(s["rect"], Color("fff6d8"), false, 2.0)
