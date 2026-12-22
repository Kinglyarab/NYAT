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
	await _creator()
	_scale_check()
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
	# every hit lands fish; a new entry shows a card without stopping the rhythm
	await _hit_next(f)
	_check(f.pulled >= 1 and GameState.bag.size() == f.pulled, "the first hit lands fish straight into the Tackle Bag (%d)" % f.pulled)
	_check(f.new_entries >= 1 and f.state == f.S.RHYTHM, "a new entry is celebrated without pausing the rhythm")
	while f.streak < 8 and f.state == f.S.RHYTHM:
		await _hit_next(f)
	_check(f.flow_mult() == 2, "a streak of 8 builds Flow x2 (streak %d)" % f.streak)
	var before_pull: int = f.pulled
	await _hit_next(f)
	_check(f.pulled - before_pull >= 2, "Flow x2 lands at least 2 fish per hit (+%d)" % (f.pulled - before_pull))
	_check(GameState.bag.size() == f.pulled, "every fish reaches the Tackle Bag (%d)" % GameState.bag.size())
	if f.state == f.S.RHYTHM:
		var k: int = f.next_note
		while f.clock < f.note_time(k) + f.WINDOW_GOOD + 0.05:
			await get_tree().process_frame
		_check(f.flow_mult() == 1 and f.state == f.S.RHYTHM, "a missed note drops Flow a step, fish still on")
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
	# selling a big haul is one pass, and the save stores the bag as counts
	var haul := GameState.bag.size()
	for i in 3000:
		GameState.bag.append("pond_minnow")
	var sell_c0 := GameState.coins
	GameState.sell("pond_minnow", 3000)
	_check(GameState.coins - sell_c0 == 3000 * GameState.sell_value("pond_minnow") and GameState.bag.size() == haul, "selling 3,000 fish at once works")
	SaveSystem.save_game()
	var bag_kept := GameState.bag.size()
	GameState.bag = []
	SaveSystem.load_game()
	_check(GameState.bag.size() == bag_kept, "the Tackle Bag survives save/load as counts (%d)" % bag_kept)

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

	# --- the Tycoon Floor: Chaos Management Agency
	var sw = main.world
	_check(sw.spawns.has("agency"), "the sanctuary has a portal to the Tycoon Floor")
	main.player.place(sw.spawns["agency"])
	main.player.face("NE")
	await get_tree().process_frame
	await _press()
	await _sec(1.2)
	_check(GameState.location == "tycoon", "the amber portal opens the Tycoon Floor")
	_check(main.arch_ui.visible, "first visit asks you to choose a business")
	main.arch_ui.press(0)
	await _sec(0.3)
	_check(GameState.tycoon["archetype"] == "chaos_agency" and GameState.owned_count("reception_desk") == 1 and GameState.owned_count("quantum_synthesizer") == 1, "choosing the agency sets up an Intake Desk and a Quantum Synthesizer")
	var tw = main.world
	_check(tw.station_sprites.size() == 2, "both stations appear on the floor")
	var sid := "quantum_synthesizer_1"
	var desk := "reception_desk_1"
	var st: Dictionary = GameState.stations[sid]
	# passive production and chaos (present = on the Tycoon Floor)
	st["buffer"] = 0.0
	GameState.tick_stations(60.0, true)
	_check(absf(float(st["buffer"]) - 12.0) < 0.5, "Chill makes 12 passive Coins a minute at level 1 (%.1f)" % st["buffer"])
	GameState.station_set_mode(sid, "overdrive")
	GameState.tick_stations(60.0, false)
	_check(float(st["chaos"]) == 0.0, "chaos pauses while you're away")
	GameState.tick_stations(200.0, true)
	_check(st["jammed"], "Overdrive chaos jams the station")
	var c1 := GameState.coins
	main.use_station(sid)
	_check(not st["jammed"] and GameState.coins > c1, "the 1-tap fix clears the jam and pays a bonus")
	GameState.station_set_mode(sid, "chill")
	# clients
	Engine.time_scale = 4.0
	GameState.tycoon["hype"] = 60.0
	var served0 := int(GameState.tycoon["served"])
	var lad_c0 := GameState.coins
	tw.spawn_client()
	var lad_wait := 0.0
	while int(GameState.tycoon["served"]) < served0 + 2 and lad_wait < 40.0:
		await _sec(0.5)
		lad_wait += 0.5
	_check(int(GameState.tycoon["served"]) >= served0 + 2, "a client checks in at the desk and gets served at the machine")
	_check(GameState.coins > lad_c0, "clients pay Coins (%d)" % (GameState.coins - lad_c0))
	_check(float(GameState.tycoon["hype"]) > 60.0, "served clients raise Hype")
	# a jam stalls service
	tw.clear_clients()
	st["jammed"] = true
	var cj = tw.spawn_client()
	cj.state = cj.S.TO_JOB
	cj.job = "quantum"
	lad_wait = 0.0
	while not cj.serving and lad_wait < 20.0:
		await _sec(0.25)
		lad_wait += 0.25
	await _sec(1.0)
	_check(cj.serving and cj.progress == 0.0, "a jammed station can't serve its client")
	var pat: float = cj.patience
	await _sec(1.0)
	_check(cj.patience < pat, "waiting at a jammed station drains patience")
	main.use_station(sid)
	await _sec(1.0)
	_check(cj.progress > 0.0 or cj.state == cj.S.LEAVING, "fixing the jam resumes service")
	# walk-outs cost Hype
	tw.clear_clients()
	var cw = tw.spawn_client()
	cw.patience = 0.5
	var hype0 := float(GameState.tycoon["hype"])
	await _sec(1.0)
	_check(float(GameState.tycoon["hype"]) < hype0 and (not is_instance_valid(cw) or cw.state == cw.S.LEAVING), "a client who runs out of patience walks out and Hype drops")
	Engine.time_scale = 1.0
	tw.clear_clients()

	# --- build mode: buy, place, synergy, invalid spots, move
	GameState.coins = 5000
	main.toggle_build()
	await _sec(0.3)
	_check(main.build_ui.visible and tw.paused_for_build, "B opens build mode and pauses clients")
	_check(not tw.candidate_ok("slime_vat", Vector2(5.4, 0.8)), "can't place on top of another station")
	_check(not tw.candidate_ok("slime_vat", Vector2(0.3, GameState.floor_size().y - 2.0)), "can't block the client door")
	_check(not tw.candidate_ok("slime_vat", Vector2(9.5, 3.0)), "can't place off the floor")
	main.build_ui.start_buy("slime_vat")
	main.build_ui.cursor = Vector2(3.8, 0.4) + GameState.type_footprint("slime_vat") / 2.0
	var fee_before := GameState.client_fee(sid)
	main.build_ui.place()
	await get_tree().process_frame
	var vat := "slime_vat_1"
	_check(GameState.stations.has(vat) and GameState.coins == 5000 - 450, "buying a Slime Vat places it and charges 450")
	var syn_names: Array = GameState.synergies(sid).map(func(x): return x["name"])
	_check("Coolant Loop" in syn_names, "Quantum Synthesizer next to a Slime Vat forms a Coolant Loop")
	_check(GameState.client_fee(sid) > fee_before, "the synergy raises client fees (%d -> %d)" % [fee_before, GameState.client_fee(sid)])
	main.build_ui.pick_up(vat)
	main.build_ui.cursor = Vector2(4.0, 5.0) + GameState.type_footprint("slime_vat") / 2.0
	main.build_ui.place()
	_check(GameState.station_pos(vat).distance_to(Vector2(4.0, 5.0)) < 0.3, "picking up and placing moves a station")
	_check(not ("Coolant Loop" in GameState.synergies(sid).map(func(x): return x["name"])), "moving it away breaks the synergy")
	main.build_ui.start_buy("containment_pylon")
	main.build_ui.cursor = Vector2(5.95, 2.4)
	main.build_ui.place()
	_check(not GameState.stations.has("containment_pylon_1") or tw.layout_ok(), "placements never cut clients off from a station")
	await _press("cancel")
	await _sec(0.3)
	_check(not main.build_ui.visible and not tw.paused_for_build, "Esc leaves build mode")
	# milestones
	GameState.stations[sid]["level"] = 5
	_check(GameState.station_capacity(sid) == 2, "Lv 5 Twin Chambers serves two clients at once")
	GameState.stations[desk]["level"] = 5
	var ss := GameState.service_secs(desk)
	_check(absf(ss - 1.2) < 0.05, "Lv 5 Fast Track halves check-in time (%.2fs)" % ss)
	# expansion
	GameState.coins = 2000
	main.toggle_build()
	await _sec(0.3)
	main.build_ui.expand()
	await _sec(1.5)
	_check(int(GameState.tycoon["floor"]) == 1 and GameState.floor_size() == Vector2(14, 10), "expanding grows the floor to 14x10")
	_check(GameState.location == "tycoon" and main.world.station_sprites.size() == GameState.stations.size(), "stations survive the expansion")
	if main.build_ui.visible:
		main.build_ui.close()
	await _sec(0.3)
	# offline earnings
	var q: Dictionary = GameState.stations[sid]
	q["buffer"] = 0.0
	q["jammed"] = false
	q["last_unix"] = GameState.now_unix() - 3600
	var off := GameState.apply_offline(sid)
	_check(off == GameState.station_buffer_cap(sid), "an hour away fills storage up to its cap (%d)" % off)
	# --- the business ladder: stars, Rush Hour, Imp Intern
	var biz: Dictionary = GameState.tycoon
	biz["stars"] = 0
	biz["served"] = 5
	biz["earned"] = 120
	for id0 in GameState.stations:
		GameState.stations[id0]["level"] = maxi(2, int(GameState.stations[id0]["level"]))
		break
	var star_c0 := GameState.coins
	_check(GameState.check_rank_up() and GameState.stars() == 1, "finishing a star's three goals earns the star")
	_check(GameState.coins - star_c0 == 150 and GameState.unlocked("rush"), "the first star pays 150 Coins and unlocks Rush Hour")
	_check(GameState.current_goals().size() == 3 and not GameState.check_rank_up(), "the next star's goals take over")
	if GameState.location != "tycoon":
		main.go_to("tycoon", "portal")
		await _sec(1.2)
	var rfl = main.world
	biz["rush_ready_at"] = 0
	_check(rfl.start_rush() and rfl.rush_on, "the bell starts a Rush Hour")
	_check(rfl.arrival_secs() < 5.0 and not rfl.start_rush(), "clients arrive much faster during the rush, and it can't be stacked")
	rfl.rush_served = 16
	rfl.rush_earned = 400
	rfl.rush_t = 0.05
	var star_c1 := GameState.coins
	await _sec(0.4)
	_check(not rfl.rush_on and int(biz["rushes"]) == 1 and int(biz["rush_grade"]) >= 3, "the rush ends with a grade (best: %s)" % GameState.GRADES[int(biz["rush_grade"])])
	_check(GameState.coins > star_c1 and GameState.rush_wait() > 0, "a good grade pays a bonus and the bell cools down")
	biz["stars"] = 2
	GameState.coins = 1000
	rfl.hire_helper()
	await _sec(0.8)
	_check(int(biz["helpers"]) == 1 and rfl.helpers.size() == 1 and GameState.coins == 400, "an Imp Intern can be hired for 600 Coins")
	var star_jid: String = GameState.stations.keys()[0]
	for id1 in GameState.stations:
		if GameState.station_def(id1).has("jam"):
			star_jid = id1
	GameState.stations[star_jid]["jammed"] = true
	GameState.stations[star_jid]["jammed_at"] = GameState.now_unix()
	var star_wait := 0.0
	while GameState.stations[star_jid]["jammed"] and star_wait < 14.0:
		await _sec(0.5)
		star_wait += 0.5
	_check(not GameState.stations[star_jid]["jammed"], "the Imp Intern walks over and fixes a jam (%.1fs)" % star_wait)
	main.go_to("sanctuary", "agency")
	await _sec(1.2)
	# save migration from the v1 format (one station keyed by type, no position)
	var v1 := {"version": 1, "stations": {"quantum_synthesizer": {"level": 3, "mode": "chill", "buffer": 5.0, "chaos": 0.0, "jammed": false, "smooth_until": 0, "last_unix": 0}}}
	var v2: Dictionary = SaveSystem._migrate(v1)
	_check(v2["stations"].has("quantum_synthesizer_1") and v2["stations"]["quantum_synthesizer_1"]["type"] == "quantum_synthesizer" and int(v2["stations"]["quantum_synthesizer_1"]["level"]) == 3, "old saves move their station onto the Tycoon Floor")

	# --- save round-trip
	var n := GameState.clog.size()
	GameState.clog = {}
	GameState.equipped_chair = "rickety_wooden_chair"
	SaveSystem.load_game()
	_check(GameState.clog.size() == n, "save/load keeps the Collection Log")
	_check(GameState.equipped_chair == "crescent_dream_swing", "save/load keeps the equipped chair")
	_check(int(GameState.stations["quantum_synthesizer_1"]["level"]) == 5 and GameState.stations.has("slime_vat_1"), "save/load keeps stations, levels and placements")
	_check(int(GameState.tycoon["floor"]) == 1 and GameState.tycoon["archetype"] == "chaos_agency", "save/load keeps the business and floor size")
	_check(GameState.salvage_left() == 0, "save/load keeps today's salvage tally")
	if not _failed:
		print("FLOW TEST PASSED")
	get_tree().quit(1 if _failed else 0)

# Character creator: new players start in it, every item works on both bodies, looks save.
func _creator() -> void:
	var c = main.creator_ui
	_check(c.visible and c.first_time and main.player.frozen, "a new player starts in the character creator")
	await _press("cancel")
	_check(GameState.look_made == false, "backing out doesn't count as finishing")
	if not c.visible:
		main.open_creator()
	for b in ["m", "f"]:
		_check(Looks.items_for("hair", b).size() == 16 and Looks.item(Looks.items_for("hair", b)[0])["home"] == b, "16 haircuts on body %s, its own 8 first" % b)
	for s in ["hat", "top", "bottom", "shoes"]:
		_check(Looks.items_for(s, "m").size() == 4 and Looks.items_for(s, "f").size() == 4, "4 %s for each body" % s)
	var plain := {}
	var bad := []
	for b in ["m", "f"]:
		var l: Dictionary = Looks.default_look()
		l["body"] = b
		for s in Looks.slots():
			l["items"][s["id"]] = ""
		plain[b] = _pixels(Looks.compose(l))
		for s in Looks.slots():
			for id in Looks.items_for(s["id"], b):
				var w: Dictionary = l.duplicate(true)
				w["items"][s["id"]] = id
				if _pixels(Looks.compose(w)) == plain[b]:
					bad.append("%s on %s" % [id, b])
	_check(bad.is_empty(), "every item shows up on both bodies %s" % str(bad))
	c.pick_tab("body"); c.pick("f"); c.pick_color(Looks.cfg["skin"][4])
	_check(c.look["items"]["hair"].begins_with("hair_f"), "switching body switches to that body's haircut")
	c.pick_tab("glasses"); c.pick("glasses_star")
	c.pick_tab("back"); c.pick("back_wings"); c.pick_color("e88ca0")
	c.randomise()
	_check(c.look["body"] == "f", "Surprise me keeps the chosen body")
	c.pick_tab("hat"); c.pick("hat_beanie"); c.pick_color("b43a44")
	await _sec(0.3)
	for i in c.buttons.size():
		if c.buttons[i]["key"] == "done":
			c.press(i)
			break
	await _sec(0.1)
	_check(not c.visible and GameState.look_made and not main.player.frozen, "Start playing closes the creator")
	_check(GameState.look["items"]["hat"] == "hat_beanie", "the player wears the new look")
	var saved := JSON.stringify(GameState.look)
	GameState.look = Looks.default_look()
	SaveSystem.load_game()
	_check(JSON.stringify(GameState.look) == saved and GameState.look_made, "the look survives save and load")
	await _press("wardrobe")
	await _sec(0.2)
	_check(c.visible and not c.first_time, "V reopens it as the Wardrobe")
	c.pick_tab("hat"); c.pick("")
	await _press("cancel")
	await _sec(0.1)
	_check(not c.visible and JSON.stringify(GameState.look) == saved, "Esc in the Wardrobe undoes the changes")
	var junk: Dictionary = Looks.clean({"body": "zz", "skin": "nope", "items": {"hat": "hat_gone", "top": ""}, "colors": 5})
	_check(junk["body"] == "m" and junk["items"]["top"] == "top_tunic" and junk["items"]["hat"] == "", "a damaged look is repaired")

# People and furniture share one scale: seats at the knee, portals taller than a person.
func _scale_check() -> void:
	var tall := 104.0 * Looks.SCALE
	var seat: float = float(Art.meta["sprites"]["prop_chair"]["seat_z"]) / tall
	_check(seat > 0.2 and seat < 0.3, "a chair seat is at knee height (%.2f of a person)" % seat)
	_check(is_equal_approx(main.player.sprite.scale.y, Looks.SCALE), "the player is drawn at the shared character size")
	_check(absf(float(Art.meta["sprites"]["npc_merchant_0"]["scale"]) - Looks.SCALE) < 0.01, "the merchant is the same size as everyone else")

func _pixels(sheet: Dictionary) -> int:
	return hash((sheet["front_idle_0"] as AtlasTexture).atlas.get_image().get_data())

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
