extends "res://scripts/world_base.gd"
# The Social Nexus: floating stone plaza in the daytime sky. Portals home and to
# each fishing tier, a fountain, and the Sell & Salvage stand.
# Portal positions come from assets/art/meta.json (the floor's blue spokes point at them).
# Tier portals unlock by Collection Log entries (data/fishing_drops.json clog_required).

var main: Node
var center := Vector2(9, 9)
var radius := 8.6
var portal_sprites := {}
var labels: Node2D

# portal key -> location name, for tiers whose pond exists
const POND_SCENES := {"t1": "pond", "t2": "grotto"}

const PORTALS := {
	"home": {"style": "", "title": "Your Sanctuary", "tier": 0},
	"t1": {"style": "_t1", "title": "Tier 1  ·  Sunlit Park Pond", "tier": 1},
	"t2": {"style": "_t2", "title": "Tier 2  ·  Crystal Grotto", "tier": 2},
	"t3": {"style": "_t3", "title": "Tier 3  ·  Celestial Cloud Sea", "tier": 3},
}

func in_area(g: Vector2) -> bool:
	return g.distance_to(center) < radius - 0.45

func build() -> void:
	bg_name = "bg_day"
	set_room("nexus", "room_nexus")
	var meta := Art.room("nexus")
	var c: Array = meta.get("center", [9, 9])
	center = Vector2(c[0], c[1])
	radius = float(meta.get("radius", 8.6))

	var fp := Art.footprint("prop_fountain_0")
	var fountain := add_prop("prop_fountain_0", center - fp / 2.0)
	animate(fountain, [Art.tex("prop_fountain_0"), Art.tex("prop_fountain_1"), Art.tex("prop_fountain_2")], 6.0)

	labels = Node2D.new()
	labels.z_index = 30
	add_child(labels)
	var pfp := Art.footprint("prop_portal_0")
	var pos: Dictionary = meta.get("portals", {})
	for key in PORTALS:
		var info: Dictionary = PORTALS[key]
		var gp: Array = pos.get(key, [2, 2])
		var g := Vector2(gp[0], gp[1])
		var frames := []
		for i in 6:
			frames.append(Art.tex("prop_portal%s_%d" % [info["style"], i]))
		var spr := add_prop("prop_portal%s_0" % info["style"], g, true, "prop_portal_0")
		portal_sprites[key] = spr
		var t: int = info["tier"]
		var open: bool = key == "home" or GameState.tier_unlocked(t)
		if open:
			animate(spr, frames, 8.0)
			var col: Color = {"": Color(0.6, 0.45, 1.0), "_t1": Color(0.5, 1.0, 0.6), "_t2": Color(0.5, 0.85, 1.0), "_t3": Color(1.0, 0.5, 0.85)}[info["style"]]
			light_at(spr, col, 0.7, 0.7)
		else:
			spr.modulate = Color(0.45, 0.42, 0.5)
		var k: String = key
		add_interactable(Rect2(g + Vector2(0, pfp.y), Vector2(pfp.x, 0.7)), _portal_prompt(k), func(): _use_portal(k))
		spawns[key] = g + Vector2(pfp.x / 2.0, pfp.y + 0.8)
		_add_label(spr, info["title"], _portal_status(k), open)

	# Sell & Salvage stand
	var stall_p: Array = meta.get("stall", [12.2, 10.9])
	var mer_p: Array = meta.get("merchant", [13.0, 10.35])
	var merchant := add_prop("npc_merchant", Vector2(mer_p[0], mer_p[1]), false)
	merchant.set_meta("bob", true)
	add_prop("prop_stall", Vector2(stall_p[0], stall_p[1]))
	var sfp := Art.footprint("prop_stall")
	add_block(Rect2(Vector2(mer_p[0], mer_p[1]) - Vector2(0.4, 0.2), Vector2(1.2, 0.9)))
	add_interactable(Rect2(Vector2(stall_p[0], stall_p[1] + sfp.y), Vector2(sfp.x, 0.7)), "Sell & Salvage",
		func(): main.open_market())
	_merchant = merchant

	for g in [Vector2(6.0, 15.8), Vector2(12.2, 15.6), Vector2(2.2, 6.0), Vector2(15.6, 6.2), Vector2(16.0, 12.0)]:
		add_prop("prop_tree_%d" % (int(g.x) % 3), g)
	for g in [Vector2(5.0, 12.8), Vector2(11.0, 6.4), Vector2(6.2, 6.0), Vector2(12.6, 13.2)]:
		var lp := add_prop("prop_lamp_post", g)
		light_at(lp, Color(1.0, 0.8, 0.5), 0.35, 0.45)
	add_prop("prop_bench", Vector2(4.4, 13.8))
	add_prop("prop_bench", Vector2(9.6, 14.6))

	spawns["default"] = spawns.get("home", Vector2(4, 11))
	set_ambient(Color(1.0, 0.98, 0.95))

var _merchant: Sprite2D
var _bt := 0.0

func _process(delta: float) -> void:
	super._process(delta)
	_bt += delta
	if _merchant != null:
		_merchant.offset.y = -Art.anchor("npc_merchant").y + roundf(sin(_bt * 2.0) * 0.6) + (Art.footprint("npc_merchant").x + Art.footprint("npc_merchant").y) * 8.0

func _portal_prompt(key: String) -> Variant:
	return func() -> String:
		match key:
			"home":
				return "Go home to your Sanctuary"
			"t1":
				return "Enter Sunlit Park Pond (Tier 1)"
		var t: int = PORTALS[key]["tier"]
		if GameState.tier_unlocked(t):
			if POND_SCENES.has(key):
				return "Enter %s (Tier %d)" % [GameState.tier(t).get("pond_name", "?"), t]
			return "%s (Tier %d) - opening soon" % [GameState.tier(t).get("pond_name", "?"), t]
		return "Locked: %s" % _portal_status(key)

func _portal_status(key: String) -> String:
	var t: int = PORTALS[key]["tier"]
	if t <= 1:
		return "Open"
	var req = GameState.tier_required(t)
	if req == null:
		return "Unlock requirement TBD"
	if GameState.tier_unlocked(t):
		return "Open" if POND_SCENES.has(key) else "Unlocked  ·  pond opening in a future build"
	return "Needs %d Collection Log entries (%d/%d)" % [int(req), GameState.clog_total(), int(req)]

func _use_portal(key: String) -> void:
	match key:
		"home":
			main.go_to("sanctuary", "portal")
		"t1":
			main.go_to("pond", "portal")
		_:
			var t: int = PORTALS[key]["tier"]
			if GameState.tier_unlocked(t) and POND_SCENES.has(key):
				main.go_to(POND_SCENES[key], "portal")
			elif GameState.tier_unlocked(t):
				main.hud.toast("%s isn't built yet - it's next!" % GameState.tier(t).get("pond_name", "That pond"))
			else:
				main.hud.toast(_portal_status(key))
			Sfx.play("miss", 0.8)

func _add_label(spr: Sprite2D, title: String, status: String, open: bool) -> void:
	var l := Label.new()
	l.text = title + "\n" + status
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", Color("fff6d8") if open else Color("c8c0d0"))
	l.add_theme_color_override("font_outline_color", Color("1e1520"))
	l.add_theme_constant_override("outline_size", 3)
	l.size = Vector2(160, 24)
	var front: Vector2 = spr.position + spr.offset + Vector2(spr.texture.get_width() / 2.0, 0)
	l.position = front + Vector2(-80, -14)
	labels.add_child(l)
