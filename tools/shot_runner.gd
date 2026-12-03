extends Node
# Dev tool: drives the game and saves screenshots to /tmp/nyat_shots.
# Run: xvfb-run godot --path . --rendering-driver opengl3 res://tools/shot.tscn

var main: Node
var out := "/tmp/nyat_shots/"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	SaveSystem.wipe()
	for id in GameState.ponds["sunlit_park_pond"]["fish"]:
		GameState.clog[id] = 1
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	main.go_to("grotto", "portal")
	await _wait(1.8)
	var p = main.player
	p.place(Vector2(6.5, 10.5))
	p.face("NE")
	await _wait(1.6)
	await _shot("01_grotto")
	p.place(Vector2(9.45, 8.2))
	p.face("NE")
	await _wait(0.6)
	await _shot("02_grotto_walkway")
	main.touch.fishing_mode = true
	main.fishing.start(p, main.world, p.front_point(2.2))
	var f = main.fishing
	f.holds_chance = 0.3
	f.doubles_chance = 0.3
	while f.state != f.S.RHYTHM:
		await get_tree().process_frame
	# wait until both a hold and a double are on the bar
	var shot_bar := false
	var guard := 0
	while not shot_bar and guard < 600:
		guard += 1
		await get_tree().process_frame
		var has_hold := false
		var has_pair := false
		for k in range(maxi(0, f.next_note - 1), f.next_note + 8):
			var n: Dictionary = f.note(k)
			if n["t"] - f.clock < 1.65 and n["t"] + n["dur"] - f.clock > -0.1:
				has_hold = has_hold or n["kind"] == "hold"
				has_pair = has_pair or n["pair"]
		if has_hold and has_pair:
			await _shot("03_rhythm_hold_double")
			shot_bar = true
	f.cancel("")
	main.fishing_ui.show_catch("prismatic_arowana", true)
	f.state = f.S.CARD
	GameState.clog["prismatic_arowana"] = 1
	await _wait(0.6)
	await _shot("04_exotic_card")
	main.fishing_ui.hide_card()
	f.state = f.S.IDLE
	p.frozen = false
	for id in ["crystal_minnow", "glowfin_tetra", "prism_perch", "lantern_eel", "amethyst_angelfish", "geode_crab", "crystal_geode_chest", "mirror_koi", "aurora_betta"]:
		GameState.clog[id] = 1
	main.toggle_log()
	await _wait(0.4)
	await _shot("05_log_grotto")
	get_tree().quit()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + name + ".png")
	print("shot ", name)
