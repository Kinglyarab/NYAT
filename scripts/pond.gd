extends "res://scripts/world_base.gd"
# Tier 1 pond: Sunlit Park Pond, a floating park island at golden hour.
# Two piers; face the water and press ACTION to cast.
# The island/pond shapes mirror tools/art/gen_art.py (pond_island) so collision
# matches the art. If you change one, change the other.

var main: Node

var pond_key := "sunlit_park_pond"   # id in data/fishing_drops.json
var pond := [11.5, 7.6, 6.2, 4.3]     # cx, cy, rx, ry (grid)
var pond_n := 3.0                     # superellipse exponent of the pond shape
var piers: Array = []                 # Array of Rect2

func pond_id() -> String:
	return pond_key

func pond_d(g: Vector2) -> float:
	var r := pow(pow(absf((g.x - pond[0]) / pond[2]), pond_n) + pow(absf((g.y - pond[1]) / pond[3]), pond_n), 1.0 / pond_n)
	return (1.0 - r) * pond[3]

func on_pier(g: Vector2) -> bool:
	for p in piers:
		if (p as Rect2).has_point(g):
			return true
	return false

func is_water(g: Vector2) -> bool:
	return pond_d(g) > 0.3 and not on_pier(g)

func in_area(g: Vector2) -> bool:
	var cx := size.x / 2.0
	var cy := size.y / 2.0
	var wob := sin(g.x * 1.3) * 0.25 + sin(g.y * 1.7 + 1.0) * 0.25
	var r := pow(pow(absf((g.x - cx) / (size.x / 2.0 - 0.4)), 4.0) + pow(absf((g.y - cy) / (size.y / 2.0 - 0.4)), 4.0), 0.25)
	return r < 1.0 - wob * 0.03 - 0.05

# Standing on a pier: keep clear of its long edges but allow walking on and off
# at the shore end. The water end is blocked because the next step is water.
func on_pier_deck(g: Vector2) -> bool:
	for p in piers:
		var r := p as Rect2
		var m := 0.18
		var deck := Rect2(r.position + Vector2(m, 0), r.size - Vector2(m * 2, 0)) if r.size.y > r.size.x \
			else Rect2(r.position + Vector2(0, m), r.size - Vector2(0, m * 2))
		if deck.has_point(g):
			return true
	return false

# Pier rules: the deck is always walkable. Over the water, the pier's edge strips
# are not (so you can't stand on thin air at the side). Where a pier sits on land,
# it's just ground: step on and off from any side.
func walkable(g: Vector2) -> bool:
	if on_pier_deck(g):
		return true
	if on_pier(g) and pond_d(g) > 0.3:
		return false
	return super.walkable(g)

func build() -> void:
	bg_name = "bg_dusk"
	set_room("pond", "room_pond")
	var meta := Art.room("pond")
	pond = meta.get("pond", pond)
	for p in meta.get("piers", []):
		piers.append(Rect2(p[0], p[1], p[2], p[3]))
	add_water("water_pond", "pond", "pond", Vector2(pond[0], pond[1]), Vector2(pond[2], pond[3]))

	for t in [[2.6, 3.4, 0], [5.6, 1.8, 1], [9.0, 1.3, 0], [15.5, 1.4, 2], [19.0, 2.8, 0], [20.0, 6.0, 1], [1.4, 8.2, 2], [19.6, 12.4, 0], [6.4, 16.0, 1], [2.6, 11.4, 0]]:
		add_prop("prop_tree_%d" % t[2], Vector2(t[0], t[1]))
	add_prop("prop_bench", Vector2(6.0, 11.4))
	add_prop("prop_bench", Vector2(14.0, 14.6))
	var lamps := []
	for g in [Vector2(10.4, 13.4), Vector2(12.3, 13.4), Vector2(19.2, 6.5), Vector2(19.2, 8.4), Vector2(5.6, 13.0), Vector2(16.0, 3.0)]:
		lamps.append(add_prop("prop_lamp_post", g))
	for g in [Vector2(6.0, 6.4), Vector2(16.6, 10.0), Vector2(8.4, 3.4), Vector2(17.6, 4.6)]:
		add_prop("prop_reeds", g, false)
	add_prop("prop_rock", Vector2(3.6, 6.2))
	add_prop("prop_rock", Vector2(17.6, 15.0))
	for b in [[4.4, 4.6, 0], [7.4, 2.6, 1], [13.0, 1.6, 2], [18.2, 4.0, 0], [20.2, 9.6, 1], [16.4, 13.6, 2], [9.2, 15.6, 0], [3.4, 9.4, 1], [12.6, 15.8, 2]]:
		add_prop("prop_bush_%d" % b[2], Vector2(b[0], b[1]))
	add_prop("prop_signboard", Vector2(9.9, 13.5))

	var portal_g := Vector2(2.7, 12.6)
	var frames := []
	for i in 6:
		frames.append(Art.tex("prop_portal_%d" % i))
	var portal := add_prop("prop_portal_0", portal_g)
	animate(portal, frames, 8.0)
	var pfp := Art.footprint("prop_portal_0")
	add_interactable(Rect2(portal_g + Vector2(0, pfp.y), Vector2(pfp.x, 0.6)), "Return to the Nexus",
		func(): main.go_to("nexus", "t1"))

	spawns["default"] = portal_g + Vector2(pfp.x / 2.0, pfp.y + 0.8)
	spawns["portal"] = spawns["default"]

	# golden hour sliding into dusk: warm-rose ambient, lanterns already lit
	set_ambient(Color(0.8, 0.68, 0.76))
	for l in lamps:
		light_at(l, Color(1.0, 0.78, 0.45), 0.8, 0.75)
	light_at(portal, Color(0.6, 0.45, 1.0), 0.7, 0.7)
	add_light(g2s(Vector2(pond[0], pond[1])), Color(0.45, 0.7, 1.0), 0.45, 2.6, 0.03, 0.1)
	add_motes("firefly", 46)
	add_motes("petal", 14)
