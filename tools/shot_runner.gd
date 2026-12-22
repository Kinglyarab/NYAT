extends Node
# Dev tool: tours every location and saves screenshots to /tmp/nyat_shots.
# Run: xvfb-run godot --path . --rendering-driver opengl3 res://tools/shot.tscn

var main: Node
var out := "/tmp/nyat_shots/"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	SaveSystem.wipe()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.3)
	main.creator_ui._finish()
	await _wait(2.5)
	main.player.place(Vector2(6.4, 4.4))
	main.player.face("SE")
	await _wait(1.2)
	await _shot("01_sanctuary")
	main.player.place(Vector2(3.4, 3.2))
	main.player.face("NW")
	await _wait(1.2)
	await _shot("02_sanctuary_corner")
	main.player.place(Vector2(2.2, 6.7)); main.player.face("SE")
	await _wait(1.2)
	await _shot("02b_by_chair")
	main.player.sit_on(Vector2(2.7, 5.9), "SE")
	await _wait(1.0)
	await _shot("02c_chair")
	main.player.stand_up()
	main.player.place(Vector2(6.0, 8.4))
	for id in ["rickety_wooden_chair", "royal_crown_throne", "crescent_dream_swing"]:
		GameState.equipped_chair = id
		main.sit_in_chair()
		await _wait(1.2)
		await _shot("02d_" + id)
		main.player.stand_up()
	main.go_to("nexus", "home")
	await _wait(2.0)
	main.player.place(Vector2(8.0, 11.6))
	await _wait(1.4)
	await _shot("03_nexus")
	main.player.place(Vector2(5.4, 5.2))
	main.player.face("NE")
	await _wait(1.4)
	await _shot("04_nexus_portals")
	main.go_to("pond", "portal")
	await _wait(2.0)
	main.player.place(Vector2(11.5, 10.6))
	main.player.face("NE")
	await _wait(1.4)
	await _shot("05_pond")
	main.player.place(Vector2(11.5, 9.6))
	main.player.face("NE")
	await _wait(0.3)
	var f = main.fishing
	f.start(main.player, main.world, Vector2(11.5, 8.0))
	main.touch.fishing_mode = true
	var guard := 0
	while f.state != f.S.RHYTHM and guard < 60:
		guard += 1
		await _wait(0.1)
	await _wait(1.2)
	await _shot("08_fishing_start")
	f.streak = 22
	f.flow_flash = 0.0
	f._pull_fish(6)
	main.fishing_ui.show_catch("lily_koi", true)
	await _wait(0.5)
	await _shot("09_fishing_flow")
	f.cancel()
	await _wait(0.3)
	main.toggle_log()
	await _wait(0.5)
	await _shot("10_collection_log")
	main.log_ui.close()
	main.open_market()
	await _wait(0.5)
	await _shot("11_market")
	main.market_ui.close()
	GameState.clog["sunlit_park_pond"] = {}
	main.go_to("grotto", "portal")
	await _wait(2.0)
	main.player.place(Vector2(9.4, 11.4))
	main.player.face("NE")
	await _wait(1.4)
	await _shot("06_grotto")
	main.go_to("tycoon", "portal")
	await _wait(1.6)
	main.arch_ui.press(0)
	await _wait(0.4)
	GameState.coins = 4000
	var w = main.world
	GameState.buy_station("slime_vat", Vector2(3.8, 0.4))
	GameState.buy_station("containment_pylon", Vector2(7.0, 2.6))
	w.refresh_stations()
	GameState.tycoon["hype"] = 80.0
	main.player.place(Vector2(6.6, 4.6))
	main.player.face("NW")
	Engine.time_scale = 3.0
	for i in 4:
		w.spawn_client()
		await _wait(0.6)
	await _wait(6.0)
	Engine.time_scale = 1.0
	await _wait(0.3)
	await _shot("07_agency")
	GameState.tycoon["stars"] = 1
	GameState.tycoon["rush_ready_at"] = 0
	w.start_rush()
	await _wait(3.5)
	w.combo = 4
	await _shot("12_rush_hour")
	w.rush_t = 0.05
	await _wait(1.0)
	await _shot("13_rush_result")
	main.use_station("quantum_synthesizer_1")
	await _wait(0.5)
	await _shot("14_station_panel")
	main.station_ui.close()
	main.toggle_build()
	await _wait(0.8)
	await _shot("15_build")
	get_tree().quit()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + name + ".png")
	print("shot ", name)
