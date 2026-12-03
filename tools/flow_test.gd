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

	# --- save round-trip
	var n := GameState.clog.size()
	GameState.clog = {}
	GameState.equipped_chair = "rickety_wooden_chair"
	SaveSystem.load_game()
	_check(GameState.clog.size() == n, "save/load keeps the Collection Log")
	_check(GameState.equipped_chair == "crescent_dream_swing", "save/load keeps the equipped chair")
	if not _failed:
		print("FLOW TEST PASSED")
	get_tree().quit(1 if _failed else 0)

func _hit_next(f) -> void:
	var k: int = f.next_note
	while f.state == f.S.RHYTHM and f.clock < f.note_time(k) - 0.02:
		await get_tree().process_frame
	if f.state == f.S.RHYTHM:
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
