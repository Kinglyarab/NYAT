extends Node2D
# Root: loads rooms, owns the player, camera and UI layers, routes the ACTION button
# to whatever is in front of the player (interactable, or water -> cast).

const SanctuaryScript := preload("res://scripts/sanctuary.gd")
const PondScript := preload("res://scripts/pond.gd")
const NexusScript := preload("res://scripts/nexus.gd")
const GrottoScript := preload("res://scripts/grotto.gd")
const TycoonScript := preload("res://scripts/tycoon.gd")
const BuildUiScript := preload("res://scripts/build_ui.gd")
const ArchetypeUiScript := preload("res://scripts/archetype_ui.gd")
const StationUiScript := preload("res://scripts/station_ui.gd")
const MarketUiScript := preload("res://scripts/market_ui.gd")
const PlayerScript := preload("res://scripts/player.gd")
const FishingScript := preload("res://scripts/fishing.gd")
const HudScript := preload("res://scripts/hud.gd")
const TouchScript := preload("res://scripts/touch_controls.gd")
const FishingUiScript := preload("res://scripts/fishing_ui.gd")
const LogScript := preload("res://scripts/collection_log_ui.gd")
const ChairMenuScript := preload("res://scripts/chair_menu_ui.gd")
const FlexChairScript := preload("res://scripts/flex_chair.gd")

var world: Node2D
var player: Node2D
var bg: TextureRect
var fishing: Node2D
var camera: Camera2D
var hud: Control
var touch: Control
var fishing_ui: Control
var log_ui: Control
var chair_ui: Control
var station_ui: Control
var market_ui: Control
var build_ui: Control
var arch_ui: Control
var creator_ui: Control
var flex_chair: Node2D
var fade: ColorRect
var busy := false
const CAMERA_ZOOM := 1.0   # art is drawn 1:1; the window scales it by whole numbers (see project.godot)
var _cam_pos := Vector2.ZERO

func _ready() -> void:
	SaveSystem.load_game()
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	camera.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)

	var bgl := CanvasLayer.new()
	bgl.layer = -10
	add_child(bgl)
	bg = TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bgl.add_child(bg)

	# dusk vignette over the world, under the UI
	var fxl := CanvasLayer.new()
	fxl.layer = 5
	add_child(fxl)
	var vig := ColorRect.new()
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = load("res://shaders/vignette.gdshader")
	vig.material = vm
	fxl.add_child(vig)

	var ui := CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	hud = HudScript.new()
	ui.add_child(hud)
	touch = TouchScript.new()
	ui.add_child(touch)
	fishing_ui = FishingUiScript.new()
	fishing_ui.hud = hud
	ui.add_child(fishing_ui)
	log_ui = LogScript.new()
	ui.add_child(log_ui)
	chair_ui = ChairMenuScript.new()
	ui.add_child(chair_ui)
	station_ui = StationUiScript.new()
	ui.add_child(station_ui)
	market_ui = MarketUiScript.new()
	ui.add_child(market_ui)
	build_ui = BuildUiScript.new()
	ui.add_child(build_ui)
	arch_ui = ArchetypeUiScript.new()
	ui.add_child(arch_ui)
	creator_ui = preload("res://scripts/creator_ui.gd").new()
	ui.add_child(creator_ui)
	fade = ColorRect.new()
	fade.color = Color(0.05, 0.03, 0.08, 1)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(fade)

	hud.log_pressed.connect(toggle_log)
	log_ui.closed.connect(_on_log_closed)
	hud.chairs_pressed.connect(toggle_chairs)
	chair_ui.closed.connect(_on_log_closed)
	chair_ui.equipped.connect(_on_chair_equipped)
	station_ui.closed.connect(_on_log_closed)
	market_ui.closed.connect(_on_log_closed)
	build_ui.closed.connect(_on_build_closed)
	arch_ui.closed.connect(_on_log_closed)
	arch_ui.chosen.connect(_on_archetype_chosen)
	hud.build_pressed.connect(toggle_build)
	hud.wardrobe_pressed.connect(open_creator)
	creator_ui.look_changed.connect(_on_look)
	creator_ui.closed.connect(_on_log_closed)
	hud.rush_pressed.connect(_start_rush)
	hud.hire_pressed.connect(_hire_helper)
	GameState.rank_up.connect(_on_rank_up)
	GameState.caught.connect(_on_caught)

	# stations kept earning (in Chill) while you were away
	var offline := 0
	for sid in GameState.stations:
		offline += GameState.apply_offline(sid)
	if offline > 0:
		hud.toast("While you were away your stations made %d Coins" % offline)

	var loc := GameState.location if GameState.location in ["sanctuary", "pond", "nexus", "grotto", "tycoon"] else "sanctuary"
	go_to(loc, "default", true)
	if not GameState.look_made:
		open_creator()

func go_to(loc: String, spawn: String, instant := false) -> void:
	if busy:
		return
	busy = true
	if not instant:
		var tw := create_tween()
		tw.tween_property(fade, "modulate:a", 1.0, 0.25)
		await tw.finished
	if world != null:
		world.queue_free()
		world = null
	if build_ui.visible:
		build_ui.close()
	world = {"pond": PondScript, "nexus": NexusScript, "grotto": GrottoScript, "tycoon": TycoonScript}.get(loc, SanctuaryScript).new()
	world.main = self
	add_child(world)
	move_child(world, 0)
	world.build()
	bg.texture = Art.tex(world.bg_name)
	hud.floor_ = world if loc == "tycoon" else null
	player = PlayerScript.new()
	player.world = world
	world.objects.add_child(player)
	player.place(world.spawns.get(spawn, world.spawns.get("default", Vector2(2, 2))))
	player.stood_up.connect(_remove_flex_chair)
	flex_chair = null
	player.face("SE")
	fishing = FishingScript.new()
	fishing.ui = fishing_ui
	world.add_child(fishing)
	fishing.finished.connect(func(): touch.fishing_mode = false)
	fishing_ui.fishing = fishing
	_cam_pos = _cam_target()
	camera.global_position = _cam_pos
	GameState.set_location(loc)
	match loc:
		"pond":
			hud.banner("Sunlit Park Pond", "Tier 1  ·  Basic fish  ·  rotates weekly")
		"nexus":
			hud.banner("The Social Nexus", "Portals to every pond  ·  Sell & Salvage")
		"grotto":
			hud.banner("Crystal Grotto", "Tier 2  ·  Basic & Exotic fish  ·  rotates biweekly")
		"tycoon":
			if GameState.tycoon["archetype"] != "":
				hud.banner("Chaos Management Agency", "Clients in, chaos out  ·  %s to build" % (InputMgr.build_label() if InputMgr.build_label() != "" else "Build button"))
		_:
			hud.banner("Your Sanctuary", "Your hangout  ·  your business is through the amber portal")
	var tw2 := create_tween()
	tw2.tween_property(fade, "modulate:a", 0.0, 0.35)
	await tw2.finished
	busy = false
	if loc == "tycoon":
		if GameState.tycoon["archetype"] == "":
			_open_modal(arch_ui)
			arch_ui.open()
		elif spawn == "build":
			toggle_build()

# Follows the player with a little look-ahead, clamped to the room art.
func _cam_target() -> Vector2:
	var vs := get_viewport_rect().size / camera.zoom
	var b: Rect2 = world.bounds
	var p: Vector2 = player.position + Vector2(0, -32) + player.screen_facing() * 22.0
	var out := Vector2.ZERO
	for i in 2:
		if b.size[i] <= vs[i]:
			out[i] = b.position[i] + b.size[i] / 2.0
		else:
			out[i] = clampf(p[i], b.position[i] + vs[i] / 2.0, b.end[i] - vs[i] / 2.0)
	return out

func _process(delta: float) -> void:
	if world == null or player == null:
		return
	var zoom_target := CAMERA_ZOOM
	var cam_t := _cam_target()
	if build_ui.visible:
		# show the whole floor while building
		var b: Rect2 = world.bounds
		var vs := get_viewport_rect().size - Vector2(0, 80)
		zoom_target = minf(CAMERA_ZOOM, minf(vs.x / b.size.x, vs.y / b.size.y) * 1.05)
		cam_t = b.get_center() + Vector2(0, 40.0 / zoom_target)
	var z := lerpf(camera.zoom.x, zoom_target, 1.0 - exp(-delta * 6.0))
	camera.zoom = Vector2(z, z)
	_cam_pos = _cam_pos.lerp(cam_t, 1.0 - exp(-delta * 4.5))
	camera.global_position = _cam_pos.round()
	GameState.tick_stations(delta, GameState.location == "tycoon" and not busy and not build_ui.visible)
	if busy or modal_open() or fishing.active():
		hud.set_prompt("")
		touch.prompt_active = false
		return
	var target = _current_target()
	var label := InputMgr.action_label()
	var text := ""
	if target is Dictionary:
		var pr = target["prompt"]
		text = pr.call() if pr is Callable else str(pr)
	elif target is Vector2:
		text = "Cast your line"
	if text != "" and label != "":
		text = "[%s] %s" % [label, text]
	hud.set_prompt(text)
	touch.prompt_active = target != null
	if Input.is_action_just_pressed("log"):
		toggle_log()
		return
	if Input.is_action_just_pressed("wardrobe"):
		open_creator()
		return
	if Input.is_action_just_pressed("chairs"):
		toggle_chairs()
		return
	if Input.is_action_just_pressed("build") and GameState.location == "tycoon":
		toggle_build()
		return
	if Input.is_action_just_pressed("rush") and GameState.location == "tycoon":
		_start_rush()
		return
	if Input.is_action_just_pressed("sit"):
		if player.sitting:
			player.stand_up()
		else:
			sit_in_chair()
		return
	if Input.is_action_just_pressed("action") and target != null:
		if target is Dictionary:
			target["call"].call()
		elif target is Vector2:
			touch.fishing_mode = true
			fishing.start(player, world, target)

# Returns an interactable Dictionary, a Vector2 bobber target (water ahead), or null.
func _current_target() -> Variant:
	if player.sitting:
		return null
	var it = world.find_interactable(player.front_point(0.6))
	if it != null:
		return it
	if world.is_water(player.front_point(0.7)):
		for d in [2.2, 1.6, 1.1, 0.7]:
			var p: Vector2 = player.front_point(d)
			if world.is_water(p):
				return p
	return null

# Sit anywhere in the equipped flex chair.
func sit_in_chair() -> void:
	if player.sitting or fishing.active():
		return
	var id := GameState.equipped_chair
	var c := GameState.chair(id)
	if c.is_empty():
		return
	if player.facing in ["NE", "NW"]:
		player.face("SE" if player.facing == "NE" else "SW")
	flex_chair = FlexChairScript.new()
	world.objects.add_child(flex_chair)
	flex_chair.setup(id, player)
	player.sit_on(player.gpos, player.facing, float(c.get("seat_raise", 8)), "flex")
	Sfx.play("sit")

func _remove_flex_chair() -> void:
	if flex_chair != null and is_instance_valid(flex_chair):
		flex_chair.queue_free()
	flex_chair = null

func _on_chair_equipped(_id: String) -> void:
	# already sitting in a flex chair: swap it in place
	if player.sitting and player.seat_kind == "flex":
		player.stand_up()
		sit_in_chair()

func modal_open() -> bool:
	return log_ui.visible or chair_ui.visible or station_ui.visible or market_ui.visible or build_ui.visible or arch_ui.visible or creator_ui.visible

func _start_rush() -> void:
	if GameState.location != "tycoon" or world == null or not world.has_method("start_rush"):
		return
	if not world.start_rush():
		Sfx.play("miss", 0.8)
		if not GameState.unlocked("rush"):
			hud.toast("Earn your first star to unlock Rush Hour")
		elif GameState.rush_wait() > 0:
			hud.toast("The bell is cooling down: %ds" % GameState.rush_wait())

func _hire_helper() -> void:
	if GameState.location == "tycoon" and world != null and world.has_method("hire_helper"):
		world.hire_helper()

func _on_rank_up(def: Dictionary) -> void:
	Sfx.play("new_entry")
	hud.show_result("New star!  %s" % def.get("title", ""), [
		"Reward: +%d Coins" % int(def.get("reward", 0)),
		str(def.get("unlock_text", "")),
	], "star")

func toggle_build() -> void:
	if GameState.location != "tycoon" or GameState.tycoon["archetype"] == "" or fishing.active():
		return
	if build_ui.visible:
		build_ui.close()
		return
	_open_modal(build_ui)
	if player.sitting:
		player.stand_up()
	build_ui.open(world)

func _on_build_closed() -> void:
	_on_log_closed()

func _on_archetype_chosen(arch: String) -> void:
	GameState.choose_archetype(arch)
	if world != null and world.has_method("refresh_stations"):
		world.refresh_stations()
	hud.banner("Chaos Management Agency", "Your Intake Desk is ready. Clients are on their way!")

func _open_modal(m: Control) -> void:
	for other in [log_ui, chair_ui, station_ui, market_ui, build_ui, arch_ui, creator_ui]:
		if other != m and other.visible:
			other.close()
	player.frozen = true
	touch.enabled = false

# ACTION on a station: a jam gets the 1-tap fix; otherwise open its panel.
func use_station(id: String) -> void:
	if GameState.stations[id]["jammed"]:
		var bonus := GameState.station_fix(id)
		Sfx.play("perfect", 0.8)
		Sfx.play("catch", 1.0, -4.0)
		hud.toast("Fixed! +%d Coins  ·  Smooth Sailing" % bonus)
		return
	_open_modal(station_ui)
	station_ui.open_for(id)

func open_market() -> void:
	_open_modal(market_ui)
	market_ui.open()

func open_creator() -> void:
	if creator_ui.visible or player == null or (fishing != null and fishing.active()):
		return
	_open_modal(creator_ui)
	creator_ui.start(GameState.look, not GameState.look_made)

func _on_look(look: Dictionary) -> void:
	GameState.look = look
	GameState.look_made = true
	player.wear(look)
	SaveSystem.save_game()

func toggle_chairs() -> void:
	if fishing != null and fishing.active():
		return
	if chair_ui.visible:
		chair_ui.close()
		return
	_open_modal(chair_ui)
	chair_ui.open()

func toggle_log() -> void:
	if fishing != null and fishing.active():
		return
	if log_ui.visible:
		log_ui.close()
		return
	_open_modal(log_ui)
	log_ui.open(world.pond_id() if world != null else "")

func _on_log_closed() -> void:
	if modal_open():
		return
	player.frozen = false
	touch.enabled = true

func _on_caught(_id: String, is_new: bool) -> void:
	if is_new:
		var n := GameState.clog_total()
		hud.toast("Collection Log: %d %s" % [n, "entry" if n == 1 else "entries"])
