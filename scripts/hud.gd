extends Control
# HUD: Coins / Crowns / Tackle Bag with the Collection Log button under it (top-right,
# as in the concept renders),
# interaction prompt (bottom-centre), toasts and the location banner.

const UiDraw := preload("res://scripts/ui_draw.gd")

signal log_pressed

var prompt := ""
var _toasts: Array = []          # [{text, t}]
var _banner := ""
var _banner_sub := ""
var _banner_t := 99.0
var log_btn: Button
var chairs_btn: Button
var build_btn: Button
signal chairs_pressed
signal build_pressed
signal wardrobe_pressed
var wardrobe_btn: Button
signal rush_pressed
signal hire_pressed
var rush_btn: Button
var hire_btn: Button
var floor_: Node = null            # tycoon.gd while on the Tycoon Floor
var _result := {}                  # {title, lines, kind, t}: a parchment result card
var _previews: Array = []        # [{id, t}] small fading catch boxes (top-left)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameState.changed.connect(queue_redraw)
	log_btn = Button.new()
	log_btn.text = "Collection Log"
	log_btn.focus_mode = Control.FOCUS_NONE
	log_btn.add_theme_font_size_override("font_size", 11)
	log_btn.add_theme_font_override("font", UiDraw.font())
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiDraw.PAPER
	sb.border_color = UiDraw.INK
	sb.set_border_width_all(1)
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(4)
	sb.shadow_color = UiDraw.PAPER_LIP
	sb.shadow_size = 0
	sb.set_content_margin_all(4)
	sb.expand_margin_bottom = 0
	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = Color("fff6d8")
	sbh.border_color = Color("c8903a")
	var sbp := sb.duplicate() as StyleBoxFlat
	sbp.bg_color = UiDraw.PAPER_LIP
	log_btn.add_theme_stylebox_override("normal", sb)
	log_btn.add_theme_stylebox_override("hover", sbh)
	log_btn.add_theme_stylebox_override("pressed", sbp)
	var sbd := sb.duplicate() as StyleBoxFlat
	sbd.bg_color = Color("b8a690")
	log_btn.add_theme_stylebox_override("disabled", sbd)
	log_btn.add_theme_color_override("font_disabled_color", Color("5a4048"))
	for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		log_btn.add_theme_color_override(cn, UiDraw.PAPER_INK)
	log_btn.anchor_left = 1.0
	log_btn.anchor_right = 1.0
	log_btn.offset_left = -112
	log_btn.offset_right = -8
	log_btn.offset_top = 40
	log_btn.offset_bottom = 64
	log_btn.pressed.connect(func(): log_pressed.emit())
	add_child(log_btn)
	chairs_btn = log_btn.duplicate(0) as Button
	chairs_btn.text = "Chairs"
	chairs_btn.offset_top = 70
	chairs_btn.offset_bottom = 94
	chairs_btn.pressed.connect(func(): chairs_pressed.emit())
	add_child(chairs_btn)
	build_btn = log_btn.duplicate(0) as Button
	build_btn.text = "Build"
	build_btn.offset_top = 100
	build_btn.offset_bottom = 124
	build_btn.pressed.connect(func(): build_pressed.emit())
	add_child(build_btn)
	wardrobe_btn = log_btn.duplicate(0) as Button
	wardrobe_btn.text = "Wardrobe"
	wardrobe_btn.offset_top = 100
	wardrobe_btn.offset_bottom = 124
	wardrobe_btn.pressed.connect(func(): wardrobe_pressed.emit())
	add_child(wardrobe_btn)
	rush_btn = log_btn.duplicate(0) as Button
	rush_btn.text = "Rush Hour"
	rush_btn.offset_top = 130
	rush_btn.offset_bottom = 154
	rush_btn.pressed.connect(func(): rush_pressed.emit())
	add_child(rush_btn)
	hire_btn = log_btn.duplicate(0) as Button
	hire_btn.text = "Hire Intern"
	hire_btn.offset_top = 160
	hire_btn.offset_bottom = 184
	hire_btn.pressed.connect(func(): hire_pressed.emit())
	add_child(hire_btn)
	GameState.tycoon_changed.connect(queue_redraw)

func show_result(title: String, lines: Array, kind := "") -> void:
	_result = {"title": title, "lines": lines, "kind": kind, "t": 0.0}

func set_prompt(p: String) -> void:
	if p != prompt:
		prompt = p
		queue_redraw()

func toast(msg: String) -> void:
	for t in _toasts:
		if t["text"] == msg:
			t["t"] = 0.0
			return
	_toasts.append({"text": msg, "t": 0.0})
	if _toasts.size() > 3:
		_toasts.pop_front()

func catch_preview(id: String) -> void:
	_previews.append({"id": id, "t": 0.0})
	if _previews.size() > 4:
		_previews.pop_front()

func banner(title: String, sub: String) -> void:
	_banner = title
	_banner_sub = sub
	_banner_t = 0.0

func _process(delta: float) -> void:
	_banner_t += delta
	if not _result.is_empty():
		_result["t"] += delta
		if _result["t"] > 6.0:
			_result = {}
		queue_redraw()
	var on_floor: bool = floor_ != null and is_instance_valid(floor_) and GameState.tycoon["archetype"] != ""
	rush_btn.visible = on_floor and GameState.unlocked("rush")
	if rush_btn.visible:
		var wait := GameState.rush_wait()
		rush_btn.text = "Rush!  %ds" % int(ceil(floor_.rush_t)) if floor_.rush_on else ("Rush Hour" if wait <= 0 else "Bell  %ds" % wait)
		rush_btn.disabled = floor_.rush_on or wait > 0
		if floor_.rush_on:
			queue_redraw()
	hire_btn.visible = on_floor and int(GameState.tycoon.get("helpers", 0)) < GameState.helper_slots()
	if hire_btn.visible:
		hire_btn.text = "Intern  %d" % GameState.helper_price()
	for t in _toasts:
		t["t"] += delta
	_toasts = _toasts.filter(func(t): return t["t"] < 2.4)
	for p in _previews:
		p["t"] += delta
	_previews = _previews.filter(func(p): return p["t"] < 3.0)
	queue_redraw()

func modulate_preview(r: Rect2, col: Color, a: float) -> void:
	draw_rect(r.grow(2), Color(UiDraw.INK.r, UiDraw.INK.g, UiDraw.INK.b, a))
	draw_rect(r, Color(UiDraw.BG.r, UiDraw.BG.g, UiDraw.BG.b, 0.92 * a))
	draw_rect(r, Color(col.r, col.g, col.b, a), false, 1.0)

func _draw() -> void:
	# currencies (top-right)
	var vs := get_viewport_rect().size
	var x0 := vs.x - 8 - 176
	var r := Rect2(x0, 8, 176, 24)
	UiDraw.panel(self, r)
	UiDraw.coin(self, Vector2(x0 + 14, 20))
	UiDraw.text(self, Vector2(x0 + 24, 24), str(GameState.coins), 11, Color("f9df8a"), false, true)
	UiDraw.crown(self, Vector2(x0 + 76, 20))
	UiDraw.text(self, Vector2(x0 + 86, 24), str(GameState.crowns), 11, Color("d8c4ff"), false, true)
	UiDraw.bag(self, Vector2(x0 + 126, 21))
	UiDraw.text(self, Vector2(x0 + 136, 24), str(GameState.bag.size()), 11, Color("bfe8f2"), false, true)
	var ll := InputMgr.log_label()
	if ll != "":
		UiDraw.text(self, Vector2(vs.x - 124, 57), ll, 9, Color(1, 1, 1, 0.6), true)
	var cl := InputMgr.chairs_label()
	if cl != "":
		UiDraw.text(self, Vector2(vs.x - 124, 87), cl, 9, Color(1, 1, 1, 0.6), true)
	var on_floor: bool = GameState.location == "tycoon" and GameState.tycoon["archetype"] != ""
	build_btn.visible = on_floor
	# the shop floor needs this spot for Build; the V key / L3 still opens it there
	wardrobe_btn.visible = not on_floor
	if not on_floor and InputMgr.wardrobe_label() != "":
		UiDraw.text(self, Vector2(vs.x - 124, 117), InputMgr.wardrobe_label(), 9, Color(1, 1, 1, 0.6), true)
	if on_floor:
		var bl := InputMgr.build_label()
		if bl != "":
			UiDraw.text(self, Vector2(vs.x - 124, 117), bl, 9, Color(1, 1, 1, 0.6), true)
		var rl := InputMgr.build_label()
		if rush_btn.visible and rl != "":
			UiDraw.text(self, Vector2(vs.x - 124, 147), "R" if rl == "B" else "RB", 9, Color(1, 1, 1, 0.6), true)
		# agency status: stars, Hype, and the to-do list for the next star
		var hr := Rect2(8, 8, 178, 36)
		UiDraw.panel(self, hr)
		var n_stars := GameState.stars()
		for i in 5:
			var sc := Vector2(hr.position.x + 14 + i * 13, hr.position.y + 12)
			UiDraw.star(self, sc, 6.5, UiDraw.INK)
			UiDraw.star(self, sc, 5.0, Color("ffd45a") if i < n_stars else Color("5a3a48"))
		UiDraw.text(self, Vector2(hr.end.x - 8 - UiDraw.text_w("%d served" % int(GameState.tycoon.get("served", 0)), 9), hr.position.y + 15), "%d served" % int(GameState.tycoon.get("served", 0)), 9, UiDraw.MUTED)
		UiDraw.text(self, hr.position + Vector2(8, 30), "Hype", 9, Color("ffb070"))
		UiDraw.meter(self, Rect2(hr.position.x + 36, hr.position.y + 24, 132, 6), float(GameState.tycoon["hype"]) / 100.0, Color("ff9a4a"))
		var goals := GameState.current_goals()
		if not goals.is_empty():
			var gr := Rect2(8, 50, 178, 22 + goals.size() * 15)
			UiDraw.paper(self, gr)
			var def: Dictionary = GameState.ranks()[n_stars]
			UiDraw.text(self, gr.position + Vector2(8, 14), "Next star: %s" % def.get("title", ""), 9, Color("b8742a"), false, true)
			for i in goals.size():
				var g: Dictionary = goals[i]
				var gy := gr.position.y + 28 + i * 15
				var box := Rect2(gr.position.x + 8, gy - 8, 9, 9)
				UiDraw.rrect(self, box.grow(1), UiDraw.PAPER_INK, 2)
				UiDraw.rrect(self, box, Color("7fc86a") if g["done"] else Color("fffaf0"), 1)
				if g["done"]:
					draw_line(box.position + Vector2(2, 5), box.position + Vector2(4, 7), Color.WHITE, 1.5)
					draw_line(box.position + Vector2(4, 7), box.position + Vector2(8, 2), Color.WHITE, 1.5)
				var tcol := Color(0.29, 0.16, 0.19, 0.55) if g["done"] else UiDraw.PAPER_INK
				UiDraw.text(self, Vector2(gr.position.x + 23, gy), g["text"], 9, tcol)
				if not g["done"] and g["target"] > 1.0:
					var pt := "%d/%d" % [int(g["value"]), int(g["target"])]
					UiDraw.text(self, Vector2(gr.end.x - 8 - UiDraw.text_w(pt, 9), gy), pt, 9, Color("8a5a3a"))
		# Rush Hour ribbon (top centre)
		if floor_ != null and is_instance_valid(floor_) and floor_.rush_on:
			var rr := Rect2(vs.x / 2.0 - 110, 8, 220, 30)
			UiDraw.panel(self, rr, Color("ff9ad0"))
			UiDraw.text(self, rr.position + Vector2(10, 14), "RUSH HOUR", 10, Color("ffb0e0"), false, true)
			UiDraw.text(self, rr.position + Vector2(86, 14), "served %d   combo x%d" % [floor_.rush_served, floor_.combo], 9, UiDraw.CREAM)
			UiDraw.meter(self, Rect2(rr.position.x + 10, rr.position.y + 19, rr.size.x - 20, 5), floor_.rush_t / float(GameState.rush_cfg().get("secs", 60)), Color("ff9ad0"))
	# catch previews (top-left), newest at the top
	var py := 10.0
	for i in range(_previews.size() - 1, -1, -1):
		var p: Dictionary = _previews[i]
		var id: String = p["id"]
		var a := clampf(minf(p["t"] / 0.15, (3.0 - p["t"]) / 0.6), 0.0, 1.0)
		var slide := (1.0 - clampf(p["t"] / 0.15, 0.0, 1.0)) * -20.0
		var box := Rect2(10 + slide, py, 150, 34)
		var col := GameState.rarity_color(id)
		modulate_preview(box, col, a)
		var icon := PixelArt.fish_icon(id)
		draw_texture(icon, box.position + Vector2(6, 17 - icon.get_height() / 2.0), Color(1, 1, 1, a))
		UiDraw.text(self, box.position + Vector2(44, 15), GameState.fish(id).get("name", "?"), 11, Color(col.r, col.g, col.b, a))
		UiDraw.text(self, box.position + Vector2(44, 28), GameState.rarity_line(id), 9, Color(1, 1, 1, 0.7 * a))
		py += 40
	# prompt: a little plaque with a key cap
	if prompt != "":
		var ptxt := prompt
		var key := ""
		if ptxt.begins_with("[") and ptxt.find("] ") > 0:
			key = ptxt.substr(1, ptxt.find("] ") - 1)
			ptxt = ptxt.substr(ptxt.find("] ") + 2)
		var kw := (maxf(14.0, UiDraw.text_w(key, 9) + 8.0) + 6.0) if key != "" else 0.0
		var w := UiDraw.text_w(ptxt, 11) + 22 + kw
		var pr := Rect2(vs.x / 2.0 - w / 2.0, vs.y - 40, w, 22)
		UiDraw.panel(self, pr)
		if key != "":
			UiDraw.keycap(self, pr.position + Vector2(8, 4), key)
		UiDraw.text(self, Vector2(pr.position.x + 11 + kw, pr.position.y + 15), ptxt, 11, UiDraw.CREAM)
	# toasts: small walnut pills under the top bar
	var y := 50.0
	for t in _toasts:
		var a := clampf(2.4 - t["t"], 0.0, 0.4) / 0.4
		var tw := UiDraw.text_w(t["text"], 10) + 18
		var tr := Rect2(vs.x / 2.0 - tw / 2.0, y, tw, 16)
		UiDraw.rrect(self, tr.grow(1), Color(UiDraw.INK.r, UiDraw.INK.g, UiDraw.INK.b, 0.85 * a), 3)
		UiDraw.rrect(self, tr, Color(UiDraw.BG.r, UiDraw.BG.g, UiDraw.BG.b, 0.92 * a), 2)
		UiDraw.text(self, Vector2(vs.x / 2.0, y + 12), t["text"], 10, Color(1, 0.95, 0.84, a), true)
		y += 20
	# banner: a hanging wooden sign
	if _banner_t < 3.0:
		var a := clampf(minf(_banner_t * 3.0, (3.0 - _banner_t) * 2.0), 0.0, 1.0)
		var bw := maxf(UiDraw.text_w(_banner, 16) + 60, UiDraw.text_w(_banner_sub, 9) + 40)
		var drop := (1.0 - clampf(_banner_t * 4.0, 0.0, 1.0)) * -30.0
		var br := Rect2(vs.x / 2.0 - bw / 2.0, vs.y * 0.2 + drop, bw, 40)
		if a > 0.05:
			for cx in [br.position.x + 14, br.end.x - 15]:
				draw_rect(Rect2(cx, br.position.y - 14, 1, 14), Color(0.95, 0.9, 0.8, a))
			UiDraw.panel(self, br)
			UiDraw.text(self, Vector2(vs.x / 2.0, br.position.y + 19), _banner, 16, Color(1, 0.9, 0.62, a), true)
			UiDraw.text(self, Vector2(vs.x / 2.0, br.position.y + 32), _banner_sub, 9, Color(0.97, 0.93, 0.84, a), true)
	# result card (Rush Hour summary, new star)
	if not _result.is_empty():
		var t: float = _result["t"]
		var k := clampf(t / 0.25, 0.0, 1.0)
		var out := clampf((t - 5.5) / 0.5, 0.0, 1.0)
		var lines: Array = _result["lines"]
		var sz := Vector2(210, 44 + lines.size() * 14)
		var rr2 := Rect2(vs.x / 2.0 - sz.x / 2.0, vs.y * 0.3 - sz.y / 2.0 + (1.0 - k) * 20.0 - out * 30.0, sz.x, sz.y)
		if out < 0.9:
			UiDraw.paper(self, rr2)
			var kind: String = _result["kind"]
			if kind == "star":
				UiDraw.star(self, Vector2(rr2.position.x + 20, rr2.position.y + 18), 10.0, UiDraw.PAPER_INK)
				UiDraw.star(self, Vector2(rr2.position.x + 20, rr2.position.y + 18), 8.0, Color("ffc83a"))
			elif kind != "":
				var gc: Color = {"S": Color("ff8ad0"), "A": Color("ffb43a"), "B": Color("5fb4ff"), "C": Color("9a8a80")}.get(kind, Color("9a8a80"))
				UiDraw.rrect(self, Rect2(rr2.position + Vector2(8, 7), Vector2(24, 24)).grow(1), UiDraw.PAPER_INK, 4)
				UiDraw.rrect(self, Rect2(rr2.position + Vector2(8, 7), Vector2(24, 24)), gc, 3)
				UiDraw.text(self, rr2.position + Vector2(20, 25), kind, 16, Color.WHITE, true, true)
			UiDraw.text(self, rr2.position + Vector2(40, 24), _result["title"], 13, UiDraw.PAPER_INK, false, true)
			for i in lines.size():
				UiDraw.text(self, rr2.position + Vector2(14, 46 + i * 14), str(lines[i]), 10, UiDraw.PAPER_INK)
