extends Control
# Chair picker: shows owned flex chairs; tap / click / 1-2-3 / arrows + action to equip.
# Close with Esc, C, the controller's Select/B, or the X button.

const UiDraw := preload("res://scripts/ui_draw.gd")

signal closed
signal equipped(id: String)

var close_btn: Button
var _t := 0.0
var _sel := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	close_btn = Button.new()
	close_btn.text = "X"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.flat = true
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.add_theme_color_override("font_color", Color("f2e6c8"))
	close_btn.pressed.connect(close)
	add_child(close_btn)

func open() -> void:
	visible = true
	_t = 0.0
	_sel = maxi(0, GameState.chairs_owned.find(GameState.equipped_chair))

func close() -> void:
	if visible:
		visible = false
		closed.emit()

func _panel_rect() -> Rect2:
	var vs := get_viewport_rect().size
	var w := minf(vs.x - 24, 440)
	var h := minf(vs.y - 24, 250)
	return Rect2(vs / 2.0 - Vector2(w, h) / 2.0, Vector2(w, h))

func _card_rect(i: int) -> Rect2:
	var r := _panel_rect()
	var n := maxi(1, GameState.chairs_owned.size())
	var gap := 8.0
	var cw := (r.size.x - 24 - gap * (n - 1)) / n
	return Rect2(r.position.x + 12 + i * (cw + gap), r.position.y + 40, cw, r.size.y - 66)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in GameState.chairs_owned.size():
			if _card_rect(i).has_point(event.position):
				_equip(i)
				accept_event()
				return

func _equip(i: int) -> void:
	if i < 0 or i >= GameState.chairs_owned.size():
		return
	_sel = i
	var id: String = GameState.chairs_owned[i]
	if id != GameState.equipped_chair:
		GameState.equip_chair(id)
		Sfx.play("chime")
		equipped.emit(id)

func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var r := _panel_rect()
	close_btn.position = Vector2(r.end.x - 34, r.position.y + 4)
	close_btn.size = Vector2(30, 26)
	if _t > 0.1:
		if Input.is_action_just_pressed("cancel") or Input.is_action_just_pressed("chairs"):
			close()
			return
		if Input.is_action_just_pressed("move_left"):
			_sel = maxi(0, _sel - 1)
		if Input.is_action_just_pressed("move_right"):
			_sel = mini(GameState.chairs_owned.size() - 1, _sel + 1)
		if Input.is_action_just_pressed("action"):
			_equip(_sel)
		for k in 3:
			if Input.is_key_pressed(KEY_1 + k) and _t > 0.15:
				_equip(k)
	queue_redraw()

func _draw() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.05, 0.03, 0.08, 0.55))
	var r := _panel_rect()
	UiDraw.panel(self, r)
	UiDraw.text(self, r.position + Vector2(14, 24), "Chairs", 16, Color("f5d77a"))
	var sl := InputMgr.sit_label()
	var hint := "Tap SIT to sit anywhere" if sl == "" else "Press %s to sit anywhere" % sl
	UiDraw.text(self, Vector2(r.position.x + 84, r.position.y + 22), hint, 10, Color(1, 1, 1, 0.6))
	for i in GameState.chairs_owned.size():
		var id: String = GameState.chairs_owned[i]
		var c := GameState.chair(id)
		var cr := _card_rect(i)
		var rar: String = c.get("rarity", "common")
		var col := GameState.rarity_color_of(rar)
		var eq := id == GameState.equipped_chair
		draw_rect(cr, Color("231830"))
		draw_rect(cr, col if (eq or i == _sel) else Color("4a3a50"), false, 2.0 if eq else 1.0)
		if i == _sel and not InputMgr.is_touch():
			draw_rect(cr.grow(3), Color(1, 1, 1, 0.25 + 0.15 * sin(_t * 5.0)), false, 1.0)
		_draw_chair_icon(id, Rect2(cr.position + Vector2(6, 6), Vector2(cr.size.x - 12, 92)))
		var y := cr.position.y + 112
		UiDraw.text(self, Vector2(cr.get_center().x, y), c.get("name", id), 11, col, true)
		UiDraw.text(self, Vector2(cr.get_center().x, y + 13), GameState.rarity_label_of(rar), 9, Color(1, 1, 1, 0.7), true)
		var tag := "Equipped" if eq else ("Tap to equip" if InputMgr.is_touch() else "%d / %s to equip" % [i + 1, InputMgr.action_label()])
		UiDraw.text(self, Vector2(cr.get_center().x, cr.end.y - 8), tag, 9, Color("7fd36b") if eq else Color(1, 1, 1, 0.55), true)
	UiDraw.text(self, Vector2(r.get_center().x, r.end.y - 10), GameState.chair(GameState.equipped_chair).get("blurb", ""), 9, Color(1, 1, 1, 0.65), true)

func _draw_chair_icon(id: String, box: Rect2) -> void:
	var c := GameState.chair(id)
	var parts: Array = []
	if c.get("kind", "static") == "crescent":
		parts = ["chair_crescent_cloud", "chair_crescent_swing", "chair_crescent_moon"]
	else:
		parts = [c.get("art", "prop_chair")]
	# fit the tallest part into the box, bottom-aligned
	var tex: Texture2D = Art.tex(parts[0])
	if parts.size() == 1:
		var sc := minf(box.size.y / tex.get_height(), box.size.x / tex.get_width())
		sc = floorf(sc) if sc >= 1.0 else sc
		var sz := tex.get_size() * sc
		draw_texture_rect(tex, Rect2(Vector2(box.get_center().x - sz.x / 2.0, box.end.y - sz.y), sz), false)
		return
	var sc2 := minf(1.0, box.size.y / 132.0)
	var base := Vector2(box.get_center().x, box.end.y - 4)
	var pivot := base + Vector2(0, -(14 + 62 + 2) * sc2)
	var cl: Texture2D = Art.tex("chair_crescent_cloud")
	draw_texture_rect(cl, Rect2(base - Art.anchor("chair_crescent_cloud") * sc2 + Vector2(0, 2), cl.get_size() * sc2), false)
	var sw: Texture2D = Art.tex("chair_crescent_swing")
	draw_texture_rect(sw, Rect2(pivot - Art.anchor("chair_crescent_swing") * sc2, sw.get_size() * sc2), false)
	var mn: Texture2D = Art.tex("chair_crescent_moon")
	var mp := pivot - Art.anchor("chair_crescent_moon") * sc2
	draw_texture_rect(mn, Rect2(mp, mn.get_size() * sc2), false)
