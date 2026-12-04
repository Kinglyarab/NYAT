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
var _previews: Array = []        # [{id, t}] small fading catch boxes (top-left)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameState.changed.connect(queue_redraw)
	log_btn = Button.new()
	log_btn.text = "Collection Log"
	log_btn.focus_mode = Control.FOCUS_NONE
	log_btn.add_theme_font_size_override("font_size", 11)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiDraw.BG
	sb.border_color = UiDraw.TRIM
	sb.set_border_width_all(2)
	sb.set_content_margin_all(4)
	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = UiDraw.BG2
	log_btn.add_theme_stylebox_override("normal", sb)
	log_btn.add_theme_stylebox_override("hover", sbh)
	log_btn.add_theme_stylebox_override("pressed", sbh)
	log_btn.add_theme_color_override("font_color", Color("f2e6c8"))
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
	GameState.tycoon_changed.connect(queue_redraw)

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
	var r := Rect2(x0, 8, 176, 26)
	UiDraw.panel(self, r)
	UiDraw.coin(self, Vector2(x0 + 14, 21))
	UiDraw.text(self, Vector2(x0 + 24, 26), str(GameState.coins), 12, Color("f5d77a"))
	UiDraw.crown(self, Vector2(x0 + 72, 21))
	UiDraw.text(self, Vector2(x0 + 82, 26), str(GameState.crowns), 12, Color("d8c4ff"))
	UiDraw.bag(self, Vector2(x0 + 126, 22))
	UiDraw.text(self, Vector2(x0 + 136, 26), str(GameState.bag.size()), 12, Color("bfe8f2"))
	var ll := InputMgr.log_label()
	if ll != "":
		UiDraw.text(self, Vector2(vs.x - 124, 57), ll, 9, Color(1, 1, 1, 0.6), true)
	var cl := InputMgr.chairs_label()
	if cl != "":
		UiDraw.text(self, Vector2(vs.x - 124, 87), cl, 9, Color(1, 1, 1, 0.6), true)
	var on_floor: bool = GameState.location == "tycoon" and GameState.tycoon["archetype"] != ""
	build_btn.visible = on_floor
	if on_floor:
		var bl := InputMgr.build_label()
		if bl != "":
			UiDraw.text(self, Vector2(vs.x - 124, 117), bl, 9, Color(1, 1, 1, 0.6), true)
		# agency status: Hype and clients served
		var hr := Rect2(8, 8, 170, 34)
		UiDraw.panel(self, hr)
		UiDraw.text(self, hr.position + Vector2(8, 14), "Hype", 10, Color("ff9a4a"))
		UiDraw.meter(self, Rect2(hr.position.x + 40, hr.position.y + 6, 120, 8), float(GameState.tycoon["hype"]) / 100.0, Color("ff9a4a"))
		UiDraw.text(self, hr.position + Vector2(8, 28), "Clients served: %d" % int(GameState.tycoon.get("served", 0)), 9, Color(1, 1, 1, 0.7))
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
	# prompt
	if prompt != "":
		var font := ThemeDB.fallback_font
		var w := font.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 20
		var pr := Rect2(vs.x / 2.0 - w / 2.0, vs.y - 44, w, 24)
		UiDraw.panel(self, pr)
		UiDraw.text(self, Vector2(vs.x / 2.0, vs.y - 27), prompt, 12, Color("f2e6c8"), true)
	# toasts
	var y := 58.0
	for t in _toasts:
		var a := clampf(2.4 - t["t"], 0.0, 0.4) / 0.4
		UiDraw.text(self, Vector2(vs.x / 2.0, y), t["text"], 12, Color(1, 0.95, 0.8, a), true)
		y += 16
	# banner
	if _banner_t < 3.0:
		var a := clampf(minf(_banner_t * 3.0, (3.0 - _banner_t) * 2.0), 0.0, 1.0)
		var by := vs.y * 0.28
		draw_rect(Rect2(0, by - 22, vs.x, 40), Color(0.1, 0.06, 0.12, 0.55 * a))
		UiDraw.text(self, Vector2(vs.x / 2.0, by), _banner, 18, Color(1, 0.9, 0.65, a), true)
		UiDraw.text(self, Vector2(vs.x / 2.0, by + 14), _banner_sub, 10, Color(1, 1, 1, 0.8 * a), true)
