extends Node
# Central game state (autoload "GameState").
# Every gameplay change goes through a method here so the same actions can later be
# sent to a server (Phase 2-3). All time goes through now_unix(), which will switch to
# server UTC time in the live game.

signal changed
signal caught(fish_id: String, is_new: bool)

var coins: int = 0
var crowns: int = 0
var clog: Dictionary = {}       # fish_id -> times caught (the Collection Log)
var bag: Array = []             # Tackle Bag: fresh catches not yet banked/sold
var location: String = "sanctuary"
var chairs_owned: Array = []
var look: Dictionary = {}          # the player's appearance, see looks.gd
var look_made := false             # false until the creator has been finished once
var equipped_chair: String = "rickety_wooden_chair"
var chair_db: Dictionary = {}
var created_at: int = 0

var fish_db: Dictionary = {}
var ponds: Dictionary = {}
var tiers: Dictionary = {}
var rarities: Dictionary = {}

var economy: Dictionary = {}
var stations: Dictionary = {}   # station_id -> {level, mode, buffer, chaos, jammed, smooth_until, last_unix}
var salvage_day: int = -1       # UTC day number the salvage tally belongs to
var salvage_today: int = 0      # Crowns salvaged on salvage_day

signal station_changed(id: String)

var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_load_data()
	created_at = now_unix()

func now_unix() -> int:
	# Phase 1 stand-in for server UTC time. Swap this one function for server time later.
	return int(Time.get_unix_time_from_system())

func _load_data() -> void:
	var f := FileAccess.open("res://data/fishing_drops.json", FileAccess.READ)
	if f == null:
		push_error("Missing data/fishing_drops.json")
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_error("fishing_drops.json did not parse")
		return
	fish_db = data.get("fish", {})
	ponds = data.get("ponds", {})
	tiers = data.get("tiers", {})
	rarities = data.get("rarities", {})
	var ef := FileAccess.open("res://data/economy.json", FileAccess.READ)
	if ef != null:
		var ed = JSON.parse_string(ef.get_as_text())
		if typeof(ed) == TYPE_DICTIONARY:
			economy = ed
	var cf := FileAccess.open("res://data/chairs.json", FileAccess.READ)
	if cf != null:
		var cd = JSON.parse_string(cf.get_as_text())
		if typeof(cd) == TYPE_DICTIONARY:
			chair_db = cd.get("chairs", {})
			chairs_owned = cd.get("starter_owned", []).duplicate()

func fish(id: String) -> Dictionary:
	return fish_db.get(id, {})

func rarity_color_of(rarity: String) -> Color:
	return Color(rarities.get(rarity, {}).get("color", "#ffffff"))

func rarity_label_of(rarity: String) -> String:
	return rarities.get(rarity, {}).get("label", rarity)

func chair(id: String) -> Dictionary:
	return chair_db.get(id, {})

func equip_chair(id: String) -> void:
	if id in chairs_owned:
		equipped_chair = id
		changed.emit()
		SaveSystem.save_game()

func rarity_color(id: String) -> Color:
	var r: String = fish(id).get("rarity", "common")
	return Color(rarities.get(r, {}).get("color", "#ffffff"))

func rarity_label(id: String) -> String:
	var r: String = fish(id).get("rarity", "common")
	return rarities.get(r, {}).get("label", r)

func odds_text(id: String) -> String:
	var f := fish(id)
	if f.has("one_in"):
		return "1 in %d" % int(f["one_in"])
	return ""

# "Rare · 1 in 120", or just "Common" when there are no listed odds
func rarity_line(id: String) -> String:
	var o := odds_text(id)
	return rarity_label(id) if o == "" else "%s  ·  %s" % [rarity_label(id), o]

# Rolls one catch. Rarest entries roll first ("1 in N" each); if none hit,
# a common is picked by weight.
func roll_fish(pond_id: String) -> String:
	var ids: Array = ponds.get(pond_id, {}).get("fish", [])
	var rares: Array = []
	var commons: Array = []
	for id in ids:
		if fish(id).has("one_in"):
			rares.append(id)
		else:
			commons.append(id)
	rares.sort_custom(func(a, b): return int(fish(a)["one_in"]) > int(fish(b)["one_in"]))
	for id in rares:
		if _rng.randf() * float(fish(id)["one_in"]) < 1.0:
			return id
	var total := 0.0
	for id in commons:
		total += float(fish(id).get("weight", 1))
	var pick := _rng.randf() * total
	for id in commons:
		pick -= float(fish(id).get("weight", 1))
		if pick <= 0.0:
			return id
	return commons.back() if not commons.is_empty() else ""

func record_catch(id: String) -> bool:
	var is_new := not clog.has(id)
	clog[id] = int(clog.get(id, 0)) + 1
	bag.append(id)
	caught.emit(id, is_new)
	changed.emit()
	# fishing lands many fish a second: save new entries at once, the rest in batches
	if is_new:
		SaveSystem.save_game()
	else:
		_save_dirty = true
	return is_new

var _save_dirty := false
var _save_t := 0.0

func _process(delta: float) -> void:
	_save_t += delta
	if _save_dirty and _save_t >= 4.0:
		flush_save()

func flush_save() -> void:
	if _save_dirty:
		_save_dirty = false
		_save_t = 0.0
		SaveSystem.save_game()

func clog_total() -> int:
	return clog.size()

func clog_count_for_pond(pond_id: String) -> int:
	var n := 0
	for id in ponds.get(pond_id, {}).get("fish", []):
		if clog.has(id):
			n += 1
	return n

func set_location(loc: String) -> void:
	location = loc
	SaveSystem.save_game()

# ------------------------------------------------------------------ tiers

func tier(n: int) -> Dictionary:
	return tiers.get(str(n), {})

func tier_required(n: int) -> Variant:
	return tier(n).get("clog_required", null)

func tier_unlocked(n: int) -> bool:
	var req = tier_required(n)
	return req != null and clog_total() >= int(req)

# ------------------------------------------------------------------ selling & salvage

func _rarity(id: String) -> String:
	return fish(id).get("rarity", "common")

func sell_value(id: String) -> int:
	var o: Dictionary = economy.get("item_overrides", {}).get(id, {})
	if o.has("sell"):
		return int(o["sell"])
	return int(economy.get("sell_coins", {}).get(_rarity(id), 1))

func salvage_value(id: String) -> int:
	var o: Dictionary = economy.get("item_overrides", {}).get(id, {})
	if o.has("salvage"):
		return int(o["salvage"])
	return int(economy.get("salvage_crowns", {}).get(_rarity(id), 0))

func utc_day() -> int:
	return int(floor(now_unix() / 86400.0))

func salvage_cap() -> int:
	return int(economy.get("salvage_daily_cap", 40))

func salvage_left() -> int:
	if salvage_day != utc_day():
		return salvage_cap()
	return maxi(0, salvage_cap() - salvage_today)

func seconds_to_reset() -> int:
	return (utc_day() + 1) * 86400 - now_unix()

func bag_count(id: String) -> int:
	return bag.count(id)

# Removes up to n of an item from the bag in one pass. Returns how many were removed.
func _take_from_bag(id: String, n: int) -> int:
	if n <= 0:
		return 0
	var left := n
	var out: Array = []
	for b in bag:
		if left > 0 and b == id:
			left -= 1
		else:
			out.append(b)
	bag = out
	return n - left

func bag_kinds() -> Array:
	var out: Array = []
	for id in bag:
		if not (id in out):
			out.append(id)
	out.sort_custom(func(a, b): return sell_value(a) > sell_value(b))
	return out

# Sells up to n of an item for Coins. Returns Coins earned.
func sell(id: String, n: int) -> int:
	var sold := _take_from_bag(id, n)
	var earned := sold * sell_value(id)
	coins += earned
	if sold > 0:
		changed.emit()
		SaveSystem.save_game()
	return earned

# Salvages up to n of an item for Crowns, stopping at the daily cap.
# This is the ONLY place Crowns are created. Returns Crowns earned.
func salvage(id: String, n: int) -> int:
	var v := salvage_value(id)
	if v <= 0:
		return 0
	if salvage_day != utc_day():
		salvage_day = utc_day()
		salvage_today = 0
	var done := _take_from_bag(id, mini(n, salvage_left() / v))
	salvage_today += done * v
	var earned := done * v
	crowns += earned
	if done > 0:
		changed.emit()
		SaveSystem.save_game()
	return earned

func sell_all_rarity(rarity: String) -> int:
	var earned := 0
	for id in bag_kinds():
		if _rarity(id) == rarity:
			earned += sell(id, bag_count(id))
	return earned

# ------------------------------------------------------------------ tycoon / stations
# The player owns station INSTANCES (id -> state) of station TYPES (economy.json).
# Instances live on the Tycoon Floor grid at `pos` (back corner, grid units).
# Overdrive and chaos only run while the player is on the Tycoon Floor ("present");
# away, stations earn their passive Coins at the Chill rate with no chaos.

var tycoon: Dictionary = {"archetype": "", "floor": 0, "hype": 20.0, "served": 0, "stars": 0, "earned": 0,
	"fixed": 0, "rushes": 0, "rush_grade": 0, "rush_ready_at": 0, "helpers": 0}
signal tycoon_changed

func _new_station(type := "quantum_synthesizer", pos := Vector2.ZERO) -> Dictionary:
	return {"type": type, "pos": [pos.x, pos.y], "level": 1, "mode": "chill", "buffer": 0.0, "chaos": 0.0,
		"jammed": false, "jammed_at": 0, "smooth_until": 0, "last_unix": now_unix()}

func type_def(type: String) -> Dictionary:
	return economy.get("stations", {}).get(type, {})

func station_type(id: String) -> String:
	return stations[id].get("type", "")

func station_def(id: String) -> Dictionary:
	return type_def(station_type(id))

func station_pos(id: String) -> Vector2:
	var p: Array = stations[id]["pos"]
	return Vector2(float(p[0]), float(p[1]))

func type_footprint(type: String) -> Vector2:
	return Art.footprint("%s_0" % type_def(type).get("art", "station_quantum"))

func station_rect(id: String) -> Rect2:
	return Rect2(station_pos(id), type_footprint(station_type(id)))

func has_milestone(id: String, mid: String) -> bool:
	var ms: Dictionary = station_def(id).get("milestones", {})
	for lvl in ms:
		if ms[lvl].get("id", "") == mid and int(stations[id]["level"]) >= int(lvl):
			return true
	return false

func neighbours(id: String) -> Array:
	var r := station_rect(id).grow(0.6)
	var out: Array = []
	for other in stations:
		if other != id and r.intersects(station_rect(other)):
			out.append(other)
	return out

# Active adjacency bonuses for an instance: [{name, text}]
func synergies(id: String) -> Array:
	var out: Array = []
	var t := station_type(id)
	var nb := neighbours(id)
	for syn in economy.get("synergies", []):
		var partner := ""
		if syn["a"] == t:
			partner = syn["b"]
		elif syn["b"] == t:
			partner = syn["a"]
		if partner == "":
			continue
		for o in nb:
			if station_type(o) == partner:
				out.append({"name": syn["name"], "text": syn.get("text", ""), "fee_bonus": float(syn.get("fee_bonus", 0.0))})
				break
	for o in nb:
		var aura: Dictionary = station_def(o).get("aura", {})
		if aura.has("chaos_mult") and station_def(id).get("role", "") != "support":
			out.append({"name": "Containment Field", "text": "chaos builds slower", "chaos_mult": float(aura["chaos_mult"])})
			break
	return out

func _level_mult(id: String) -> float:
	return 1.0 + float(station_def(id).get("per_level_bonus", 0.5)) * (int(stations[id]["level"]) - 1)

func station_rate(id: String, present := true) -> float:
	# passive Coins per minute right now
	var d := station_def(id)
	var st: Dictionary = stations[id]
	if st["jammed"]:
		return 0.0
	var rate: float = float(d.get("coins_per_min", 0)) * _level_mult(id)
	if present and st["mode"] == "overdrive":
		rate *= 1.0 + float(d.get("overdrive_bonus", 0.5))
	if present and now_unix() < int(st["smooth_until"]):
		rate *= 1.0 + float(d.get("smooth_sailing_bonus", 0.25))
	return rate

func station_buffer_cap(id: String) -> int:
	var d := station_def(id)
	var base: float = float(d.get("coins_per_min", 0)) * _level_mult(id)
	var cap := int(base * float(d.get("buffer_minutes", 30)))
	if has_milestone(id, "deep_vat"):
		cap *= 2
	return cap

# What a client pays this station for one job (before VIP).
func client_fee(id: String) -> int:
	var d := station_def(id)
	var base: float = float(d.get("client_fee", d.get("intake_fee", 0)))
	var m := _level_mult(id)
	for syn in synergies(id):
		m *= 1.0 + float(syn.get("fee_bonus", 0.0))
	if has_milestone(id, "slime_siphon"):
		m *= 1.5
	if now_unix() < int(stations[id]["smooth_until"]):
		m *= 1.0 + float(d.get("smooth_sailing_bonus", 0.25))
	return maxi(1, int(round(base * m)))

func service_secs(id: String) -> float:
	var d := station_def(id)
	var t: float = float(d.get("service_secs", 4.0))
	if stations[id]["mode"] == "overdrive":
		t /= float(d.get("overdrive_speed", 1.5))
	if has_milestone(id, "fast_track"):
		t /= 2.0
	return t

func station_capacity(id: String) -> int:
	return 2 if has_milestone(id, "twin_chambers") else 1

func chaos_mult(id: String) -> float:
	var m := 1.0
	for syn in synergies(id):
		if syn.has("chaos_mult"):
			m *= float(syn["chaos_mult"])
	return maxf(0.3, m)

func station_upgrade_cost(id: String) -> int:
	var lvl := int(stations[id]["level"])
	if lvl >= int(station_def(id).get("max_level", 10)):
		return -1
	return int(station_def(id).get("upgrade_cost_base", 60)) * lvl * lvl

func tick_stations(dt: float, present: bool) -> void:
	for id in stations:
		var st: Dictionary = stations[id]
		var d := station_def(id)
		var before := int(st["buffer"])
		st["buffer"] = minf(float(station_buffer_cap(id)), float(st["buffer"]) + station_rate(id, present) / 60.0 * dt)
		if present and st["mode"] == "overdrive" and not st["jammed"] and d.has("jam"):
			st["chaos"] = float(st["chaos"]) + float(d.get("chaos_per_min_overdrive", 30)) * chaos_mult(id) / 60.0 * dt
			if st["chaos"] >= 100.0:
				st["chaos"] = 100.0
				st["jammed"] = true
				st["jammed_at"] = now_unix()
				station_changed.emit(id)
		if st["jammed"] and has_milestone(id, "self_stabilizing") and now_unix() - int(st["jammed_at"]) >= 45:
			st["jammed"] = false
			st["chaos"] = 0.0
			station_changed.emit(id)
		st["last_unix"] = now_unix()
		if int(st["buffer"]) != before:
			station_changed.emit(id)

func apply_offline(id: String) -> int:
	var st: Dictionary = stations[id]
	var away := clampi(now_unix() - int(st.get("last_unix", now_unix())), 0, int(float(station_def(id).get("offline_cap_hours", 8)) * 3600.0))
	var before := float(st["buffer"])
	if not st["jammed"]:
		var chill := float(station_def(id).get("coins_per_min", 0)) * _level_mult(id)
		st["buffer"] = minf(float(station_buffer_cap(id)), before + chill / 60.0 * away)
	st["last_unix"] = now_unix()
	return int(float(st["buffer"]) - before)

func station_collect(id: String) -> int:
	var st: Dictionary = stations[id]
	var n := int(st["buffer"])
	if n <= 0:
		return 0
	st["buffer"] = float(st["buffer"]) - n
	coins += n
	changed.emit()
	station_changed.emit(id)
	SaveSystem.save_game()
	return n

func station_set_mode(id: String, mode: String) -> void:
	stations[id]["mode"] = mode
	station_changed.emit(id)
	SaveSystem.save_game()

func station_fix(id: String) -> int:
	var st: Dictionary = stations[id]
	if not st["jammed"]:
		return 0
	var d := station_def(id)
	st["jammed"] = false
	st["chaos"] = 0.0
	tycoon["fixed"] = int(tycoon.get("fixed", 0)) + 1
	var base: float = maxf(float(d.get("coins_per_min", 0)), 6.0) * _level_mult(id)
	var bonus := int(base * float(d.get("fix_bonus_minutes", 3)))
	coins += bonus
	st["smooth_until"] = now_unix() + int(float(d.get("smooth_sailing_minutes", 2)) * 60.0)
	changed.emit()
	station_changed.emit(id)
	SaveSystem.save_game()
	return bonus

func station_upgrade(id: String) -> bool:
	var cost := station_upgrade_cost(id)
	if cost < 0 or coins < cost:
		return false
	coins -= cost
	stations[id]["level"] = int(stations[id]["level"]) + 1
	changed.emit()
	station_changed.emit(id)
	SaveSystem.save_game()
	return true

# ---- owning and placing

func owned_count(type: String) -> int:
	var n := 0
	for id in stations:
		if station_type(id) == type:
			n += 1
	return n

func buy_price(type: String) -> int:
	var d := type_def(type)
	var n := owned_count(type)
	if n >= int(d.get("max_count", 1)):
		return -1
	return int(d.get("price", 100)) * (n + 1) if n > 0 or type != "reception_desk" else 0

func floor_size() -> Vector2:
	var sizes: Array = economy.get("tycoon", {}).get("floor_sizes", [[10, 8]])
	var s: Array = sizes[clampi(int(tycoon["floor"]), 0, sizes.size() - 1)]
	return Vector2(s[0], s[1])

func expansion_cost() -> int:
	var costs: Array = economy.get("tycoon", {}).get("expansion_costs", [0])
	var nxt := int(tycoon["floor"]) + 1
	return int(costs[nxt]) if nxt < costs.size() else -1

func expand_floor() -> bool:
	var c := expansion_cost()
	if c < 0 or coins < c:
		return false
	coins -= c
	tycoon["floor"] = int(tycoon["floor"]) + 1
	changed.emit()
	tycoon_changed.emit()
	SaveSystem.save_game()
	return true

# Grid rule only (inside the floor, no overlap, door kept clear). The Tycoon Floor
# also checks that every client spot stays reachable before accepting a placement.
func can_place(type: String, pos: Vector2, ignore_id := "") -> bool:
	var r := Rect2(pos, type_footprint(type))
	var fs := floor_size()
	if r.position.x < 0.15 or r.position.y < 0.15 or r.end.x > fs.x - 0.15 or r.end.y > fs.y - 0.15:
		return false
	for z in reserved_zones():
		if r.intersects(z):
			return false
	for id in stations:
		if id != ignore_id and r.intersects(station_rect(id).grow(0.05)):
			return false
	return true

# Where clients come in, and the player's portal home. Kept clear of stations.
func door_point() -> Vector2:
	return Vector2(0.35, floor_size().y - 1.5)

func portal_back_corner() -> Vector2:
	return Vector2(floor_size().x - 2.0, 0.1)

func reserved_zones() -> Array:
	var fs := floor_size()
	return [Rect2(0, fs.y - 2.4, 1.7, 2.2), Rect2(fs.x - 2.3, 0, 2.3, 1.7)]

func _next_id(type: String) -> String:
	var n := 1
	while stations.has("%s_%d" % [type, n]):
		n += 1
	return "%s_%d" % [type, n]

func buy_station(type: String, pos: Vector2) -> String:
	var price := buy_price(type)
	if price < 0 or coins < price or not can_place(type, pos):
		return ""
	coins -= price
	var id := _next_id(type)
	stations[id] = _new_station(type, pos)
	changed.emit()
	tycoon_changed.emit()
	SaveSystem.save_game()
	return id

func move_station(id: String, pos: Vector2) -> bool:
	if not can_place(station_type(id), pos, id):
		return false
	stations[id]["pos"] = [pos.x, pos.y]
	tycoon_changed.emit()
	SaveSystem.save_game()
	return true

func choose_archetype(arch: String) -> void:
	tycoon["archetype"] = arch
	var starter: Dictionary = economy.get("tycoon", {}).get("starter", {})
	for type in starter:
		if owned_count(type) == 0:
			var p: Array = starter[type]
			stations[_next_id(type)] = _new_station(type, Vector2(p[0], p[1]))
	tycoon_changed.emit()
	changed.emit()
	SaveSystem.save_game()

# ---- clients and Hype

func add_hype(d: float) -> void:
	tycoon["hype"] = clampf(float(tycoon["hype"]) + d, 0.0, 100.0)
	tycoon_changed.emit()

# finished_job: true when a client's whole visit is done (counts as "served").
func client_paid(station_id: String, amount: int, finished_job := false) -> void:
	coins += amount
	tycoon["earned"] = int(tycoon.get("earned", 0)) + amount
	if finished_job:
		tycoon["served"] = int(tycoon.get("served", 0)) + 1
	changed.emit()
	station_changed.emit(station_id)

# ---- the business ladder: stars, goals, Rush Hour, helpers
# Each star has three goals (economy.json -> tycoon.ranks). Finishing all three pays
# a reward and unlocks the next toy: Rush Hour, Imp Interns, VIP clients...

signal rank_up(def: Dictionary)
const GRADES := ["", "C", "B", "A", "S"]

func stars() -> int:
	return int(tycoon.get("stars", 0))

func ranks() -> Array:
	return economy.get("tycoon", {}).get("ranks", [])

func unlocked(feature: String) -> bool:
	var rs := ranks()
	for i in mini(stars(), rs.size()):
		if rs[i].get("unlock", "") == feature:
			return true
	return false

func goal_value(key: String) -> float:
	match key:
		"served": return float(tycoon.get("served", 0))
		"earned": return float(tycoon.get("earned", 0))
		"fixed": return float(tycoon.get("fixed", 0))
		"hype": return float(tycoon.get("hype", 0))
		"stations": return float(stations.size())
		"floor": return float(tycoon.get("floor", 0))
		"rushes": return float(tycoon.get("rushes", 0))
		"rush_grade": return float(tycoon.get("rush_grade", 0))
		"helpers": return float(tycoon.get("helpers", 0))
		"max_level":
			var m := 0
			for id in stations:
				m = maxi(m, int(stations[id]["level"]))
			return float(m)
		"synergies":
			for id in stations:
				if not synergies(id).is_empty():
					return 1.0
			return 0.0
	return 0.0

# Goals of the star being worked on: [{text, value, target, done}], or [] at the top.
func current_goals() -> Array:
	var rs := ranks()
	if stars() >= rs.size():
		return []
	var out: Array = []
	for g in rs[stars()].get("goals", []):
		var v := goal_value(g["key"])
		out.append({"text": g["text"], "value": minf(v, float(g["target"])), "target": float(g["target"]), "done": v >= float(g["target"])})
	return out

func check_rank_up() -> bool:
	var gs := current_goals()
	if gs.is_empty() or tycoon.get("archetype", "") == "":
		return false
	for g in gs:
		if not g["done"]:
			return false
	var def: Dictionary = ranks()[stars()]
	tycoon["stars"] = stars() + 1
	coins += int(def.get("reward", 0))
	rank_up.emit(def)
	tycoon_changed.emit()
	changed.emit()
	SaveSystem.save_game()
	return true

func rush_cfg() -> Dictionary:
	return economy.get("tycoon", {}).get("rush", {})

func rush_wait() -> int:
	return maxi(0, int(tycoon.get("rush_ready_at", 0)) - now_unix())

func rush_grade_for(served: int, walkouts: int) -> String:
	var score := served - walkouts * 2
	var g: Dictionary = rush_cfg().get("grades", {})
	var add := int(rush_cfg().get("grade_per_floor", 3)) * int(tycoon.get("floor", 0))
	for k in ["S", "A", "B"]:
		if score >= int(g.get(k, 99)) + add:
			return k
	return "C"

# Records a finished Rush Hour. Returns {grade, bonus}.
func finish_rush(served: int, walkouts: int, earned: int) -> Dictionary:
	var grade := rush_grade_for(served, walkouts)
	var bonus := int(round(earned * float(rush_cfg().get("bonus", {}).get(grade, 0.0))))
	coins += bonus
	tycoon["rushes"] = int(tycoon.get("rushes", 0)) + 1
	tycoon["rush_grade"] = maxi(int(tycoon.get("rush_grade", 0)), GRADES.find(grade))
	tycoon["rush_ready_at"] = now_unix() + int(rush_cfg().get("cooldown_secs", 120))
	add_hype(float(rush_cfg().get("hype", {}).get(grade, 0)))
	changed.emit()
	SaveSystem.save_game()
	return {"grade": grade, "bonus": bonus}

func helper_slots() -> int:
	return (1 if unlocked("helper") else 0) + (1 if unlocked("helper2") else 0)

func helper_price() -> int:
	var arr: Array = economy.get("tycoon", {}).get("helper", {}).get("price", [600])
	return int(arr[mini(int(tycoon.get("helpers", 0)), arr.size() - 1)])

func can_hire_helper() -> bool:
	return int(tycoon.get("helpers", 0)) < helper_slots() and coins >= helper_price()

func hire_helper() -> bool:
	if not can_hire_helper():
		return false
	coins -= helper_price()
	tycoon["helpers"] = int(tycoon.get("helpers", 0)) + 1
	tycoon_changed.emit()
	changed.emit()
	SaveSystem.save_game()
	return true
