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
	var p = main.player
	# station: earning, then jammed in Overdrive
	var sid := "quantum_synthesizer"
	GameState.tick_stations(150.0, true)
	p.place(Vector2(8.2, 9.3))
	p.face("NE")
	await _wait(1.0)
	await _shot("01_station_coins")
	GameState.station_set_mode(sid, "overdrive")
	GameState.tick_stations(200.0, true)
	await _wait(1.2)
	await _shot("02_station_jammed")
	main.use_station(sid)
	await _wait(0.3)
	GameState.coins = 140
	main.use_station(sid)
	await _wait(0.5)
	await _shot("03_station_panel")
	main.station_ui.close()
	# Nexus
	main.go_to("nexus", "home")
	await _wait(1.6)
	p = main.player
	p.place(Vector2(8.6, 6.8))
	await _wait(1.2)
	await _shot("04_nexus_portals")
	p.place(Vector2(12.0, 13.4))
	p.face("NE")
	await _wait(1.2)
	await _shot("05_nexus_stall")
	for id in ["pond_minnow", "pond_minnow", "bluegill", "golden_shiner", "spotted_bass", "lily_koi", "sunbeam_pike", "mystery_sunken_chest", "mud_carp"]:
		GameState.bag.append(id)
		GameState.clog[id] = 1
	main.open_market()
	await _wait(0.4)
	await _shot("06_market")
	main.market_ui.close()
	main.go_to("nexus", "t1")
	await _wait(1.6)
	await _shot("07_nexus_t2_unlocked")
	get_tree().quit()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + name + ".png")
	print("shot ", name)
