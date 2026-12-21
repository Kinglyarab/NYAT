extends Control
# Collection Log overlay. One tab per pond; tap a tab or press left/right to switch.
# Logged entries show their art and count; unlogged ones show a dark silhouette.
# A pond whose tier is still locked shows a locked tab.

const UiDraw := preload("res://scripts/ui_draw.gd")

signal closed

var pond_id := "sunlit_park_pond"
var close_btn: Button
var _t := 0.0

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

func pond_ids() -> Array:
	var out: Array = GameState.ponds.keys()
	out.sort_custom(func(a, b): return int(GameState.ponds[a].get("tier", 1)) < int(GameState.ponds[b].get("tier", 1)))
	return out

func _tab_rect(i: int) -> Rect2:
	var r := _panel_rect()
	var n := pond_ids().size()
	var w := (r.size.x - 24 - 6 * (n - 1)) / n
	return Rect2(r.position.x + 12 + i * (w + 6), r.position.y + 34, w, 22)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var ids := pond_ids()
		for i in ids.size():
			if _tab_rect(i).has_point(event.position):
				pond_id = ids[i]
				Sfx.play("tick", 1.6)
				accept_event()
				return

func open(start_pond := "") -> void:
	if start_pond != "" and GameState.ponds.has(start_pond):
		pond_id = start_pond
	visible = true
	_t = 0.0
	queue_redraw()

func close() -> void:
	if visible:
		visible = false
		closed.emit()

func _panel_rect() -> Rect2:
	var vs := get_viewport_rect().size
	var w := minf(vs.x - 24, 480)
	var h := minf(vs.y - 24, 270)
	return Rect2(vs / 2.0 - Vector2(w, h) / 2.0, Vector2(w, h))

func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var r := _panel_rect()
	close_btn.position = Vector2(r.end.x - 34, r.position.y + 4)
	close_btn.size = Vector2(30, 26)
	if _t > 0.1 and (Input.is_action_just_pressed("cancel") or Input.is_action_just_pressed("log")):
		close()
		return
	var ids := pond_ids()
	var cur := ids.find(pond_id)
	if Input.is_action_just_pressed("move_left") and cur > 0:
		pond_id = ids[cur - 1]
	if Input.is_action_just_pressed("move_right") and cur < ids.size() - 1:
		pond_id = ids[cur + 1]
	queue_redraw()

func _draw() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.05, 0.03, 0.08, 0.6))
	var r := _panel_rect()
	UiDraw.panel(self, r)
	UiDraw.text(self, r.position + Vector2(14, 24), "Collection Log", 16, Color("f5d77a"))
	var pond: Dictionary = GameState.ponds.get(pond_id, {})
	var tier := int(pond.get("tier", 1))
	var rot: String = GameState.tiers.get(str(tier), {}).get("rotation", "")
	var ids: Array = pond.get("fish", [])
	var got := GameState.clog_count_for_pond(pond_id)
	# tabs
	var all_ponds := pond_ids()
	for i in all_ponds.size():
		var pid: String = all_ponds[i]
		var tr := _tab_rect(i)
		var pt := int(GameState.ponds[pid].get("tier", 1))
		var open := GameState.tier_unlocked(pt)
		var sel := pid == pond_id
		draw_rect(tr, Color("55303a") if sel else Color("261b30"))
		draw_rect(tr, Color("d4a24c") if sel else Color("6a4a54"), false, 1.0)
		var label := "T%d  %s" % [pt, GameState.ponds[pid].get("name", "?")]
		if not open:
			label += "  (locked)"
		var have := GameState.clog_count_for_pond(pid)
		var tot: int = GameState.ponds[pid].get("fish", []).size()
		UiDraw.text(self, tr.position + Vector2(8, 15), label, 10, Color("f2e6c8") if open else Color(1, 1, 1, 0.45))
		UiDraw.text(self, Vector2(tr.end.x - 32, tr.position.y + 15), "%d/%d" % [have, tot], 10, Color("7fd36b") if have == tot else Color(1, 1, 1, 0.7))
	var tab := _tab_rect(0)
	UiDraw.text(self, Vector2(r.end.x - 120, r.position.y + 24), "rotates %s" % rot, 9, Color(1, 1, 1, 0.5))
	# grid
	var cols := 6 if ids.size() > 10 else 5
	var gap := 6.0
	var cw := (r.size.x - 24 - gap * (cols - 1)) / cols
	var ch := 62.0
	var iscale := 1.0 if cols == 6 else 1.5
	var top := tab.end.y + 8
	for i in ids.size():
		var id: String = ids[i]
		var cx := r.position.x + 12 + (i % cols) * (cw + gap)
		var cy := top + (i / cols) * (ch + gap)
		var cell := Rect2(cx, cy, cw, ch)
		var have := GameState.clog.has(id)
		draw_rect(cell, Color("2a1826"))
		draw_rect(cell, GameState.rarity_color(id) if have else Color("6a4a54"), false, 1.0)
		var icon := PixelArt.fish_icon(id)
		var isz := Vector2(icon.get_width(), icon.get_height()) * iscale
		var ip := Vector2(cx + cw / 2.0 - isz.x / 2.0, cy + 8)
		if have:
			draw_texture_rect(icon, Rect2(ip, isz), false)
			_name(GameState.fish(id).get("name", "?"), Vector2(cx + cw / 2.0, cy + ch - 16), cw - 4, GameState.rarity_color(id))
			UiDraw.text(self, Vector2(cx + cw / 2.0, cy + ch - 5), "x%d" % int(GameState.clog[id]), 9, Color(1, 1, 1, 0.7), true)
		else:
			draw_texture_rect(icon, Rect2(ip, isz), false, Color(0, 0, 0, 0.55))
			UiDraw.text(self, Vector2(cx + cw / 2.0, cy + ch - 16), "???", 9, Color(1, 1, 1, 0.4), true)
			UiDraw.text(self, Vector2(cx + cw / 2.0, cy + ch - 5), GameState.rarity_line(id), 9, Color(1, 1, 1, 0.3), true)
	# footer: progress toward the next locked tier
	var next_line := "All pond tiers unlocked"
	for t in [2, 3]:
		if not GameState.tier_unlocked(t):
			var req = GameState.tier_required(t)
			next_line = "Tier %d unlocks at %s entries" % [t, "TBD" if req == null else str(req)]
			break
	UiDraw.text(self, Vector2(r.position.x + 14, r.end.y - 12), "Total log entries: %d   ·   %s" % [GameState.clog_total(), next_line], 10, Color(1, 1, 1, 0.65))

# Names that don't fit the cell wrap onto two lines.
func _name(n: String, at: Vector2, max_w: float, col: Color) -> void:
	var font := preload("res://scripts/ui_draw.gd").font()
	if font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x <= max_w or not (" " in n):
		UiDraw.text(self, at, n, 9, col, true)
		return
	var parts := n.split(" ")
	var first := parts[0]
	var rest := " ".join(parts.slice(1))
	UiDraw.text(self, at + Vector2(0, -9), first, 8, col, true)
	UiDraw.text(self, at, rest, 8, col, true)
