extends Control
# Base for small modal panels with buttons (station, market).
# Subclasses fill `buttons` in layout() and draw in draw_panel().
# Input: tap/click a button; keyboard/controller move between buttons by direction
# (arrows / stick / D-pad) and press with action; cancel closes.

const UiDraw := preload("res://scripts/ui_draw.gd")

signal closed

var buttons: Array = []   # [{rect: Rect2, label: String, enabled: bool, call: Callable, accent: Color, key: String}]
var sel := 0
var _t := 0.0
var _sel_key := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func open() -> void:
	visible = true
	_t = 0.0
	sel = 0
	_sel_key = ""
	buttons.clear()
	layout()

func close() -> void:
	if visible:
		visible = false
		closed.emit()

func panel_rect(w := 440.0, h := 250.0) -> Rect2:
	var vs := get_viewport_rect().size
	var pw := minf(vs.x - 24, w)
	var ph := minf(vs.y - 24, h)
	return Rect2(vs / 2.0 - Vector2(pw, ph) / 2.0, Vector2(pw, ph))

func layout() -> void:
	pass

func draw_panel() -> void:
	pass

func add_button(key: String, r: Rect2, label: String, cb: Callable, enabled := true, accent: Color = UiDraw.TRIM) -> void:
	buttons.append({"key": key, "rect": r, "label": label, "call": cb, "enabled": enabled, "accent": accent})

func press(i: int) -> void:
	if i < 0 or i >= buttons.size():
		return
	var b: Dictionary = buttons[i]
	if b["enabled"]:
		b["call"].call()
	else:
		Sfx.play("miss", 1.2, -8.0)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in buttons.size():
			if (buttons[i]["rect"] as Rect2).has_point(event.position):
				sel = i
				_sel_key = buttons[i]["key"]
				press(i)
				accept_event()
				return

func _move(dir: Vector2) -> void:
	if buttons.is_empty():
		return
	var from: Vector2 = (buttons[sel]["rect"] as Rect2).get_center()
	var best := -1
	var best_score := INF
	for i in buttons.size():
		if i == sel:
			continue
		var d: Vector2 = (buttons[i]["rect"] as Rect2).get_center() - from
		var along := d.dot(dir)
		if along <= 2.0:
			continue
		var score := along + absf(d.dot(Vector2(dir.y, -dir.x))) * 2.5
		if score < best_score:
			best_score = score
			best = i
	if best >= 0:
		sel = best
		_sel_key = buttons[best]["key"]

func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	buttons.clear()
	layout()
	# keep the selection on the same logical button after relayout
	if _sel_key != "":
		for i in buttons.size():
			if buttons[i]["key"] == _sel_key:
				sel = i
				break
	sel = clampi(sel, 0, maxi(0, buttons.size() - 1))
	if _t > 0.12:
		if Input.is_action_just_pressed("cancel"):
			close()
			return
		for pair in [["move_left", Vector2.LEFT], ["move_right", Vector2.RIGHT], ["move_up", Vector2.UP], ["move_down", Vector2.DOWN]]:
			if Input.is_action_just_pressed(pair[0]):
				_move(pair[1])
		if Input.is_action_just_pressed("action"):
			press(sel)
	queue_redraw()

func _draw() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.05, 0.03, 0.08, 0.55))
	draw_panel()
	var show_sel := not InputMgr.is_touch()
	for i in buttons.size():
		var b: Dictionary = buttons[i]
		UiDraw.button(self, b["rect"], b["label"], show_sel and i == sel, b["enabled"], b["accent"])
