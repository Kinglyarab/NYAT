extends Node
# Dev tool: screenshots of the creator and of characters in the world. Saves to /tmp/nyat_cc.
var main: Node
var tag := ""
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/nyat_cc")
	tag = str(DisplayServer.window_get_size().x)
	SaveSystem.wipe()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _w(0.8)
	var c = main.creator_ui
	var t0 := Time.get_ticks_msec()
	c._apply()
	print("compose ms ", Time.get_ticks_msec() - t0)
	await _shot("body")
	for t in ["face", "hair"]:
		c.pick_tab(t); await _w(0.1); await _shot(t)
	c.pick_tab("body"); c.pick("f"); c.pick_tab("hair"); c.pick("hair_f5"); c.pick_color("c8502c"); await _w(0.1); await _shot("hair_f")
	c.pick_tab("top"); c.pick("top_hoodie"); c.pick_color("e88ca0")
	c.pick_tab("shoes"); c.pick("shoes_sneakers"); c.pick_color("f0ece0")
	c.pick_tab("glasses"); c.pick("glasses_round"); await _w(0.1); await _shot("glasses")
	c.pick_tab("bottom"); c.pick("bottom_cargos"); c._walk = true; await _w(0.3); await _shot("bottom")
	c.pick_tab("hat"); c.pick("hat_wizard"); await _w(0.1); await _shot("hat")
	c.pick_tab("back"); c.pick("back_pack"); await _w(0.1); await _shot("back")
	c._finish(); await _w(0.4); await _shot("world")
	main.sit_in_chair(); await _w(0.5); await _shot("sit")
	main.player.stand_up()
	pass
	main.go_to("tycoon", "portal"); await _w(1.6)
	main.arch_ui.press(0); await _w(0.4)
	main.player.place(Vector2(6.6, 5.6)); main.player.face("SE")
	for i in 5:
		if main.world.has_method("spawn_client"):
			main.world.spawn_client(); await _w(0.9)
	await _shot("clients")
	get_tree().quit()
func _w(s: float) -> void: await get_tree().create_timer(s).timeout
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/nyat_cc/%s_%s.png" % [tag, n])
