extends "res://scripts/pond.gd"
# Tier 2 pond: Crystal Grotto. A glowing crystal cave with a luminous pool and two
# stone walkways. Basic + Exotic fish up to 1 in 5,000, and harder rhythm patterns
# (double and hold notes, set per pond in data/fishing_drops.json).
# Pond shape and walkways come from meta.json (GROTTO in tools/art/gen_art.py).

func in_area(g: Vector2) -> bool:
	return g.x >= PLAYER_R + 0.15 and g.y >= PLAYER_R + 0.15 and g.x <= size.x - PLAYER_R and g.y <= size.y - PLAYER_R

func build() -> void:
	pond_key = "crystal_grotto"
	bg_name = "bg_cave"
	set_room("grotto", "room_grotto")
	var meta := Art.room("grotto")
	pond = meta.get("pond", pond)
	pond_n = float(meta.get("n", 2.6))
	for p in meta.get("piers", []):
		piers.append(Rect2(p[0], p[1], p[2], p[3]))
	var shimmer := add_overlay("grotto_shimmer_0", "grotto")
	animate(shimmer, [Art.tex("grotto_shimmer_0"), Art.tex("grotto_shimmer_1"), Art.tex("grotto_shimmer_2")], 3.0)

	var glow := {0: Color(0.3, 1.0, 0.9), 1: Color(0.7, 0.55, 1.0), 2: Color(1.0, 0.45, 0.85)}
	for c in [[1.0, 1.6, 0], [3.6, 0.5, 1], [15.6, 0.8, 2], [0.6, 6.0, 2], [16.4, 9.6, 1], [5.0, 13.4, 0], [13.6, 13.4, 1], [0.8, 10.6, 0]]:
		var spr := add_prop("prop_crystal_%d" % c[2], Vector2(c[0], c[1]))
		light_at(spr, glow[c[2]], 0.75, 0.6)
	for g in [Vector2(2.4, 9.2), Vector2(14.8, 3.2), Vector2(6.2, 1.2), Vector2(10.6, 13.6)]:
		add_prop("prop_stalagmite", g)
	for g in [Vector2(5.6, 10.2), Vector2(15.2, 7.8), Vector2(3.6, 4.2), Vector2(12.6, 1.6), Vector2(7.0, 12.6)]:
		var m := add_prop("prop_mushrooms", g, false)
		light_at(m, Color(0.4, 1.0, 0.95), 0.4, 0.35)
	var lamps := []
	for g in [Vector2(8.2, 12.3), Vector2(10.4, 12.3), Vector2(16.2, 5.3), Vector2(16.2, 7.6)]:
		lamps.append(add_prop("prop_crystal_lamp", g))

	var portal_g := Vector2(2.6, 11.8)
	var frames := []
	for i in 6:
		frames.append(Art.tex("prop_portal_t2_%d" % i))
	var portal := add_prop("prop_portal_t2_0", portal_g, true, "prop_portal_0")
	animate(portal, frames, 8.0)
	var pfp := Art.footprint("prop_portal_0")
	add_interactable(Rect2(portal_g + Vector2(0, pfp.y), Vector2(pfp.x, 0.6)), "Return to the Nexus",
		func(): main.go_to("nexus", "t2"))
	spawns["default"] = portal_g + Vector2(pfp.x / 2.0, pfp.y + 0.8)
	spawns["portal"] = spawns["default"]

	set_ambient(Color(0.42, 0.42, 0.6))
	for l in lamps:
		light_at(l, Color(0.4, 1.0, 0.95), 0.9, 0.55)
	light_at(portal, Color(0.5, 0.85, 1.0), 0.8, 0.7)
	# the pool itself glows
	add_light(g2s(Vector2(pond[0], pond[1])), Color(0.3, 0.9, 1.0), 0.9, 1.6)
