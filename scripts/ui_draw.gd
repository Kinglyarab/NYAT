extends RefCounted
# Shared UI drawing: the "cosy workshop" look.
# Walnut panels with a soft gold inner line and rounded pixel corners, parchment
# buttons you can almost press, a rounded friendly font. Warm, low-contrast, calm.
# Every panel, button and meter in the game is drawn through here, so the whole
# interface restyles from this one file.

const BG := Color("3b2230")        # walnut panel
const BG2 := Color("55303a")       # lighter walnut (rows, hover)
const WOOD := Color("7a4638")      # frame
const WOOD_HI := Color("a8704c")
const TRIM := Color("e8bf6a")      # soft gold
const INK := Color("241528")
const PAPER := Color("f6e9c4")
const PAPER_LIP := Color("d9bf8e")
const PAPER_INK := Color("4a2830")
const CREAM := Color("f8eed6")     # default text on walnut
const MUTED := Color("c8ac9c")

static var _font: Font
static var _font_bold: Font

static func font() -> Font:
	if _font == null:
		_font = load("res://assets/fonts/Fredoka-Medium.woff")
	return _font

static func font_bold() -> Font:
	if _font_bold == null:
		_font_bold = load("res://assets/fonts/Fredoka-SemiBold.woff")
	return _font_bold

# Rectangle with pixel-rounded corners.
static func rrect(ci: CanvasItem, r: Rect2, col: Color, rad := 2) -> void:
	if rad <= 0 or r.size.x < rad * 2 + 1 or r.size.y < rad * 2 + 1:
		ci.draw_rect(r, col)
		return
	ci.draw_rect(Rect2(r.position.x + rad, r.position.y, r.size.x - rad * 2, r.size.y), col)
	ci.draw_rect(Rect2(r.position.x, r.position.y + rad, r.size.x, r.size.y - rad * 2), col)
	if rad >= 2:
		ci.draw_rect(Rect2(r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2), col)

static func panel(ci: CanvasItem, r: Rect2, trim: Color = TRIM) -> void:
	rrect(ci, Rect2(r.position + Vector2(-1, 3), r.size + Vector2(2, 1)), Color(0.08, 0.03, 0.1, 0.4), 3)
	rrect(ci, r.grow(2), INK, 3)
	rrect(ci, r.grow(1), WOOD, 3)
	ci.draw_rect(Rect2(r.position.x + 2, r.position.y - 1, r.size.x - 4, 1), WOOD_HI)
	rrect(ci, r.grow(-1), BG, 2)
	ci.draw_rect(Rect2(r.position.x + 3, r.position.y + 1, r.size.x - 6, 2), BG2)
	# thin stitched gold line just inside the frame
	if r.size.x > 24 and r.size.y > 18:
		var t := Color(trim.r, trim.g, trim.b, 0.55)
		var i := r.grow(-4)
		ci.draw_rect(Rect2(i.position.x + 2, i.position.y, i.size.x - 4, 1), t)
		ci.draw_rect(Rect2(i.position.x + 2, i.end.y - 1, i.size.x - 4, 1), t)
		ci.draw_rect(Rect2(i.position.x, i.position.y + 2, 1, i.size.y - 4), t)
		ci.draw_rect(Rect2(i.end.x - 1, i.position.y + 2, 1, i.size.y - 4), t)

# A sheet of parchment (cards, notes, to-do lists). Text on it should use PAPER_INK.
static func paper(ci: CanvasItem, r: Rect2) -> void:
	rrect(ci, Rect2(r.position + Vector2(0, 3), r.size), Color(0.08, 0.03, 0.1, 0.35), 3)
	rrect(ci, r.grow(1), INK, 3)
	rrect(ci, r, PAPER, 2)
	ci.draw_rect(Rect2(r.position.x + 2, r.end.y - 2, r.size.x - 4, 2), PAPER_LIP)

static func text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, center := false, bold := false) -> void:
	var f := font_bold() if (bold or size >= 14) else font()
	var p := pos
	if center:
		p.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	if col.get_luminance() > 0.45:
		ci.draw_string(f, p + Vector2(0, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.1, 0.04, 0.12, 0.55 * col.a))
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

static func text_w(s: String, size: int) -> float:
	return font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

static func coin(ci: CanvasItem, c: Vector2) -> void:
	ci.draw_circle(c, 6, INK)
	ci.draw_circle(c, 5, Color("e8b84a"))
	ci.draw_circle(c + Vector2(-1, -1), 3, Color("f9df8a"))
	ci.draw_rect(Rect2(c + Vector2(-1, -2), Vector2(2, 4)), Color("b8862a"))

static func crown(ci: CanvasItem, c: Vector2) -> void:
	var pts := PackedVector2Array([c + Vector2(-6, 4), c + Vector2(-6, -3), c + Vector2(-3, 0), c + Vector2(0, -5), c + Vector2(3, 0), c + Vector2(6, -3), c + Vector2(6, 4)])
	ci.draw_colored_polygon(pts, Color("b89cf4"))
	ci.draw_polyline(pts + PackedVector2Array([pts[0]]), INK, 1.0)
	ci.draw_rect(Rect2(c + Vector2(-1, 0), Vector2(2, 2)), Color("ffe08a"))

static func bag(ci: CanvasItem, c: Vector2) -> void:
	rrect(ci, Rect2(c + Vector2(-6, -3), Vector2(12, 9)), INK, 1)
	ci.draw_rect(Rect2(c + Vector2(-5, -2), Vector2(10, 7)), Color("4f9fc4"))
	ci.draw_rect(Rect2(c + Vector2(-5, -2), Vector2(10, 2)), Color("8fd0e0"))
	ci.draw_rect(Rect2(c + Vector2(-3, -6), Vector2(6, 2)), INK)

static func star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, col)

# Parchment button with a lip under it, so it reads as something to press.
static func button(ci: CanvasItem, r: Rect2, label: String, selected := false, enabled := true, accent: Color = TRIM, size := 11) -> void:
	if label == "":
		# a slot: the caller draws its own icon and light text on top
		if selected:
			rrect(ci, r.grow(3), Color(1.0, 0.86, 0.5, 0.9), 4)
		rrect(ci, r.grow(1), INK, 3)
		rrect(ci, r, BG2 if enabled else Color("33202a"), 2)
		ci.draw_rect(Rect2(r.position.x + 2, r.position.y + 1, r.size.x - 4, 1), WOOD if enabled else BG)
		if enabled and accent != TRIM:
			ci.draw_rect(Rect2(r.position.x + 3, r.end.y - 2, r.size.x - 6, 1), accent)
		return
	var face := PAPER if enabled else Color("8f7a80")
	var lip := PAPER_LIP if enabled else Color("6c5860")
	var rr := Rect2(r.position + (Vector2(0, -1) if selected else Vector2.ZERO), r.size)
	if selected:
		rrect(ci, rr.grow(3), Color(1.0, 0.86, 0.5, 0.9), 4)
	rrect(ci, rr.grow(1), INK, 3)
	rrect(ci, rr, lip, 2)
	rrect(ci, Rect2(rr.position, rr.size - Vector2(0, 3)), face, 2)
	if enabled and accent != TRIM:
		ci.draw_rect(Rect2(rr.position.x + 3, rr.end.y - 3, rr.size.x - 6, 2), accent)
	var col := PAPER_INK if enabled else Color(0.18, 0.1, 0.14, 0.6)
	text(ci, Vector2(rr.get_center().x, rr.get_center().y - 1 + size * 0.36), label, size, col, true)

static func meter(ci: CanvasItem, r: Rect2, frac: float, col: Color) -> void:
	rrect(ci, r.grow(1), INK, 2)
	rrect(ci, r, Color("2a1826"), 1)
	var w := r.size.x * clampf(frac, 0.0, 1.0)
	if w >= 2.0:
		rrect(ci, Rect2(r.position, Vector2(w, r.size.y)), col, 1)
		ci.draw_rect(Rect2(r.position.x + 1, r.position.y + 1, w - 2, 1), col.lightened(0.35))

# Little keyboard / controller key cap, for prompts.
static func keycap(ci: CanvasItem, pos: Vector2, label: String, size := 9) -> float:
	var w := maxf(14.0, text_w(label, size) + 8.0)
	var r := Rect2(pos, Vector2(w, 14))
	rrect(ci, r.grow(1), INK, 2)
	rrect(ci, r, PAPER_LIP, 2)
	rrect(ci, Rect2(r.position, r.size - Vector2(0, 2)), PAPER, 2)
	text(ci, Vector2(r.get_center().x, r.position.y + 10), label, size, PAPER_INK, true)
	return w
