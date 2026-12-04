extends Control
# Build mode on the Tycoon Floor: buy, place and move stations on the grid.
# Touch / mouse: tap a shop card to pick up a new station, tap the floor to move it,
#   then tap Place. Tap an existing station to pick it up and move it.
# Keyboard / controller: arrows move the cursor, 1-4 picks a shop item,
#   Space / A picks up or places, Esc / B cancels or leaves build mode.
# Placement must stay on the floor, off other stations, clear of the door and
# portal, and keep every client spot reachable from the door.

const UiDraw := preload("res://scripts/ui_draw.gd")
const WorldBase := preload("res://scripts/world_base.gd")

signal closed

const SHOP := ["reception_desk", "quantum_synthesizer", "slime_vat", "containment_pylon"]

var floor_: Node2D
var overlay: Node2D
var cursor := Vector2(4, 4)        # grid point under the cursor (ghost centre)
var carrying := ""                 # station type being placed
var moving_id := ""                # existing station being moved ("" = buying new)
var valid := false
var _t := 0.0
var _flash := ""
var _flash_t := 9.0
var buttons: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func open(world: Node2D) -> void:
	floor_ = world
	floor_.paused_for_build = true
	floor_.clear_clients()
	var fs := GameState.floor_size()
	cursor = (fs / 2.0).snapped(Vector2(0.5, 0.5))
	carrying = ""
	moving_id = ""
	overlay = Node2D.new()
	overlay.z_index = 35
	overlay.draw.connect(_draw_overlay)
	floor_.add_child(overlay)
	visible = true
	_t = 0.0

func close() -> void:
	if not visible:
		return
	_cancel_carry()
	if overlay != null:
		overlay.queue_free()
		overlay = null
	floor_.paused_for_build = false
	visible = false
	closed.emit()

func flash(msg: String) -> void:
	_flash = msg
	_flash_t = 0.0

# ---------------------------------------------------------------- actions

func start_buy(type: String) -> void:
	var price := GameState.buy_price(type)
	if price < 0:
		flash("You own the maximum number of these")
		Sfx.play("miss", 1.2)
		return
	if GameState.coins < price:
		flash("Need %d Coins" % price)
		Sfx.play("miss", 1.2)
		return
	_cancel_carry()
	carrying = type
	moving_id = ""
	Sfx.play("tick", 1.4)

func pick_up(id: String) -> void:
	_cancel_carry()
	carrying = GameState.station_type(id)
	moving_id = id
	cursor = GameState.station_rect(id).get_center()
	floor_.station_sprites[id].modulate.a = 0.3
	Sfx.play("tick", 1.2)

func _cancel_carry() -> void:
	if moving_id != "" and floor_ != null and floor_.station_sprites.has(moving_id):
		floor_.station_sprites[moving_id].modulate.a = 1.0
	carrying = ""
	moving_id = ""

func ghost_pos() -> Vector2:
	var fp := GameState.type_footprint(carrying)
	return (cursor - fp / 2.0).snapped(Vector2(0.25, 0.25))

func place() -> void:
	if carrying == "":
		return
	var pos := ghost_pos()
	if not floor_.candidate_ok(carrying, pos, moving_id):
		flash("Can't place it there")
		Sfx.play("miss", 1.0)
		return
	if moving_id != "":
		GameState.move_station(moving_id, pos)
		flash("Moved")
	else:
		var id := GameState.buy_station(carrying, pos)
		if id == "":
			flash("Couldn't buy that")
			return
		flash("Bought %s" % GameState.type_def(carrying).get("name", carrying))
	Sfx.play("new_entry", 1.3, -6.0)
	carrying = ""
	moving_id = ""
	floor_.refresh_stations()

func expand() -> void:
	var c := GameState.expansion_cost()
	if c < 0:
		flash("Your floor is already at its biggest")
		return
	if GameState.coins < c:
		flash("Need %d Coins to expand" % c)
		Sfx.play("miss", 1.2)
		return
	if GameState.expand_floor():
		Sfx.play("new_entry")
		close()
		floor_.main.go_to("tycoon", "build")
		floor_.main.hud.toast("The agency got bigger!")

func _station_at(g: Vector2) -> String:
	for id in GameState.stations:
		if GameState.station_rect(id).grow(0.1).has_point(g):
			return id
	return ""

# ---------------------------------------------------------------- input

func _screen_to_grid(p: Vector2) -> Vector2:
	var wp := get_viewport().get_canvas_transform().affine_inverse() * p
	return WorldBase.s2g(wp - floor_.global_position)

func _layout() -> void:
	buttons.clear()
	var vs := get_viewport_rect().size
	var bar := Rect2(8, vs.y - 74, vs.x - 16, 66)
	var cw := 92.0
	for i in SHOP.size():
		var t: String = SHOP[i]
		var tt := t
		buttons.append({"rect": Rect2(bar.position.x + 6 + i * (cw + 4), bar.position.y + 6, cw, 54), "kind": "shop", "type": t, "call": func(): start_buy(tt)})
	var rx := bar.end.x - 6
	buttons.append({"rect": Rect2(rx - 62, bar.position.y + 6, 62, 24), "kind": "btn", "label": "Done", "call": close})
	var ec := GameState.expansion_cost()
	buttons.append({"rect": Rect2(rx - 62, bar.position.y + 34, 62, 26), "kind": "btn", "label": "Expand" if ec >= 0 else "Max size", "call": expand})
	if carrying != "":
		buttons.append({"rect": Rect2(vs.x / 2.0 - 70, vs.y - 104, 66, 24), "kind": "btn", "label": "Place", "call": place})
		buttons.append({"rect": Rect2(vs.x / 2.0 + 4, vs.y - 104, 66, 24), "kind": "btn", "label": "Cancel", "call": _cancel_carry})

func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	for b in buttons:
		if (b["rect"] as Rect2).has_point(event.position):
			b["call"].call()
			return
	var g := _screen_to_grid(event.position)
	if carrying != "":
		cursor = g.snapped(Vector2(0.25, 0.25))
	else:
		var id := _station_at(g)
		if id != "":
			pick_up(id)

func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_flash_t += delta
	_layout()
	if _t > 0.15:
		var step := Vector2.ZERO
		if Input.is_action_just_pressed("move_right"): step.x += 0.5
		if Input.is_action_just_pressed("move_left"): step.x -= 0.5
		if Input.is_action_just_pressed("move_up"): step.y -= 0.5
		if Input.is_action_just_pressed("move_down"): step.y += 0.5
		if step != Vector2.ZERO:
			var fs := GameState.floor_size()
			cursor = (cursor + step).clamp(Vector2(0.25, 0.25), fs - Vector2(0.25, 0.25))
		for i in SHOP.size():
			if Input.is_key_pressed(KEY_1 + i) and carrying == "":
				start_buy(SHOP[i])
		if Input.is_action_just_pressed("action"):
			if carrying != "":
				place()
			else:
				var id := _station_at(cursor)
				if id != "":
					pick_up(id)
		if Input.is_action_just_pressed("cancel"):
			if carrying != "":
				_cancel_carry()
			else:
				close()
				return
		if Input.is_action_just_pressed("build"):
			close()
			return
	valid = carrying != "" and floor_.candidate_ok(carrying, ghost_pos(), moving_id)
	if overlay != null:
		overlay.queue_redraw()
	queue_redraw()

# ---------------------------------------------------------------- drawing

func _diamond(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([WorldBase.g2s(r.position), WorldBase.g2s(Vector2(r.end.x, r.position.y)),
		WorldBase.g2s(r.end), WorldBase.g2s(Vector2(r.position.x, r.end.y))])

func _draw_overlay() -> void:
	var fs := GameState.floor_size()
	var gl := Color(1, 1, 1, 0.08)
	for x in range(0, int(fs.x) + 1):
		overlay.draw_line(WorldBase.g2s(Vector2(x, 0)), WorldBase.g2s(Vector2(x, fs.y)), gl, 1.0)
	for y in range(0, int(fs.y) + 1):
		overlay.draw_line(WorldBase.g2s(Vector2(0, y)), WorldBase.g2s(Vector2(fs.x, y)), gl, 1.0)
	for z in GameState.reserved_zones():
		var pts := _diamond(z)
		overlay.draw_colored_polygon(pts, Color(1.0, 0.6, 0.2, 0.12))
	for id in GameState.stations:
		if id == moving_id:
			continue
		var pts := _diamond(GameState.station_rect(id))
		pts.append(pts[0])
		overlay.draw_polyline(pts, Color(1, 1, 1, 0.35), 1.0)
	if carrying == "":
		var cr := Rect2(cursor - Vector2(0.25, 0.25), Vector2(0.5, 0.5))
		var cp := _diamond(cr)
		cp.append(cp[0])
		overlay.draw_polyline(cp, Color(1, 1, 1, 0.8 + 0.2 * sin(_t * 6.0)), 2.0)
		var hov := _station_at(cursor)
		if hov != "":
			var hp := _diamond(GameState.station_rect(hov))
			hp.append(hp[0])
			overlay.draw_polyline(hp, Color("ffd84a"), 2.0)
		return
	var gp := ghost_pos()
	var fp := GameState.type_footprint(carrying)
	var r := Rect2(gp, fp)
	var col := Color(0.3, 1.0, 0.4, 0.3) if valid else Color(1.0, 0.3, 0.3, 0.35)
	overlay.draw_colored_polygon(_diamond(r), col)
	var art: String = GameState.type_def(carrying).get("art", "station_quantum")
	var tex := Art.tex("%s_0" % art)
	var front := WorldBase.g2s(r.end)
	overlay.draw_texture(tex, front - Art.anchor("%s_0" % art), Color(1, 1, 1, 0.65))
	# synergy preview: gold lines to neighbours this spot would pair with
	for id in GameState.stations:
		if id == moving_id:
			continue
		if not r.grow(0.6).intersects(GameState.station_rect(id)):
			continue
		var pair := false
		for syn in GameState.economy.get("synergies", []):
			var other := GameState.station_type(id)
			if (syn["a"] == carrying and syn["b"] == other) or (syn["b"] == carrying and syn["a"] == other):
				pair = true
		var aura := GameState.type_def(carrying).has("aura") or GameState.station_def(id).has("aura")
		if pair or aura:
			var a := WorldBase.g2s(r.get_center())
			var b := WorldBase.g2s(GameState.station_rect(id).get_center())
			overlay.draw_line(a, b, Color("ffd84a") if pair else Color("b48cff"), 2.0)

func _draw() -> void:
	var vs := get_viewport_rect().size
	var bar := Rect2(8, vs.y - 74, vs.x - 16, 66)
	UiDraw.panel(self, bar)
	var hint := ""
	if InputMgr.is_touch():
		hint = "Tap the floor to move it, then Place" if carrying != "" else "Tap a card to buy  ·  tap a station to move it"
	else:
		hint = "Arrows move  ·  %s place  ·  Esc cancel" % InputMgr.action_label() if carrying != "" else "1-4 buy  ·  arrows + %s move a station  ·  Esc/B done" % InputMgr.action_label()
	var top := Rect2(vs.x / 2.0 - 150, vs.y - 136 if carrying != "" else vs.y - 104, 300, 24)
	UiDraw.panel(self, top)
	UiDraw.text(self, top.get_center() + Vector2(0, 4), "BUILD MODE  ·  " + hint, 9, Color("f2e6c8"), true)
	for b in buttons:
		var rr: Rect2 = b["rect"]
		if b["kind"] == "shop":
			var t: String = b["type"]
			var d := GameState.type_def(t)
			var price := GameState.buy_price(t)
			var can := price >= 0 and GameState.coins >= price
			var sel := carrying == t and moving_id == ""
			UiDraw.button(self, rr, "", sel, price >= 0, Color("ffd84a") if can else Color("8a7a60"))
			var tex := Art.tex("%s_0" % d.get("art", "station_quantum"))
			var sc := minf(30.0 / tex.get_height(), 40.0 / tex.get_width())
			var sz := tex.get_size() * sc
			draw_texture_rect(tex, Rect2(Vector2(rr.position.x + 4, rr.position.y + 4 + 30 - sz.y), sz), false)
			UiDraw.text(self, rr.position + Vector2(46, 14), "%d" % (SHOP.find(t) + 1), 8, Color(1, 1, 1, 0.4))
			var nm: String = d.get("name", t)
			UiDraw.text(self, Vector2(rr.position.x + 4, rr.end.y - 13), nm.substr(0, 17), 8, Color("f2e6c8"))
			var pl := "Max owned" if price < 0 else ("Free" if price == 0 else "%d" % price)
			UiDraw.text(self, Vector2(rr.position.x + 4, rr.end.y - 3), pl, 8, Color("f5d77a") if can else Color(1, 1, 1, 0.45))
			UiDraw.text(self, Vector2(rr.end.x - 4 - 18, rr.end.y - 3), "%d/%d" % [GameState.owned_count(t), int(d.get("max_count", 1))], 8, Color(1, 1, 1, 0.5))
		else:
			var lbl: String = b["label"]
			if lbl == "Expand" and GameState.expansion_cost() >= 0:
				lbl = "Expand %d" % GameState.expansion_cost()
			UiDraw.button(self, rr, lbl, false, true, Color("ffd84a"), 9)
	if _flash_t < 1.6:
		var a := clampf(1.6 - _flash_t, 0.0, 1.0)
		UiDraw.text(self, Vector2(vs.x / 2.0, vs.y - 112), _flash, 12, Color(1, 0.95, 0.7, a), true)
