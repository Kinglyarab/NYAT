extends Node
# Headless flow test. Run: godot --headless --path . res://tools/flow_test.tscn
# Covers: walking onto both piers, rhythm fishing (hits, pulls, new-entry card,
# misses, early taps, giving up), flex chairs, and save/load.
var _failed := false
var main: Node

func _ready() -> void:
	SaveSystem.wipe()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _sec(0.5)
	main.go_to("pond", "portal")
	await _sec(1.0)
	var w = main.world
	var p = main.player

	# --- piers: walk on from the shore
	p.place(Vector2(11.5, 13.9))
	await _hold(["move_right", "move_up"], 2.5)
	_check(p.gpos.y < 11.5 and w.on_pier(p.gpos), "walk from the shore onto the south pier (at %s)" % p.gpos)
	_check(not w.is_water(p.gpos), "still on dry planks")
	p.place(Vector2(19.8, 7.6))
	await _hold(["move_left", "move_up"], 2.0)
	_check(p.gpos.x < 18.0 and w.on_pier(p.gpos), "walk from the shore onto the east pier (at %s)" % p.gpos)

	# step onto the south pier from its side where it sits on land
	p.place(Vector2(10.45, 12.8))
	await _hold(["move_right"], 0.5)
	_check(w.on_pier(p.gpos), "step onto a pier from the side where it meets land (at %s)" % p.gpos)
	# movement stops crisply when you let go
	p.place(Vector2(6.0, 14.0))
	await _hold(["move_right"], 0.6)
	var stop_at: Vector2 = p.gpos
	await _sec(0.25)
	_check(p.gpos.distance_to(stop_at) < 0.12, "no sliding after letting go (%.2f tiles)" % p.gpos.distance_to(stop_at))

	# --- rhythm fishing
	p.place(Vector2(11.5, 9.6))
	p.face("NE")
	await get_tree().process_frame
	_check(main._current_target() is Vector2, "can cast from the end of the pier")
	await _press()
	var f = main.fishing
	_check(f.state != 0, "cast starts fishing")
	while f.state != f.S.RHYTHM:
		await get_tree().process_frame
	print("rhythm tempo=", f.tempo_name)
	var cards := 0
	while f.pulled < 4:
		if f.state == f.S.CARD:
			cards += 1
			await _sec(0.4)
			await _press()
			continue
		await _hit_next(f)
	if f.state == f.S.CARD:
		cards += 1   # the 4th pull was itself a new entry
	_check(GameState.bag.size() == 4, "4 fish pulled into the Tackle Bag (got %d)" % GameState.bag.size())
	_check(cards >= 1, "first pull was a new entry and showed the full card")
	_check(cards == GameState.clog.size(), "full card only for new entries (%d cards, %d entries)" % [cards, GameState.clog.size()])
	# a missed note resets progress toward the next fish but keeps fishing
	while f.state == f.S.CARD:
		await _sec(0.4)
		await _press()
	await _hit_next(f)
	_check(f.progress == 1 or f.state == f.S.CARD, "one hit counts toward the next fish")
	if f.state == f.S.RHYTHM:
		var k: int = f.next_note
		while f.clock < f.note_time(k) + f.WINDOW_GOOD + 0.05:
			await get_tree().process_frame
		_check(f.progress == 0 and f.state == f.S.RHYTHM, "a missed note resets progress, fish still on")
		# early tap
		var k2: int = f.next_note
		while f.clock < f.note_time(k2) - 0.25:
			await get_tree().process_frame
		await _press()
		_check(f.judged.get(k2, "") == "miss", "an early tap is judged a miss")
		# stop playing: the fish drift off after 8 misses in a row
		await _sec(f.interval * 9.0 + 0.5)
		_check(f.state == f.S.IDLE, "fish drift off when you stop hitting notes")
	else:
		f.cancel()

	# --- flex chairs
	p.place(Vector2(9.0, 15.0))
	await get_tree().process_frame
	await _press("sit")
	_check(p.sitting and main.flex_chair != null, "X sits in the equipped chair")
	GameState.equip_chair("royal_crown_throne")
	main._on_chair_equipped("royal_crown_throne")
	await get_tree().process_frame
	_check(p.sitting and main.flex_chair.chair_id == "royal_crown_throne", "equipping while seated swaps the chair")
	GameState.equip_chair("crescent_dream_swing")
	main._on_chair_equipped("crescent_dream_swing")
	await _sec(1.0)
	_check(p.sitting and main.flex_chair.chair_id == "crescent_dream_swing", "Crescent Dream Swing runs its effects")
	await _hold(["move_down"], 0.3)
	await get_tree().process_frame
	_check(not p.sitting and main.flex_chair == null, "moving stands up and removes the chair")
	await _press("sit")
	await _press("sit")
	_check(not p.sitting, "X again stands up")

	# --- travel: pond -> Nexus -> sanctuary through the portals
	p.place(w.spawns["portal"])
	p.face("NE")
	await get_tree().process_frame
	await _press()
	await _sec(1.0)
	_check(GameState.location == "nexus", "pond portal leads to the Nexus")
	var nx = main.world
	_check(main.player.gpos.distance_to(nx.spawns["t1"]) < 0.5, "arrive in front of the Tier 1 portal")
	_check(not GameState.tier_unlocked(2) or GameState.clog_total() >= 9, "Tier 2 stays locked below 9 log entries")
	for id in GameState.ponds["sunlit_park_pond"]["fish"]:
		GameState.clog[id] = 1
	_check(GameState.tier_unlocked(2), "a full Tier 1 log unlocks Tier 2")
	_check(not GameState.tier_unlocked(3), "Tier 3 stays locked below 18 entries")

	# --- Tier 2: Crystal Grotto
	main.player.place(nx.spawns["t2"])
	main.player.face("NE")
	await get_tree().process_frame
	await _press()
	await _sec(1.0)
	_check(GameState.location == "grotto", "the Tier 2 portal opens the Crystal Grotto once unlocked")
	var gw = main.world
	var gp = main.player
	gp.place(Vector2(9.45, 12.6))
	await _hold(["move_right", "move_up"], 2.5)
	_check(gw.on_pier(gp.gpos) and gp.gpos.y < 9.0, "walk out along the south walkway (at %s)" % gp.gpos)
	gp.place(Vector2(16.4, 6.6))
	await _hold(["move_left", "move_up"], 2.5)
	_check(gw.on_pier(gp.gpos) and gp.gpos.x < 13.0, "walk out along the east walkway (at %s)" % gp.gpos)
	gp.place(Vector2(9.45, 8.2))
	gp.face("NE")
	await get_tree().process_frame
	_check(main._current_target() is Vector2, "can cast from the walkway")
	await _press()
	var g2 = main.fishing
	while g2.state != g2.S.RHYTHM:
		await get_tree().process_frame
	_check(g2.holds_chance > 0.0 and g2.doubles_chance > 0.0, "the Grotto uses harder note patterns")
	var saw_hold := false
	var saw_pair := false
	var let_go_tested := false
	var bag0 := GameState.bag.size()
	var guard := 0
	while (not saw_hold or not saw_pair or not let_go_tested or g2.pulled < 3) and guard < 160:
		guard += 1
		if g2.state == g2.S.CARD:
			await _sec(0.4)
			await _press()
			continue
		if g2.state != g2.S.RHYTHM:
			break
		var n: Dictionary = g2.note(g2.next_note)
		if n["kind"] == "hold":
			saw_hold = true
			if not let_go_tested and g2.pulled >= 1:
				# press the head, then let go straight away
				var k: int = g2.next_note
				while g2.clock < n["t"] - 0.02:
					await get_tree().process_frame
				await _press()
				await _sec(0.25)
				_check(g2.judged.get(k, "") == "miss", "letting go of a hold note early is a miss")
				let_go_tested = true
				continue
		if n["pair"]:
			saw_pair = true
		await _hit_next(g2)
	_check(saw_hold and saw_pair, "charts include hold notes and double notes")
	_check(g2.pulled >= 3 and GameState.bag.size() >= bag0 + 3, "full holds and doubles still pull fish (%d pulled)" % g2.pulled)
	var t2_ids: Array = GameState.ponds["crystal_grotto"]["fish"]
	var t2_hit := false
	for id in GameState.bag:
		if id in t2_ids:
			t2_hit = true
	_check(t2_hit, "Grotto catches come from the Tier 2 table")
	g2.cancel()
	await _sec(0.3)
	main.toggle_log()
	await _sec(0.2)
	_check(main.log_ui.pond_id == "crystal_grotto", "the Collection Log opens on the pond you're at")
	await _press("move_left")
	_check(main.log_ui.pond_id == "sunlit_park_pond", "left switches log tabs")
	await _press("cancel")
	await _sec(0.2)
	gp.place(gw.spawns["portal"])
	gp.face("NE")
	await get_tree().process_frame
	await _press()
	await _sec(1.0)
	_check(GameState.location == "nexus", "the Grotto's portal returns to the Nexus")
	nx = main.world

	# --- Sell & Salvage
	main.open_market()
	await _sec(0.2)
	_check(main.market_ui.visible and main.player.frozen, "the stand opens and freezes the player")
	GameState.bag = []
	for i in 5: GameState.bag.append("pond_minnow")
	for i in 30: GameState.bag.append("lily_koi")
	GameState.salvage_day = -1
	var c0 := GameState.coins
	var got := GameState.sell("pond_minnow", 5)
	_check(got == 5 * GameState.sell_value("pond_minnow") and GameState.coins == c0 + got, "selling pays Coins (%d)" % got)
	_check(GameState.salvage("pond_minnow", 1) == 0, "commons have no Crown value")
	var cr0 := GameState.crowns
	var crowns := GameState.salvage("lily_koi", 30)
	_check(crowns == GameState.salvage_cap() and GameState.crowns == cr0 + crowns, "salvage stops at the daily Crown cap (%d)" % crowns)
	_check(GameState.bag_count("lily_koi") == 30 - crowns / GameState.salvage_value("lily_koi"), "unsalvaged items stay in the bag")
	_check(GameState.salvage("lily_koi", 1) == 0 and GameState.salvage_left() == 0, "no more Crowns today")
	await _press("cancel")
	await _sec(0.2)
	_check(not main.market_ui.visible and not main.player.frozen, "Esc closes the stand")

	# --- Nexus home portal -> sanctuary
	main.player.place(nx.spawns["home"])
	main.player.face("NE")
	await get_tree().process_frame
	await _press()
	await _sec(1.0)
	_check(GameState.location == "sanctuary", "home portal leads to the sanctuary")

	# --- the Quantum Synthesizer
	var sid := "quantum_synthesizer"
	var st: Dictionary = GameState.stations[sid]
	st["buffer"] = 0.0
	GameState.station_set_mode(sid, "chill")
	GameState.tick_stations(60.0, true)
	_check(absf(float(st["buffer"]) - 12.0) < 0.5, "Chill makes 12 Coins a minute at level 1 (%.1f)" % st["buffer"])
	GameState.station_set_mode(sid, "overdrive")
	GameState.tick_stations(60.0, true)
	_check(float(st["buffer"]) > 30.0 and float(st["chaos"]) > 30.0, "Overdrive earns more and builds chaos")
	GameState.tick_stations(60.0, false)
	_check(float(st["chaos"]) < 100.0 and not st["jammed"], "chaos pauses while you're away")
	GameState.tick_stations(200.0, true)
	_check(st["jammed"], "too much chaos jams the station")
	var b0 := float(st["buffer"])
	GameState.tick_stations(60.0, true)
	_check(float(st["buffer"]) == b0, "a jammed station makes nothing")
	var c1 := GameState.coins
	main.use_station(sid)
	_check(not st["jammed"] and GameState.coins > c1 and GameState.now_unix() < int(st["smooth_until"]), "the 1-tap fix clears the jam, pays a bonus, starts Smooth Sailing")
	await _sec(0.2)
	var c2 := GameState.coins
	main.use_station(sid)
	await _sec(0.2)
	_check(main.station_ui.visible and GameState.coins > c2 and int(st["buffer"]) == 0, "opening the panel collects the Coins")
	GameState.coins = 10000
	_check(GameState.station_upgrade(sid) and int(st["level"]) == 2, "upgrading raises the level")
	await _press("cancel")
	await _sec(0.2)
	st["buffer"] = 0.0
	st["last_unix"] = GameState.now_unix() - 3600
	var off := GameState.apply_offline(sid)
	_check(off == GameState.station_buffer_cap(sid), "an hour away fills storage up to its cap (%d)" % off)
	# the station via the ACTION button
	main.player.place(Vector2(9.25, 8.9))
	main.player.face("NE")
	await get_tree().process_frame
	var tgt = main._current_target()
	_check(tgt is Dictionary and str(tgt["prompt"].call()).begins_with("Quantum"), "walking up to the station shows its prompt")

	# --- save round-trip
	var n := GameState.clog.size()
	GameState.clog = {}
	GameState.equipped_chair = "rickety_wooden_chair"
	SaveSystem.load_game()
	_check(GameState.clog.size() == n, "save/load keeps the Collection Log")
	_check(GameState.equipped_chair == "crescent_dream_swing", "save/load keeps the equipped chair")
	_check(int(GameState.stations["quantum_synthesizer"]["level"]) == 2, "save/load keeps the station level")
	_check(GameState.salvage_left() == 0, "save/load keeps today's salvage tally")
	if not _failed:
		print("FLOW TEST PASSED")
	get_tree().quit(1 if _failed else 0)

func _hit_next(f) -> void:
	var k: int = f.next_note
	while f.state == f.S.RHYTHM and f.clock < f.note_time(k) - 0.02:
		await get_tree().process_frame
	if f.state != f.S.RHYTHM:
		return
	var n: Dictionary = f.note(k)
	if n["kind"] == "hold":
		await get_tree().process_frame
		Input.action_press("action")
		while f.state == f.S.RHYTHM and f.clock < n["t"] + n["dur"] + 0.02:
			await get_tree().process_frame
		Input.action_release("action")
		await get_tree().process_frame
	else:
		await _press()

func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout
	await get_tree().process_frame

func _hold(actions: Array, s: float) -> void:
	for a in actions:
		Input.action_press(a)
	await _sec(s)
	for a in actions:
		Input.action_release(a)

func _press(action := "action") -> void:
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame

func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok: ", what)
	else:
		print("FAIL: ", what)
		_failed = true
