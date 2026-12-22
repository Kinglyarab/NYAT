extends Node
# Dev tool: quick look at the avatar in each pose. Saves to /tmp/nyat_av.
var main: Node
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/nyat_av")
	SaveSystem.wipe()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _w(2.0)
	main.go_to("nexus", "home")
	await _w(1.6)
	main.player.place(Vector2(8.0, 11.6)); main.player.face("SE")
	await _w(1.6)
	await _shot("nexus")
	Input.action_press("move_right"); await _w(0.45); await _shot("walk_a"); await _w(0.12); await _shot("walk_b")
	Input.action_release("move_right"); await _w(0.4)
	main.go_to("pond", "portal"); await _w(1.6)
	main.player.place(Vector2(11.5, 13.4)); main.player.face("SE"); await _w(1.0)
	for spot in [["rickety_wooden_chair", "SE", 7.0], ["royal_crown_throne", "SW", 9.5], ["crescent_dream_swing", "SE", 9.0], ["rickety_wooden_chair", "NE", 13.0]]:
		main.player.place(Vector2(spot[2], 14.6)); main.player.face(spot[1])
		GameState.equipped_chair = spot[0]
		await _w(0.9)
		main.sit_in_chair()
		await _w(0.6)
		await _shot("sit_%s_%s" % [spot[0].left(5), spot[1]])
		main.player.stand_up()
		await _w(0.3)
	main.player.place(Vector2(16.4, 7.6)); main.player.face("SW"); await _w(0.8)
	main.fishing.start(main.player, main.world, main.player.front_point(2.6))
	await _w(2.6); main.player.cheer = 2.0; await _w(0.1); await _shot("fish")
	main.fishing.cancel()
	main.go_to("tycoon", "portal"); await _w(1.6)
	main.arch_ui.press(0); await _w(0.4)
	main.player.place(Vector2(6.6, 5.6)); main.player.face("SE")
	for i in 4:
		main.world.spawn_client(); await _w(1.1)
	await _w(1.5); await _shot("clients")
	get_tree().quit()
func _w(s: float) -> void: await get_tree().create_timer(s).timeout
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/nyat_av/%s_%d.png" % [n, get_window().size.x]); print("shot ", n)
