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
	for sid in economy.get("stations", {}):
		stations[sid] = _new_station()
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
	SaveSystem.save_game()
	return is_new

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

func bag_kinds() -> Array:
	var out: Array = []
	for id in bag:
		if not (id in out):
			out.append(id)
	out.sort_custom(func(a, b): return sell_value(a) > sell_value(b))
	return out

# Sells up to n of an item for Coins. Returns Coins earned.
func sell(id: String, n: int) -> int:
	var sold := 0
	while sold < n and bag.has(id):
		bag.erase(id)
		sold += 1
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
	var done := 0
	while done < n and bag.has(id) and salvage_left() >= v:
		bag.erase(id)
		salvage_today += v
		done += 1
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

# ------------------------------------------------------------------ stations

func _new_station() -> Dictionary:
	return {"level": 1, "mode": "chill", "buffer": 0.0, "chaos": 0.0, "jammed": false,
		"smooth_until": 0, "last_unix": now_unix()}

func station_def(id: String) -> Dictionary:
	return economy.get("stations", {}).get(id, {})

func station_rate(id: String, present := true) -> float:
	# Coins per minute right now
	var d := station_def(id)
	var st: Dictionary = stations[id]
	if st["jammed"]:
		return 0.0
	var rate: float = float(d.get("coins_per_min", 10)) * (1.0 + float(d.get("per_level_bonus", 0.5)) * (int(st["level"]) - 1))
	if present and st["mode"] == "overdrive":
		rate *= 1.0 + float(d.get("overdrive_bonus", 0.5))
	if present and now_unix() < int(st["smooth_until"]):
		rate *= 1.0 + float(d.get("smooth_sailing_bonus", 0.25))
	return rate

func station_buffer_cap(id: String) -> int:
	var d := station_def(id)
	var base: float = float(d.get("coins_per_min", 10)) * (1.0 + float(d.get("per_level_bonus", 0.5)) * (int(stations[id]["level"]) - 1))
	return int(base * float(d.get("buffer_minutes", 30)))

func station_upgrade_cost(id: String) -> int:
	var lvl := int(stations[id]["level"])
	if lvl >= int(station_def(id).get("max_level", 10)):
		return -1
	return int(station_def(id).get("upgrade_cost_base", 60)) * lvl * lvl

# Advances every station. present = the player is in the sanctuary with them:
# Overdrive and chaos only run while present; away (Nexus, ponds) they tick in Chill.
func tick_stations(dt: float, present: bool) -> void:
	for id in stations:
		var st: Dictionary = stations[id]
		var d := station_def(id)
		var cap := float(station_buffer_cap(id))
		var before := int(st["buffer"])
		st["buffer"] = minf(cap, float(st["buffer"]) + station_rate(id, present) / 60.0 * dt)
		if present and st["mode"] == "overdrive" and not st["jammed"]:
			st["chaos"] = float(st["chaos"]) + float(d.get("chaos_per_min_overdrive", 30)) / 60.0 * dt
			if st["chaos"] >= 100.0:
				st["chaos"] = 100.0
				st["jammed"] = true
				station_changed.emit(id)
		st["last_unix"] = now_unix()
		if int(st["buffer"]) != before:
			station_changed.emit(id)

# Called after loading: credit time away at Chill rate, up to the offline cap.
func apply_offline(id: String) -> int:
	var st: Dictionary = stations[id]
	var away := clampi(now_unix() - int(st.get("last_unix", now_unix())), 0, int(float(station_def(id).get("offline_cap_hours", 8)) * 3600.0))
	var before := float(st["buffer"])
	if not st["jammed"]:
		var chill := float(station_def(id).get("coins_per_min", 10)) * (1.0 + float(station_def(id).get("per_level_bonus", 0.5)) * (int(st["level"]) - 1))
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

# The 1-tap physical fix: clears the jam, pays a bonus and starts Smooth Sailing.
func station_fix(id: String) -> int:
	var st: Dictionary = stations[id]
	if not st["jammed"]:
		return 0
	var d := station_def(id)
	st["jammed"] = false
	st["chaos"] = 0.0
	var base: float = float(d.get("coins_per_min", 10)) * (1.0 + float(d.get("per_level_bonus", 0.5)) * (int(st["level"]) - 1))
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
