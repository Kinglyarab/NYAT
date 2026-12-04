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
	await _wait(3.0)
	main.player.place(main.world.spawns["agency"] + Vector2(-0.6, 0.4))
	main.player.face("NE")
	await _wait(0.8)
	await _shot("01_sanctuary_amber_portal")
	main.go_to("tycoon", "portal")
	await _wait(1.6)
	await _shot("02_archetype_pick")
	main.arch_ui.press(0)
	await _wait(0.4)
	GameState.coins = 4000
	var w = main.world
	GameState.buy_station("slime_vat", Vector2(3.8, 0.4))
	GameState.buy_station("containment_pylon", Vector2(7.0, 2.6))
	w.refresh_stations()
	GameState.tycoon["hype"] = 80.0
	main.player.place(Vector2(6.6, 4.2))
	main.player.face("NW")
	Engine.time_scale = 3.0
	for i in 4:
		w.spawn_client()
		await _wait(0.6)
	await _wait(6.0)
	Engine.time_scale = 1.0
	await _wait(0.2)
	await _shot("03_agency_clients")
	GameState.station_set_mode("slime_vat_1", "overdrive")
	GameState.stations["slime_vat_1"]["jammed"] = true
	GameState.stations["slime_vat_1"]["jammed_at"] = GameState.now_unix() - 10
	GameState.stations["reception_desk_1"]["jammed"] = true
	await _wait(1.0)
	await _shot("04_jams")
	GameState.stations["slime_vat_1"]["jammed"] = false
	GameState.stations["reception_desk_1"]["jammed"] = false
	main.use_station("quantum_synthesizer_1")
	await _wait(0.5)
	await _shot("05_station_panel")
	main.station_ui.close()
	main.toggle_build()
	await _wait(0.8)
	main.build_ui.start_buy("quantum_synthesizer")
	main.build_ui.cursor = Vector2(5.4, 4.6)
	await _wait(0.6)
	await _shot("06_build_mode_ghost")
	main.build_ui.cursor = Vector2(5.0, 2.2)
	await _wait(0.4)
	await _shot("07_build_mode_synergy")
	get_tree().quit()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + name + ".png")
	print("shot ", name)
