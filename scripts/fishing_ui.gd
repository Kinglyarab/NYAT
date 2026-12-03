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
	return Rect2(vs.x / 2.0 - w / 2.0, vs.y - 52, w, 36)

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
	if not _card_on and pos.distance_to(cancel_center()) <= 18.0:
		fishing.cancel()
	else:
		_click = true

func _process(delta: float) -> void:
	if _fishing_state() != 0 or _card_on:
		_card_t += delta
		queue_redraw()
	elif visible:
		queue_redraw()

func _draw() -> void:
	var st := _fishing_state()
	if st == 0:
		return
	if st == fishing.S.CASTING or st == fishing.S.WAITING:
		var b := bar_rect()
		UiDraw.panel(self, b)
		var dots := ".".repeat(1 + int(fishing.clock * 3.0) % 3)
		UiDraw.text(self, b.get_center() + Vector2(0, 5), "Waiting for a bite" + dots, 12, Color(1, 1, 1, 0.85), true)
		_draw_cancel()
		return
	if st == fishing.S.RHYTHM:
		_draw_bar()
		_draw_cancel()
	if _card_on:
		_draw_card()

func _draw_cancel() -> void:
	var cc := cancel_center()
	draw_circle(cc, 13, Color(0, 0, 0, 0.5))
	draw_arc(cc, 13, 0, TAU, 24, Color(1, 1, 1, 0.6), 1.5)
	UiDraw.text(self, cc + Vector2(0, 5), "X", 12, Color(1, 1, 1, 0.85), true)
	var cl := InputMgr.cancel_label()
	if cl != "":
		UiDraw.text(self, cc + Vector2(-24, 5), cl, 9, Color(1, 1, 1, 0.6), true)

func _draw_bar() -> void:
	var b := bar_rect()
	var f = fishing
	var clock: float = f.clock
	var since := fposmod(clock - f.beat0, f.interval)
	var pulse := exp(-since * 9.0)
	UiDraw.panel(self, b)
	# track
	var ty := b.get_center().y
	draw_rect(Rect2(b.position.x + 8, ty - 1, b.size.x - 16, 2), Color(1, 1, 1, 0.12))
	# beat lines drifting with the notes
	var hx := hit_x()
	var span := b.end.x - 10 - hx
	# hit zone
	var zr := 13.0 + pulse * 3.0
	draw_circle(Vector2(hx, ty), zr + 3, Color(1, 0.85, 0.4, 0.15 + pulse * 0.25))
	draw_arc(Vector2(hx, ty), zr, 0, TAU, 28, Color("ffd8a0"), 2.0)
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
		var tail_x := minf(hx + tail_t / LEAD * span, b.end.x - 10)
		if hold and (res == "" or res == "holding"):
			var hx0 := maxf(x, hx) if res == "holding" else x
			if tail_x > hx0:
				draw_rect(Rect2(hx0, ty - 5, tail_x - hx0, 10), Color(0, 0, 0, 0.45))
				draw_rect(Rect2(hx0, ty - 4, tail_x - hx0, 8), Color("4fe8d8") if res == "holding" else Color("2fa8b8"))
				draw_circle(Vector2(tail_x, ty), 5, Color("8ff0f0"))
			if res == "":
				draw_circle(Vector2(x, ty + 1), 10, Color(0, 0, 0, 0.5))
				draw_circle(Vector2(x, ty), 9, Color("4fe8d8"))
				draw_circle(Vector2(x - 2, ty - 2), 3, Color(1, 1, 1, 0.6))
			else:
				draw_arc(Vector2(hx, ty), 15.0 + sin(clock * 20.0) * 1.5, 0, TAU, 24, Color("8ff0f0"), 2.0)
		elif res == "":
			if t < -0.2:
				k += 1
				continue
			var pair: bool = n["pair"]
			var col := Color("ffb84a") if pair else Color("ff6a5a")
			var r := 7.0 if pair else 8.0
			draw_circle(Vector2(x, ty + 1), r + 1, Color(0, 0, 0, 0.5))
			draw_circle(Vector2(x, ty), r, col)
			draw_circle(Vector2(x - 2, ty - 2), 3, Color(1, 1, 1, 0.5))
		elif res != "miss" and res != "holding" and t > -0.3:
			var a := clampf(1.0 + t / 0.3, 0.0, 1.0)
			draw_arc(Vector2(hx, ty), 14.0 + (1.0 - a) * 12.0, 0, TAU, 24, Color(0.5, 1, 0.6, a), 2.0)
		k += 1
		if k > f.next_note + 14:
			break
	# progress pips toward the next fish
	for i in f.NOTES_PER_FISH:
		var pc := Vector2(b.position.x + 22 + i * 16, b.position.y - 10)
		draw_circle(pc, 6, UiDraw.INK)
		draw_circle(pc, 4.5, Color("ffd84a") if i < f.progress else Color("4a3a50"))
	UiDraw.text(self, Vector2(b.position.x + 22 + 3 * 16, b.position.y - 6), "next fish", 9, Color(1, 1, 1, 0.6))
	# judgement + streak
	if f.judgement_t < 0.5:
		var a: float = 1.0 - f.judgement_t / 0.5
		var jc: Color = Color("7dff8a") if f.last_judgement == "Perfect!" else (Color("ffe08a") if f.last_judgement == "Good" else (Color("8ff0f0") if f.last_judgement == "Hold!" else Color("ff8a8a")))
		jc.a = a
		UiDraw.text(self, Vector2(hx, b.position.y - 26 - (1.0 - a) * 8.0), f.last_judgement, 13, jc, true)
	if f.streak >= 3:
		UiDraw.text(self, Vector2(b.get_center().x, b.position.y - 6), "Streak x%d" % f.streak, 11, Color("f5d77a"), true)
	UiDraw.text(self, Vector2(b.end.x - 100, b.position.y - 6), "%s · %d caught" % [f.tempo_name, f.pulled], 9, Color(1, 1, 1, 0.6), true)

func _draw_card() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.35))
	var k := clampf(_card_t / 0.18, 0.0, 1.0)
	var sz := Vector2(240, 150) * (0.85 + 0.15 * k)
	var r := Rect2(vs / 2.0 - sz / 2.0, sz)
	var col := GameState.rarity_color(_card_id)
	for i in 12:
		var a := _card_t * 0.6 + i * TAU / 12.0
		var p1 := vs / 2.0 + Vector2(cos(a), sin(a)) * 60.0
		var p2 := vs / 2.0 + Vector2(cos(a), sin(a)) * 170.0
		draw_line(p1, p2, Color(col.r, col.g, col.b, 0.18), 10.0)
	UiDraw.panel(self, r, col)
	var icon := PixelArt.fish_icon(_card_id)
	var isz := Vector2(icon.get_width(), icon.get_height()) * 3.0
	draw_texture_rect(icon, Rect2(Vector2(vs.x / 2.0 - isz.x / 2.0, r.position.y + 14), isz), false)
	var y := r.position.y + 14 + isz.y + 18
	UiDraw.text(self, Vector2(vs.x / 2.0, y), GameState.fish(_card_id).get("name", "?"), 16, col, true)
	UiDraw.text(self, Vector2(vs.x / 2.0, y + 16), GameState.rarity_line(_card_id), 11, Color(1, 1, 1, 0.85), true)
	var pulse := 0.75 + 0.25 * sin(_card_t * 6.0)
	UiDraw.text(self, Vector2(vs.x / 2.0, y + 32), "NEW COLLECTION LOG ENTRY!", 11, Color(1.0, 0.85, 0.3, pulse), true)
	var cont := "Tap to keep fishing" if InputMgr.is_touch() else "%s to keep fishing" % InputMgr.action_label()
	if _card_t > 0.35:
		UiDraw.text(self, Vector2(vs.x / 2.0, r.end.y + 16), cont, 10, Color(1, 1, 1, 0.75), true)
