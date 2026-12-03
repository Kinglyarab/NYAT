extends Node2D
# Cosmic Fishing, rhythm style: cast -> short wait for a bite -> notes slide along a
# bar at the bottom of the screen. Hit each note on the beat. Every 3 hits in a row
# pulls one fish, and the beat keeps going so you keep pulling fish.
# Notes come from a chart generated as the beat runs. Each pond sets how often
# double notes (two taps half a beat apart) and hold notes (press and hold for a
# beat) appear: data/fishing_drops.json -> ponds.<id>.rhythm. Tier 1 is all taps.
# A miss only resets the count toward the next fish; nothing is ever lost.
# A brand-new Collection Log entry pauses the beat and shows the full card;
# everything else shows as a small preview box that fades (HUD).
# Lives inside the pond world (draws rod, line, bobber, leaping fish).

signal finished

enum S { IDLE, CASTING, WAITING, RHYTHM, CARD }

const TEMPOS := {"slow": 0.84, "medium": 0.66, "fast": 0.52}   # seconds per beat
const WINDOW_GOOD := 0.15
const WINDOW_PERFECT := 0.06
const EARLY_GRACE := 0.32     # a tap this far before a note counts as an early miss
const NOTES_PER_FISH := 3
const GIVE_UP_MISSES := 8     # this many missed notes in a row and the fish swim off
const COUNT_IN := 2.0         # beats before the first note reaches the hit zone

var state: int = S.IDLE
var player: Node2D
var world: Node2D
var ui: Control

var bobber_target := Vector2.ZERO
var bobber_pos := Vector2.ZERO
var clock := 0.0
var _t := 0.0
var _wait := 0.0

var tempo_name := "medium"
var interval := 0.66
var beat0 := 0.0              # clock time of note 0
var judged := {}              # note index -> "perfect" | "good" | "miss"
var next_note := 0            # first note not yet judged
var notes: Array = []         # chart: [{t, kind: "tap"|"hold", dur, pair}]
var _gen_beat := 0            # next beat the chart generator will fill
var holding := -1             # index of the hold note being held, or -1
var _hold_head := ""          # head judgement of the current hold
var doubles_chance := 0.0
var holds_chance := 0.0
var progress := 0             # hits toward the next fish (0..2)
var streak := 0
var best_streak := 0
var misses_in_row := 0
var pulled := 0               # fish pulled this session
var last_judgement := ""
var judgement_t := 9.0
var _last_beat_sound := -1
var _leaps: Array = []        # [{id, t}] fish arcing from the water to the player
var card_id := ""
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	z_index = 15

func active() -> bool:
	return state != S.IDLE

# target is a grid point on the water
func start(p: Node2D, w: Node2D, target: Vector2) -> void:
	player = p
	world = w
	player.frozen = true
	bobber_target = w.g2s(target)
	bobber_pos = rod_tip()
	state = S.CASTING
	_t = 0.0
	pulled = 0
	best_streak = 0
	var rh: Dictionary = GameState.ponds.get(w.pond_id(), {}).get("rhythm", {})
	doubles_chance = float(rh.get("doubles", 0.0))
	holds_chance = float(rh.get("holds", 0.0))
	Sfx.play("tick", 1.4)
	ui.show_state()

func _side() -> float:
	return -1.0 if player.facing in ["SW", "NW"] else 1.0

func rod_tip() -> Vector2:
	var back: bool = player.facing in ["NE", "NW"]
	return player.position + Vector2(_side() * (26 if back else 30), -58 if back else -44)

func cancel(msg := "Reeled in") -> void:
	if state == S.IDLE:
		return
	state = S.IDLE
	player.frozen = false
	ui.show_state()
	if msg != "":
		ui.toast(msg if pulled == 0 else "%s  ·  %d fish this session" % [msg, pulled])
	queue_redraw()
	finished.emit()

func _ensure_notes(k: int) -> void:
	while notes.size() <= k:
		_gen_next()

# Fills the chart one beat (or one pattern) at a time.
func _gen_next() -> void:
	var t := beat0 + _gen_beat * interval
	var r := _rng.randf()
	var last_special: bool = notes.size() > 0 and (notes.back()["kind"] == "hold" or notes.back()["pair"])
	if _gen_beat >= 2 and not last_special and r < holds_chance:
		notes.append({"t": t, "kind": "hold", "dur": interval, "pair": false})
		_gen_beat += 2
	elif _gen_beat >= 2 and not last_special and r < holds_chance + doubles_chance:
		notes.append({"t": t, "kind": "tap", "dur": 0.0, "pair": true})
		notes.append({"t": t + interval * 0.5, "kind": "tap", "dur": 0.0, "pair": true})
		_gen_beat += 1
	else:
		notes.append({"t": t, "kind": "tap", "dur": 0.0, "pair": false})
		_gen_beat += 1

func note_time(k: int) -> float:
	_ensure_notes(k)
	return notes[k]["t"]

func note(k: int) -> Dictionary:
	_ensure_notes(k)
	return notes[k]

func _begin_rhythm() -> void:
	beat0 = clock + interval * COUNT_IN
	judged = {}
	notes = []
	_gen_beat = 0
	next_note = 0
	holding = -1
	progress = 0
	misses_in_row = 0
	_last_beat_sound = -int(COUNT_IN) - 1
	state = S.RHYTHM

func _process(delta: float) -> void:
	if state == S.IDLE:
		return
	clock += delta
	_t += delta
	judgement_t += delta
	for l in _leaps:
		l["t"] += delta
	_leaps = _leaps.filter(func(l): return l["t"] < 0.6)
	var pressed: bool = Input.is_action_just_pressed("action") or ui.consume_click()
	var held: bool = Input.is_action_pressed("action") or ui.is_held()
	if Input.is_action_just_pressed("cancel") and state != S.CARD:
		cancel()
		return
	match state:
		S.CASTING:
			var k := clampf(_t / 0.45, 0.0, 1.0)
			bobber_pos = rod_tip().lerp(bobber_target, k) + Vector2(0, -sin(k * PI) * 36.0)
			if k >= 1.0:
				state = S.WAITING
				_t = 0.0
				_wait = _rng.randf_range(1.0, 2.2)
				Sfx.play("tick", 0.8)
				ui.show_state()
		S.WAITING:
			bobber_pos = bobber_target + Vector2(0, sin(_t * 3.0) * 1.0)
			if _t >= _wait:
				tempo_name = TEMPOS.keys()[_rng.randi_range(0, TEMPOS.size() - 1)]
				interval = TEMPOS[tempo_name]
				InputMgr.vibrate(80)
				_begin_rhythm()
				ui.show_state()
		S.RHYTHM:
			_update_rhythm(pressed, held)
		S.CARD:
			bobber_pos = bobber_target
			if pressed and _t > 0.35:
				ui.hide_card()
				_begin_rhythm()
	queue_redraw()

func _update_rhythm(pressed: bool, held: bool) -> void:
	# beat sounds (including the count-in) and bobber bounce
	var beat_idx := int(floorf((clock - beat0) / interval + 0.0001))
	if beat_idx > _last_beat_sound:
		_last_beat_sound = beat_idx
		Sfx.play("beat", 1.0, -4.0)
		InputMgr.vibrate(25)
	var since := fposmod(clock - beat0, interval)
	bobber_pos = bobber_target + Vector2(0, 3.0 * exp(-since * 10.0))
	if holding >= 0:
		bobber_pos += Vector2(sin(clock * 40.0) * 1.0, 2.0)
	# a hold in progress: keep holding until its tail
	if holding >= 0:
		var hn := note(holding)
		var tail: float = hn["t"] + hn["dur"]
		if clock >= tail - 0.06:
			var k := holding
			holding = -1
			_judge(k, _hold_head)
			if state != S.RHYTHM:
				return
		elif not held and clock < tail - 0.12:
			var k := holding
			holding = -1
			_judge(k, "miss", "Let go!")
			if state != S.RHYTHM:
				return
	# notes that slid past the window
	while clock > note_time(next_note) + WINDOW_GOOD:
		if not judged.has(next_note):
			_judge(next_note, "miss")
			if state != S.RHYTHM:
				return
		next_note += 1
	if not pressed:
		return
	var dt := clock - note_time(next_note)
	if absf(dt) <= WINDOW_GOOD:
		var k := next_note
		next_note += 1
		var head := "perfect" if absf(dt) <= WINDOW_PERFECT else "good"
		if note(k)["kind"] == "hold":
			holding = k
			_hold_head = head
			judged[k] = "holding"
			last_judgement = "Hold!"
			judgement_t = 0.0
			Sfx.play("hit", 0.8)
		else:
			_judge(k, head)
	elif dt < 0 and -dt <= EARLY_GRACE:
		var k := next_note
		next_note += 1
		_judge(k, "miss", "Early")
	# taps far from any note are ignored

func _judge(k: int, result: String, label := "") -> void:
	judged[k] = result
	judgement_t = 0.0
	if result == "miss":
		last_judgement = label if label != "" else "Miss"
		progress = 0
		streak = 0
		misses_in_row += 1
		Sfx.play("miss")
		if misses_in_row >= GIVE_UP_MISSES:
			cancel("The fish drifted off")
		return
	last_judgement = "Perfect!" if result == "perfect" else "Good"
	Sfx.play("perfect" if result == "perfect" else "hit")
	InputMgr.vibrate(15)
	misses_in_row = 0
	streak += 1
	best_streak = maxi(best_streak, streak)
	progress += 1
	if progress >= NOTES_PER_FISH:
		progress = 0
		_pull_fish()

func _pull_fish() -> void:
	var id := GameState.roll_fish(world.pond_id())
	var is_new := GameState.record_catch(id)
	pulled += 1
	_leaps.append({"id": id, "t": 0.0})
	if is_new:
		Sfx.play("new_entry")
		InputMgr.vibrate(80)
		state = S.CARD
		_t = 0.0
		card_id = id
		ui.show_catch(id, true)
	else:
		Sfx.play("catch", 1.0, -3.0)
		ui.preview(id)

func _draw() -> void:
	if state == S.IDLE or player == null:
		return
	var tip := rod_tip()
	var hand := player.position + Vector2(_side() * 10, -28)
	var bend := 0.0
	if state == S.RHYTHM:
		bend = 3.0 * exp(-fposmod(clock - beat0, interval) * 8.0)
	draw_line(hand, tip + Vector2(0, bend), Color("6b4428"), 2.0)
	draw_line(hand, hand.lerp(tip, 0.3), Color("3a2416"), 2.0)
	var t2 := tip + Vector2(0, bend)
	var mid := t2.lerp(bobber_pos, 0.5) + Vector2(0, 6 if state == S.WAITING else 1)
	var pts := PackedVector2Array()
	for i in 9:
		var k := i / 8.0
		pts.append(t2.lerp(mid, k).lerp(mid.lerp(bobber_pos, k), k))
	draw_polyline(pts, Color(0.95, 0.95, 0.9, 0.85), 1.0)
	var rr := 6.0 + fmod(clock * 6.0, 8.0)
	draw_arc(bobber_target + Vector2(0, 3), rr, 0, TAU, 16, Color(1, 1, 1, 0.25), 1.0)
	draw_texture(PixelArt.bobber_tex(), bobber_pos - Vector2(4, 6))
	for l in _leaps:
		var k: float = l["t"] / 0.6
		var p := bobber_target.lerp(player.position + Vector2(0, -40), k) + Vector2(0, -sin(k * PI) * 40.0)
		var icon := PixelArt.fish_icon(l["id"])
		draw_texture(icon, p - icon.get_size() / 2.0)
		if k < 0.2:
			draw_arc(bobber_target, 4.0 + k * 60.0, 0, TAU, 16, Color(1, 1, 1, 0.8 - k * 3.0), 1.0)
