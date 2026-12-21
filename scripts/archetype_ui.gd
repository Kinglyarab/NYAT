extends "res://scripts/modal_ui.gd"
# First visit to the Tycoon Floor: choose what kind of establishment this is.
# Only the Chaos Management Agency is built so far; the others show as coming soon.

signal chosen(arch: String)

const ARCHETYPES := [
	{"id": "chaos_agency", "name": "Chaos Management Agency", "blurb": "Contain cosmic anomalies for paying clients. Machines jam; you fix them.", "open": true, "col": "ff9a4a"},
	{"id": "cafe", "name": "Cozy Storefront / Cafe", "blurb": "Coffee, pastries and a queue out the door.", "open": false, "col": "e8b84a"},
	{"id": "nightclub", "name": "Nightclub & Arcade", "blurb": "DJ booth, bar and cabinets. Runs on Hype.", "open": false, "col": "e04ab0"},
	{"id": "casino", "name": "Cosmic Casino & Resort", "blurb": "House-edge Coins from guests at your tables.", "open": false, "col": "b48cff"},
	{"id": "conservatory", "name": "Botanical Conservatory", "blurb": "Exotic plants, tours and seed sales.", "open": false, "col": "6fe05a"},
]

func layout() -> void:
	var r := panel_rect(500, 250)
	var n := ARCHETYPES.size()
	var gap := 6.0
	var cw := (r.size.x - 24 - gap * (n - 1)) / n
	for i in n:
		var a: Dictionary = ARCHETYPES[i]
		var cr := Rect2(r.position.x + 12 + i * (cw + gap), r.position.y + 44, cw, r.size.y - 86)
		var aid: String = a["id"]
		add_button("arch_" + aid, cr, "", func(): _choose(aid), a["open"], Color(a["col"]))
	add_button("close", Rect2(r.end.x - 34, r.position.y + 6, 26, 22), "X", close)

func _choose(aid: String) -> void:
	Sfx.play("new_entry")
	chosen.emit(aid)
	close()

func draw_panel() -> void:
	var r := panel_rect(500, 250)
	UiDraw.panel(self, r)
	UiDraw.text(self, r.position + Vector2(14, 24), "Choose your business", 16, Color("f5d77a"))
	UiDraw.text(self, r.position + Vector2(14, 38), "You can pivot to another archetype later when you Prestige.", 9, Color(1, 1, 1, 0.6))

func _draw() -> void:
	super._draw()
	for b in buttons:
		var key: String = b["key"]
		if not key.begins_with("arch_"):
			continue
		var a: Dictionary = {}
		for x in ARCHETYPES:
			if "arch_" + x["id"] == key:
				a = x
		var cr: Rect2 = b["rect"]
		var col := Color(a["col"])
		draw_rect(Rect2(cr.position + Vector2(4, 4), Vector2(cr.size.x - 8, 50)), col.darkened(0.6) if a["open"] else Color("2a2030"))
		_icon(a["id"], cr.position + Vector2(cr.size.x / 2.0, 29), col if a["open"] else Color(1, 1, 1, 0.25))
		var words: PackedStringArray = a["name"].split(" ")
		var y := cr.position.y + 70
		var line := ""
		for w in words:
			var test := (line + " " + w).strip_edges()
			if preload("res://scripts/ui_draw.gd").font().get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > cr.size.x - 8:
				UiDraw.text(self, Vector2(cr.get_center().x, y), line, 10, col if a["open"] else Color(1, 1, 1, 0.4), true)
				y += 12
				line = w
			else:
				line = test
		UiDraw.text(self, Vector2(cr.get_center().x, y), line, 10, col if a["open"] else Color(1, 1, 1, 0.4), true)
		_wrap(a["blurb"] if a["open"] else "Coming soon", Vector2(cr.position.x + 5, y + 14), cr.size.x - 10, Color(1, 1, 1, 0.65 if a["open"] else 0.35))

func _wrap(text: String, at: Vector2, w: float, col: Color) -> void:
	var font := preload("res://scripts/ui_draw.gd").font()
	var line := ""
	var y := at.y
	for word in text.split(" "):
		var test := (line + " " + word).strip_edges()
		if font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > w:
			UiDraw.text(self, Vector2(at.x, y), line, 8, col)
			y += 10
			line = word
		else:
			line = test
	UiDraw.text(self, Vector2(at.x, y), line, 8, col)

func _icon(id: String, c: Vector2, col: Color) -> void:
	match id:
		"chaos_agency":
			draw_circle(c, 14, col.darkened(0.3))
			for k in 3:
				draw_arc(c, 6 + k * 4, _t * (1.5 + k) , _t * (1.5 + k) + 4.0, 12, col.lightened(0.3), 2.0)
		"cafe":
			draw_rect(Rect2(c + Vector2(-9, -6), Vector2(16, 14)), col)
			draw_arc(c + Vector2(8, 1), 4, -1.5, 1.5, 8, col, 2.0)
		"nightclub":
			for k in 4:
				draw_rect(Rect2(c + Vector2(-12 + k * 6, 8 - (k % 3 + 1) * 6), Vector2(4, (k % 3 + 1) * 6)), col)
		"casino":
			draw_rect(Rect2(c + Vector2(-9, -9), Vector2(18, 18)), col)
			for p in [Vector2(-4, -4), Vector2(4, 4), Vector2(0, 0)]:
				draw_circle(c + p, 2, Color("241528"))
		_:
			draw_circle(c + Vector2(0, -3), 8, col)
			draw_rect(Rect2(c + Vector2(-1, 3), Vector2(2, 9)), col)
