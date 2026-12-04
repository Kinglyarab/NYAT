extends "res://scripts/world_base.gd"
# Starter sanctuary (isometric). Brick-and-panel walls with a porthole onto the
# Social Nexus, a cosmic window, neon sign, pendant lamps, the Rickety Wooden Chair
# the Nexus Portal and the portal to your Tycoon Floor. This room is your hangout:
# decor, game furniture and displays (build mode for it comes later).

var main: Node

func build() -> void:
	bg_name = "bg_space"
	set_room("sanctuary", "room_sanctuary")

	add_prop("prop_bookshelf", Vector2(0.05, 1.0))
	add_prop("prop_sofa", Vector2(3.3, 0.05))
	var lamp := add_prop("prop_floor_lamp", Vector2(6.2, 0.25))
	add_prop("prop_table", Vector2(5.55, 5.7))
	add_prop("prop_plant", Vector2(0.1, 9.3))
	add_prop("prop_plant", Vector2(11.3, 0.1))
	add_prop("prop_plant", Vector2(0.15, 3.0))

	var chair_g := Vector2(2.4, 5.6)
	add_prop("prop_chair", chair_g)
	var seat := chair_g + Art.footprint("prop_chair") / 2.0
	add_interactable(Rect2(chair_g - Vector2(0.2, 0.2), Vector2(1.0, 1.0)), "Sit on the Rickety Wooden Chair",
		func(): main.player.sit_on(seat, "SE"))

	var portal_g := Vector2(9.3, 4.6)
	var frames := []
	for i in 6:
		frames.append(Art.tex("prop_portal_%d" % i))
	var portal := add_prop("prop_portal_0", portal_g)
	animate(portal, frames, 8.0)
	var pfp := Art.footprint("prop_portal_0")
	add_interactable(Rect2(portal_g + Vector2(0, pfp.y), Vector2(pfp.x, 0.6)), "Enter the Nexus Portal",
		func(): main.go_to("nexus", "home"))

	# portal to the Tycoon Floor (your business); the sanctuary itself is your hangout
	var biz_g := Vector2(8.6, 7.3)
	var bframes := []
	for i in 6:
		bframes.append(Art.tex("prop_portal_biz_%d" % i))
	var biz := add_prop("prop_portal_biz_0", biz_g, true, "prop_portal_0")
	animate(biz, bframes, 8.0)
	add_interactable(Rect2(biz_g + Vector2(0, pfp.y), Vector2(pfp.x, 0.6)), func() -> String:
		return "Enter your Agency" if GameState.tycoon["archetype"] != "" else "Open your business",
		func(): main.go_to("tycoon", "portal"))
	spawns["agency"] = biz_g + Vector2(pfp.x / 2.0, pfp.y + 0.7)
	light_at(biz, Color(1.0, 0.6, 0.25), 0.9, 0.7)

	var pendants := []
	for g in [Vector2(4.6, 2.8), Vector2(7.6, 6.2), Vector2(2.6, 7.6)]:
		pendants.append(add_hanging("prop_pendant", g))

	spawns["default"] = Vector2(5.0, 3.2)
	spawns["portal"] = portal_g + Vector2(pfp.x / 2.0, pfp.y + 0.7)

	set_ambient(Color(0.5, 0.43, 0.6))
	for p in pendants:
		light_at(p, Color(1.0, 0.78, 0.48), 1.1, 1.0)
	light_at(lamp, Color(1.0, 0.76, 0.45), 1.0, 0.9)
	light_at(portal, Color(0.55, 0.45, 1.0), 1.0, 0.8)
	add_light(g2s(Vector2(0, 7.3)) + Vector2(4, -80), Color(0.7, 0.45, 1.0), 0.6, 0.55)   # cosmic window
	add_light(g2s(Vector2(6.6, 0)) + Vector2(-4, -82), Color(0.7, 0.85, 1.0), 0.6, 0.55)  # porthole
	add_light(g2s(Vector2(0, 3.2)) + Vector2(0, -100), Color(1.0, 0.4, 0.75), 0.6, 0.6)  # neon sign
