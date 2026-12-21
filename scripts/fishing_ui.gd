extends Control
# Rhythm fishing UI: the note bar along the bottom of the screen and the full catch
# card (shown only for brand-new Collection Log entries).
# Touch: tap anywhere to hit a note (except the X). Keyboard: Space. Controller: A.

const UiDraw := preload("res://scripts/ui_draw.gd")

const LEAD := 1.7            # seconds a note is visible before it reaches the hit zone

var fishing: Node   # fishing.gd
var hud: Control
var _click := false
var _touches := {}      # touch index -> true while a finger is down (for hold notes)
var _mouse_down := false
var _card_id := ""
var _card_t := 0.0
var _card_on := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func bar_rect() -> Rect2:
	var vs := get_viewport_rect().size
	var w := minf(vs.x - 32, 460)
	return Rect2(vs.x / 2.0 - w / 2.0, vs.y - 50, w, 38)

func hit_x() -> float:
	return bar_rect().position.x + 40

func cancel_center() -> Vector2:
	var b := bar_rect()
	return Vector2(b.end.x - 10, b.position.y - 22)

func is_held() -> bool:
	return not _touches.is_empty() or _mouse_down

func consume_click() -> bool:
	var c := _click
	_click = false
	return c

func toast(msg: String) -> void:
	hud.toast(msg)

func preview(id: String) -> void:
	hud.catch_preview(id)

func show_state() -> void:
	if fishing != null and fishing.state == fishing.S.CASTING:
		_touches.clear()
		_mouse_down = false
	queue_redraw()

func show_catch(id: String, _is_new: bool) -> void:
	_card_id = id
	_card_t = 0.0
	_card_on = true

func hide_card() -> void:
	_card_on = false

func _fishing_state() -> int:
	return fishing.state if fishing != null else 0

func _input(event: InputEvent) -> void:
	if _fishing_state() == 0:
		return
	if event is InputEventScreenTouch and not event.pressed:
		_touches.erase(event.index)
		return
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_down = false
		return
	var pos := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
		_touches[event.index] = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION:
		pos = event.position
		_mouse_down = true
	if pos == Vector2.INF:
		return
	if pos.distance_to(cancel_center()) <= 18.0:
		fishing.cancel()
	else:
		_click = true

func _process(delta: float) -> void:
	if _card_on:
		_card_t += delta
		if _card_t > 3.2:
			_card_on = false
	if _fishing_state() != 0 or _card_on or visible:
		queue_redraw()

const FLOW_COL := [Color("f8eed6"), Color("6fe0c8"), Color("c8a0ff"), Color("ffd45a")]
const FLOW_NAME := ["Flow", "Flow x2", "Flow x3", "FRENZY x4"]

func _draw() -> void:
	var st := _fishing_state()
	if st != 0:
		if st == fishing.S.CASTING or st == fishing.S.WAITING:
			var b := bar_rect()
			UiDraw.panel(self, b)
			_channel(b)
			var dots := ".".repeat(1 + int(fishing.clock * 3.0) % 3)
			var msg := "Casting" if st == fishing.S.CASTING else "Something's nibbling"
			UiDraw.text(self, b.get_center() + Vector2(0, 4), msg + dots, 11, UiDraw.CREAM, true)
			_draw_cancel()
		elif st == fishing.S.RHYTHM:
			_draw_bar()
			_draw_cancel()
	if _card_on:
		_draw_card()

func _channel(b: Rect2) -> Rect2:
	var ch := Rect2(b.position.x + 8, b.position.y + 8, b.size.x - 16, b.size.y - 16)
	UiDraw.rrect(self, ch.grow(1), UiDraw.INK, 3)
	UiDraw.rrect(self, ch, Color("1a2c4a"), 2)
	draw_rect(Rect2(ch.position.x + 2, ch.position.y + 1, ch.size.x - 4, 2), Color("264272"))
	return ch

func _draw_cancel() -> void:
	var cc := cancel_center()
	UiDraw.rrect(self, Rect2(cc - Vector2(11, 11), Vector2(22, 22)).grow(1), UiDraw.INK, 4)
	UiDraw.rrect(self, Rect2(cc - Vector2(11, 11), Vector2(22, 22)), UiDraw.PAPER_LIP, 3)
	UiDraw.rrect(self, Rect2(cc - Vector2(11, 11), Vector2(22, 20)), UiDraw.PAPER, 3)
	UiDraw.text(self, cc + Vector2(0, 3), "x", 12, UiDraw.PAPER_INK, true, true)
	var cl := InputMgr.cancel_label()
	if cl != "":
		UiDraw.text(self, cc + Vector2(0, -15), cl, 8, UiDraw.MUTED, true)

# A note is a little fish swimming toward the lure.
func _fish_note(c: Vector2, r: float, body: Color, belly: Color) -> void:
	var tail := PackedVector2Array([c + Vector2(r * 0.7, 0), c + Vector2(r * 1.7, -r * 0.75), c + Vector2(r * 1.7, r * 0.75)])
	draw_colored_polygon(PackedVector2Array([tail[0] + Vector2(-1, 0), tail[1] + Vector2(1.5, -1.5), tail[2] + Vector2(1.5, 1.5)]), UiDraw.INK)
	draw_set_transform(c, 0, Vector2(1.0, 0.72))
	draw_circle(Vector2.ZERO, r + 1.2, UiDraw.INK)
	draw_circle(Vector2.ZERO, r, body)
	draw_circle(Vector2(0, r * 0.35), r * 0.7, belly)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_colored_polygon(tail, body)
	draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.3), Vector2(2, 2)), UiDraw.INK)

func _draw_bar() -> void:
	var b := bar_rect()
	var f = fishing
	var clock: float = f.clock
	var since := fposmod(clock - f.beat0, f.interval)
	var pulse := exp(-since * 9.0)
	var tier: int = f.flow_tier()
	var fcol: Color = FLOW_COL[tier]
	# Frenzy: the whole plank glows
	if tier >= 3:
		UiDraw.rrect(self, b.grow(5), Color(1.0, 0.83, 0.35, 0.25 + pulse * 0.25), 6)
	UiDraw.panel(self, b, fcol if tier > 0 else UiDraw.TRIM)
	var ch := _channel(b)
	var ty := ch.get_center().y
	var hx := hit_x()
	var span := ch.end.x - 6 - hx
	# the lure: a ring that breathes on the beat
	var zr := 11.0 + pulse * 2.5
	draw_circle(Vector2(hx, ty), zr + 4, Color(fcol.r, fcol.g, fcol.b, 0.12 + pulse * 0.25))
	draw_arc(Vector2(hx, ty), zr, 0, TAU, 28, UiDraw.INK, 4.0)
	draw_arc(Vector2(hx, ty), zr, 0, TAU, 28, fcol, 2.0)
	draw_rect(Rect2(hx - 1, ty - 3, 2, 6), Color(fcol.r, fcol.g, fcol.b, 0.5))
	# notes
	var k: int = maxi(0, f.next_note - 3)
	while true:
		var n: Dictionary = f.note(k)
		var t: float = n["t"] - clock
		if t > LEAD:
			break
		var x := hx + t / LEAD * span
		var res = f.judged.get(k, "")
		var hold: bool = n["kind"] == "hold"
		var tail_t: float = n["t"] + n["dur"] - clock
		var tail_x := minf(hx + tail_t / LEAD * span, ch.end.x - 4)
		var wob := sin(clock * 9.0 + k * 1.7) * 1.2
		if hold and (res == "" or res == "holding"):
			var hx0 := maxf(x, hx) if res == "holding" else x
			if tail_x > hx0:
				UiDraw.rrect(self, Rect2(hx0, ty - 5, tail_x - hx0, 10), UiDraw.INK, 3)
				UiDraw.rrect(self, Rect2(hx0, ty - 4, tail_x - hx0, 8), Color("6fe0c8") if res == "holding" else Color("3aa89c"), 3)
				draw_rect(Rect2(hx0 + 2, ty - 3, maxf(0.0, tail_x - hx0 - 4), 1), Color("c8fff0"))
			if res == "":
				_fish_note(Vector2(x, ty + wob), 7.0, Color("6fe0c8"), Color("d8fff4"))
			else:
				draw_arc(Vector2(hx, ty), 14.0 + sin(clock * 20.0) * 1.5, 0, TAU, 24, Color("a8fff0"), 2.0)
		elif res == "":
			if t < -0.2:
				k += 1
				continue
			if n.get("star", false):
				var sc := Vector2(x, ty + wob)
				UiDraw.star(self, sc, 10.0, UiDraw.INK)
				UiDraw.star(self, sc, 8.0, Color("ffd45a"))
				UiDraw.star(self, sc + Vector2(-1, -1), 4.0, Color("fff6c8"))
				draw_rect(Rect2(sc + Vector2(10 + fmod(clock * 30.0, 6.0), -1), Vector2(3, 1)), Color(1, 0.9, 0.5, 0.7))
			elif n["pair"]:
				_fish_note(Vector2(x, ty + wob), 5.0, Color("ffb85a"), Color("fff0c8"))
			else:
				_fish_note(Vector2(x, ty + wob), 6.5, Color("ff8a70"), Color("ffe4d0"))
		elif res != "miss" and res != "holding" and t > -0.3:
			var a := clampf(1.0 + t / 0.3, 0.0, 1.0)
			draw_arc(Vector2(hx, ty), 13.0 + (1.0 - a) * 12.0, 0, TAU, 24, Color(fcol.r, fcol.g, fcol.b, a), 2.0)
		k += 1
		if k > f.next_note + 14:
			break
	# Flow badge (left, above the plank)
	var fb := Rect2(b.position.x, b.position.y - 22, 118, 17)
	UiDraw.rrect(self, fb.grow(1), UiDraw.INK, 3)
	UiDraw.rrect(self, fb, UiDraw.BG, 2)
	UiDraw.text(self, fb.position + Vector2(6, 12), FLOW_NAME[tier], 10, fcol, false, true)
	var mw := 44.0
	UiDraw.meter(self, Rect2(fb.end.x - mw - 6, fb.position.y + 5, mw, 6), f.flow_progress(), fcol)
	if f.flow_flash < 0.8 and tier > 0:
		var fa: float = 1.0 - f.flow_flash / 0.8
		UiDraw.text(self, Vector2(b.get_center().x, b.position.y - 44 - (1.0 - fa) * 10.0), FLOW_NAME[tier] + "!", 16, Color(fcol.r, fcol.g, fcol.b, fa), true, true)
	# session tally (right)
	var tl := "%d fish" % f.pulled
	var tw := UiDraw.text_w(tl, 10) + 14
	var tb := Rect2(b.end.x - 36 - tw, b.position.y - 22, tw, 17)
	UiDraw.rrect(self, tb.grow(1), UiDraw.INK, 3)
	UiDraw.rrect(self, tb, UiDraw.BG, 2)
	UiDraw.text(self, tb.position + Vector2(7, 12), tl, 10, UiDraw.CREAM)
	# judgement
	if f.judgement_t < 0.5:
		var a: float = 1.0 - f.judgement_t / 0.5
		var jc: Color = Color("9dffa8") if f.last_judgement == "Perfect!" else (Color("ffe9a0") if f.last_judgement == "Good" else (Color("a8fff0") if f.last_judgement == "Hold!" else (Color("ffd45a") if f.last_judgement == "Starfall!" else Color("ffa0a0"))))
		jc.a = a
		UiDraw.text(self, Vector2(b.get_center().x, b.position.y - 8 - (1.0 - a) * 8.0), f.last_judgement, 13, jc, true, true)
	# gentle first-cast hint
	if f.pulled == 0 and clock - f.beat0 < f.interval * 6.0:
		var hint := "Tap as each fish reaches the ring" if InputMgr.is_touch() else "Press %s as each fish reaches the ring" % InputMgr.action_label()
		UiDraw.text(self, Vector2(b.get_center().x, b.position.y - 28), hint, 10, UiDraw.CREAM, true)

# New Collection Log entry: a parchment card drops in at the top. It never stops the rhythm.
func _draw_card() -> void:
	var vs := get_viewport_rect().size
	var k := clampf(_card_t / 0.22, 0.0, 1.0)
	var out := clampf((_card_t - 2.8) / 0.4, 0.0, 1.0)
	var y := lerpf(-70.0, 34.0, k * k * (3.0 - 2.0 * k)) - out * 110.0
	var r := Rect2(vs.x / 2.0 - 110, y, 220, 58)
	var col := GameState.rarity_color(_card_id)
	for i in 10:
		var a := _card_t * 0.8 + i * TAU / 10.0
		var c0 := r.get_center()
		draw_line(c0 + Vector2(cos(a), sin(a) * 0.5) * 60.0, c0 + Vector2(cos(a), sin(a) * 0.5) * 150.0, Color(col.r, col.g, col.b, 0.16 * (1.0 - out)), 8.0)
	UiDraw.paper(self, r)
	draw_rect(Rect2(r.position.x + 3, r.position.y + 3, 4, r.size.y - 8), col.darkened(0.15))
	var icon := PixelArt.fish_icon(_card_id)
	var isz := Vector2(icon.get_width(), icon.get_height()) * 2.0
	draw_texture_rect(icon, Rect2(Vector2(r.position.x + 14, r.get_center().y - isz.y / 2.0), isz), false)
	var tx := r.position.x + 22 + isz.x
	UiDraw.text(self, Vector2(tx, r.position.y + 18), "New in your Collection Log!", 9, Color("b8742a"), false, true)
	UiDraw.text(self, Vector2(tx, r.position.y + 35), GameState.fish(_card_id).get("name", "?"), 14, UiDraw.PAPER_INK, false, true)
	UiDraw.text(self, Vector2(tx, r.position.y + 49), GameState.rarity_line(_card_id), 9, col.darkened(0.45))
