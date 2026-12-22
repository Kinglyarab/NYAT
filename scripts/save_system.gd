extends Node
# Local JSON save (autoload "SaveSystem") with a versioned schema.
# To change the save format: bump VERSION and add a step in _migrate().

const PATH := "user://nyat_save.json"
const VERSION := 2

var loaded := false

func save_game() -> void:
	var data := {
		"version": VERSION,
		"saved_at": GameState.now_unix(),
		"created_at": GameState.created_at,
		"coins": GameState.coins,
		"crowns": GameState.crowns,
		"clog": GameState.clog,
		"bag": _bag_counts(),
		"location": GameState.location,
		"chairs_owned": GameState.chairs_owned,
		"equipped_chair": GameState.equipped_chair,
		"look": GameState.look if GameState.look_made else {},
		"stations": GameState.stations,
		"tycoon": GameState.tycoon,
		"salvage_day": GameState.salvage_day,
		"salvage_today": GameState.salvage_today,
	}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write save file")
		return
	f.store_string(JSON.stringify(data))

func _bag_counts() -> Dictionary:
	var out := {}
	for id in GameState.bag:
		out[id] = int(out.get(id, 0)) + 1
	return out

func load_game() -> bool:
	GameState.look = Looks.default_look()
	GameState.look_made = false
	if not FileAccess.file_exists(PATH):
		return false
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Save file unreadable; starting fresh")
		return false
	data = _migrate(data)
	GameState.coins = int(data.get("coins", 0))
	var lk = data.get("look", {})
	if typeof(lk) == TYPE_DICTIONARY and not lk.is_empty():
		GameState.look = Looks.clean(lk)
		GameState.look_made = true
	GameState.crowns = int(data.get("crowns", 0))
	GameState.created_at = int(data.get("created_at", GameState.now_unix()))
	GameState.location = str(data.get("location", "sanctuary"))
	var clog := {}
	for k in data.get("clog", {}):
		if GameState.fish_db.has(k):
			clog[k] = int(data["clog"][k])
	GameState.clog = clog
	var bag := []
	var saved_bag = data.get("bag", [])
	if typeof(saved_bag) == TYPE_DICTIONARY:      # {fish_id: count} (v0.80+)
		for id in saved_bag:
			if GameState.fish_db.has(id):
				for i in int(saved_bag[id]):
					bag.append(id)
	else:                                          # older saves: a plain list
		for id in saved_bag:
			if GameState.fish_db.has(id):
				bag.append(id)
	GameState.bag = bag
	for c in data.get("chairs_owned", []):
		if GameState.chair_db.has(c) and not (c in GameState.chairs_owned):
			GameState.chairs_owned.append(c)
	var eq := str(data.get("equipped_chair", GameState.equipped_chair))
	if eq in GameState.chairs_owned:
		GameState.equipped_chair = eq
	var sts: Dictionary = data.get("stations", {})
	GameState.stations = {}
	for sid in sts:
		var src = sts[sid]
		if typeof(src) != TYPE_DICTIONARY:
			continue
		var type: String = src.get("type", sid)
		if GameState.type_def(type).is_empty():
			continue
		var st: Dictionary = GameState._new_station(type)
		for k in st:
			if src.has(k):
				st[k] = src[k]
		st["level"] = int(st["level"])
		st["jammed"] = bool(st["jammed"])
		GameState.stations[sid] = st
	var ty: Dictionary = data.get("tycoon", {})
	for k in GameState.tycoon:
		if ty.has(k):
			GameState.tycoon[k] = ty[k]
	GameState.tycoon["floor"] = int(GameState.tycoon["floor"])
	GameState.tycoon["hype"] = float(GameState.tycoon["hype"])
	GameState.salvage_day = int(data.get("salvage_day", -1))
	GameState.salvage_today = int(data.get("salvage_today", 0))
	loaded = true
	GameState.changed.emit()
	return true

func _migrate(data: Dictionary) -> Dictionary:
	var v := int(data.get("version", 1))
	if v == 1:
		# v1 kept one station keyed by its type with no position; it moves to the
		# Tycoon Floor as an instance at the starter spot.
		var old: Dictionary = data.get("stations", {})
		var moved := {}
		for key in old:
			var st: Dictionary = old[key]
			st["type"] = key
			var sp: Array = GameState.economy.get("tycoon", {}).get("starter", {}).get(key, [4, 2])
			st["pos"] = sp
			moved[key + "_1"] = st
		data["stations"] = moved
		v = 2
	data["version"] = v
	return data

func wipe() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
