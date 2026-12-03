extends Node
# Dev tool: drives the game and saves screenshots to /tmp/nyat_shots.
# Run: xvfb-run godot --path . --rendering-driver opengl3 res://tools/shot.tscn

var main: Node
var out := "/tmp/nyat_shots/"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	SaveSystem.wipe()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(3.2)
	await _shot("01_sanctuary")
	var p = main.player
	# three chairs side by side: sit, capture, stand
	p.place(Vector2(6.5, 4.2))
	p.face("SE")
	for id in ["rickety_wooden_chair", "royal_crown_throne", "crescent_dream_swing"]:
		GameState.equip_chair(id)
		main.sit_in_chair()
		await _wait(0.9)
		await _shot("02_chair_" + id)
		p.stand_up()
	main.toggle_chairs()
	await _wait(0.3)
	await _shot("03_chair_menu")
	main.chair_ui.close()
	InputMgr._set_mode(InputMgr.Mode.TOUCH)
	await _wait(0.3)
	await _shot("04_touch_buttons")
	InputMgr._set_mode(InputMgr.Mode.KEYBOARD)
	main.go_to("pond", "portal")
	await _wait(1.8)
	p = main.player
	p.place(Vector2(11.5, 9.6))
	p.face("NE")
	await _wait(0.4)
	main.touch.fishing_mode = true
	main.fishing.start(p, main.world, p.front_point(2.2))
	var f = main.fishing
	while f.state != f.S.RHYTHM:
		await get_tree().process_frame
	# play perfectly until a non-new fish shows a preview
	GameState.clog["pond_minnow"] = 1
	GameState.clog["bluegill"] = 1
	GameState.clog["mud_carp"] = 1
	GameState.clog["pumpkinseed"] = 1
	var shots := 0
	while shots < 2:
		if f.state == f.S.CARD:
			await _shot("06_new_entry_card")
			await _wait(0.4)
			f._click = true
			f.ui._click = true
			await _wait(0.1)
			continue
		var k: int = f.next_note
		while f.state == f.S.RHYTHM and f.clock < f.note_time(k):
			await get_tree().process_frame
		if f.state == f.S.RHYTHM:
			Input.action_press("action")
			await get_tree().process_frame
			Input.action_release("action")
			if f.pulled >= 1 and shots == 0 and f.state == f.S.RHYTHM:
				await _wait(0.15)
				await _shot("05_rhythm_bar_preview")
				shots = 1
			elif f.pulled >= 3 and shots == 1:
				shots = 2
	main.fishing.cancel()
	await _wait(0.2)
	main.toggle_log()
	await _wait(0.3)
	await _shot("07_log")
	get_tree().quit()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + name + ".png")
	print("shot ", name)
