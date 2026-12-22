extends Node
# Layered characters (autoload "Looks"). A look is plain data:
#   {body: "m"/"f", skin: hex, eyes: hex, expr: id, items: {slot: item id or ""}, colors: {slot: hex}}
# compose() stacks the look's layers for every pose into one texture, so on screen a
# character is a single sprite however many items it wears. Item art and pose data come from
# assets/char/ (tools/art/creator.py); slots, layer order and palettes from data/creator.json.

# World size of one character pixel. 104 px master * 2/3 = a 69-unit person, so a chair
# seat (17) is at the knee and a counter (29) below the elbow. On iPad (x3) one
# character pixel is exactly 2 screen pixels. Change size here, never per character.
const SCALE := 2.0 / 3.0

const REF := 165.0        # grey level that shows a tint's exact colour
const REF_SKIN := 200.0

var db: Dictionary = {}     # assets/char/char.json
var cfg: Dictionary = {}    # data/creator.json
var _img: Dictionary = {}   # part name -> source Image
var _tint: Dictionary = {}  # "part|hex" -> recoloured Image
var _thumbs: Dictionary = {}
var _npc: Dictionary = {}

func _ready() -> void:
	db = _json("res://assets/char/char.json")
	cfg = _json("res://data/creator.json")

func _json(p: String) -> Dictionary:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		push_error("Missing " + p)
		return {}
	return JSON.parse_string(f.get_as_text())

func canvas() -> Vector2i:
	return Vector2i(int(db["canvas"][0]), int(db["canvas"][1]))

# ---- catalogue

func slots() -> Array:
	return cfg["slots"]

func item(id: String) -> Dictionary:
	return db["items"].get(id, {})

func item_name(id: String, body: String) -> String:
	var it := item(id)
	return it.get("name_" + body, it.get("name", "None"))

# Items for a slot. Haircuts drawn for this body come first; all 16 work on both.
func items_for(slot: String, body: String) -> Array:
	var own: Array = []
	var other: Array = []
	for id in db["items"]:
		var it: Dictionary = db["items"][id]
		if it["slot"] == slot and body in str(it.get("bodies", "mf")):
			(own if it.get("home", body) == body else other).append(id)
	own.sort()
	other.sort()
	return own + other

func default_look() -> Dictionary:
	return (cfg["default"] as Dictionary).duplicate(true)

# Repairs a saved look: unknown items and colours fall back to defaults.
func clean(raw: Variant) -> Dictionary:
	var out := default_look()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	if str(raw.get("body", "m")) in ["m", "f"]:
		out["body"] = str(raw["body"]) if raw.has("body") else "m"
	for k in ["skin", "eyes"]:
		if Color.html_is_valid(str(raw.get(k, ""))):
			out[k] = str(raw[k])
	for e in db["expressions"]:
		if e[0] == raw.get("expr", ""):
			out["expr"] = e[0]
	var ri = raw.get("items", {})
	var rc = raw.get("colors", {})
	for s in slots():
		var id: String = s["id"]
		if typeof(ri) == TYPE_DICTIONARY and ri.has(id):
			var v := str(ri[id])
			if (v == "" and s["optional"]) or item(v).get("slot", "") == id:
				out["items"][id] = v
		if typeof(rc) == TYPE_DICTIONARY and Color.html_is_valid(str(rc.get(id, ""))):
			out["colors"][id] = str(rc[id])
	return out

func random_look(rng: RandomNumberGenerator, body := "") -> Dictionary:
	var l := default_look()
	var any := func(a: Array): return a[rng.randi() % a.size()]
	l["body"] = body if body != "" else ("m" if rng.randf() < 0.5 else "f")
	l["skin"] = cfg["skin"][rng.randi() % 8]          # the two fantasy tones are a choice, not a roll
	l["eyes"] = any.call(cfg["eyes"])
	l["expr"] = "happy" if rng.randf() < 0.3 else "neutral"
	for s in slots():
		var id: String = s["id"]
		var list := items_for(id, l["body"])
		if id == "hair":
			list = list.slice(0, 8)
		var chance: float = {"hat": 0.35, "glasses": 0.2, "gloves": 0.2, "wrist": 0.2, "back": 0.2}.get(id, 1.0)
		l["items"][id] = any.call(list) if rng.randf() < chance else ""
		l["colors"][id] = any.call(cfg[s["colors"]])
	return l

# ---- composing

func _files(look: Dictionary) -> Dictionary:
	var g: String = look["body"]
	var f := {"body": "body_" + g, "face": "face_%s_%s" % [g, look["expr"]], "iris": "iris_%s_%s" % [g, look["expr"]]}
	for s in look["items"]:
		var id: String = look["items"][s]
		if id != "" and not item(id).is_empty():
			f[s] = id + ("_" + g if item(id).get("fit", false) else "")
	return f

func _source(part: String) -> Image:
	if not _img.has(part):
		var im: Image = load("res://assets/char/%s.png" % part)
		if im.get_format() != Image.FORMAT_RGBA8:
			im = im.duplicate()
			im.convert(Image.FORMAT_RGBA8)
		_img[part] = im
	return _img[part]

# Tintable pixels are pure grey in the source art; each grey level maps to a shade of the
# colour, with cool shadows and warm highlights.
func _ramp(col: Color, ref: float) -> PackedInt32Array:
	var dark := Color(col.r * 0.20 + 0.03, col.g * 0.16 + 0.016, col.b * 0.30 + 0.06)
	var hi := col.lerp(Color(1.0, 0.965, 0.886), 0.55)
	var out := PackedInt32Array()
	out.resize(256)
	for v in 256:
		var c := dark.lerp(col, pow(v / ref, 0.95)) if v < ref else col.lerp(hi, (v - ref) / (255.0 - ref))
		out[v] = c.r8 | (c.g8 << 8) | (c.b8 << 16)
	return out

func _tinted(part: String, hexc: String, ref := REF) -> Image:
	var key := part + "|" + hexc
	if _tint.has(key):
		return _tint[key]
	var src := _source(part)
	var px := src.get_data().to_int32_array()      # one int per pixel: 0xAABBGGRR
	var ramp := _ramp(Color(hexc), ref)
	for i in px.size():
		var c := px[i]
		if c != 0:
			var v := c & 255
			if (c & 0xffffff) == v * 0x10101:
				px[i] = (c & ~0xffffff) | ramp[v]
	var im := Image.create_from_data(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8, px.to_byte_array())
	if _tint.size() > 400:
		_tint.clear()
	_tint[key] = im
	return im

# Cuts an erase mask (what a hat or shoe hides) out of a layer, frame by frame.
func _erased(im: Image, part: String, mask_part: String) -> Image:
	if not db["parts"].has(mask_part):
		return im
	var a: Array = db["parts"][part]
	var b: Array = db["parts"][mask_part]
	var out := im.duplicate() as Image
	var m := _source(mask_part)
	var clear := Image.create(int(b[2]), int(b[3]), false, Image.FORMAT_RGBA8)
	for view in 2:
		for fr in int(a[4]):
			var mf: int = mini(fr, int(b[4]) - 1)
			var piece := m.get_region(Rect2i(mf * int(b[2]), view * int(b[3]), int(b[2]), int(b[3])))
			# clip to this frame so a mask never spills into its neighbour
			var cell := Rect2i(int(a[0]), int(a[1]), int(a[2]), int(a[3])).intersection(Rect2i(int(b[0]), int(b[1]), int(b[2]), int(b[3])))
			if cell.size.x <= 0 or cell.size.y <= 0:
				continue
			var sr := Rect2i(cell.position - Vector2i(int(b[0]), int(b[1])), cell.size)
			var dst := cell.position - Vector2i(int(a[0]), int(a[1])) + Vector2i(fr * int(a[2]), view * int(a[3]))
			out.blit_rect_mask(clear, piece, sr, dst)
	return out

func _layers(look: Dictionary) -> Dictionary:
	var f := _files(look)
	var out := {}
	for l in cfg["order_front"] + cfg["order_back"]:
		if out.has(l):
			continue
		var s: String = l.get_slice(".", 0)
		var part: String = f.get(s, "") + "_" + l.get_slice(".", 1)
		if not f.has(s) or not db["parts"].has(part):
			continue
		var im: Image
		match s:
			"body": im = _tinted(part, look["skin"], REF_SKIN)
			"iris": im = _tinted(part, look["eyes"])
			"face": im = _source(part)
			_: im = _tinted(part, look["colors"][s])
		for e in cfg["erase"].get(l, []):
			if f.has(e[0]):
				im = _erased(im, part, f[e[0]] + "_" + e[1])
		out[l] = {"im": im, "box": db["parts"][part], "slot": s, "kind": l.get_slice(".", 1)}
	return out

func _stamp(dst: Image, at: Vector2i, layers: Dictionary, view: int, pose: String) -> void:
	var p: Array = db["poses"][pose]
	for l in cfg["order_front"] if view == 0 else cfg["order_back"]:
		if not layers.has(l):
			continue
		var y: Dictionary = layers[l]
		var b: Array = y["box"]
		var fr := 0
		if y["slot"] in ["face", "iris"]:
			fr = int(p[3])
		elif y["kind"] == "l":
			fr = int(p[0])
		elif y["kind"] == "a":
			fr = int(p[1])
		var dy := 0 if y["kind"] == "l" else int(p[2])
		dst.blend_rect(y["im"], Rect2i(fr * int(b[2]), view * int(b[3]), int(b[2]), int(b[3])), at + Vector2i(int(b[0]), int(b[1]) + dy))

# Builds a character sheet: {"front_walk_0": AtlasTexture, ...}
func compose(look: Dictionary) -> Dictionary:
	var layers := _layers(look)
	var c := canvas()
	var order: Array = db["pose_order"]
	var sheet := Image.create(c.x * order.size(), c.y * 2, false, Image.FORMAT_RGBA8)
	for view in 2:
		for i in order.size():
			_stamp(sheet, Vector2i(i * c.x, view * c.y), layers, view, order[i])
	var tex := ImageTexture.create_from_image(sheet)
	var out := {}
	for view in 2:
		for i in order.size():
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * c.x, view * c.y, c.x, c.y)
			out["%s_%s" % ["front" if view == 0 else "back", order[i]]] = at
	return out

# Small picture of one item on a plain body, for the creator's grid.
func thumb(look: Dictionary, slot: String, id: String) -> Texture2D:
	var l := default_look()
	for k in ["body", "skin", "eyes", "expr"]:
		l[k] = look[k]
	for s in l["items"]:
		l["items"][s] = ""
	# heads wear the current haircut so faces, glasses and hats read as "you"
	if slot in ["", "body", "glasses", "hat"]:
		l["items"]["hair"] = look["items"]["hair"]
		l["colors"]["hair"] = look["colors"]["hair"]
	if look["colors"].has(slot):
		l["items"][slot] = id
		l["colors"][slot] = look["colors"][slot]
	if not (slot in ["hair", "hat", "glasses"]):
		l["items"]["bottom"] = id if slot == "bottom" else "bottom_slacks"
		l["colors"]["bottom"] = look["colors"]["bottom"] if slot == "bottom" else "5c5868"
		if slot != "top":
			l["items"]["top"] = "top_vest"
			l["colors"]["top"] = "a0a4b8"
	else:
		l["items"]["top"] = "top_vest"
		l["colors"]["top"] = "5c5868"
	var key := JSON.stringify([l, slot])
	if not _thumbs.has(key):
		if _thumbs.size() > 160:
			_thumbs.clear()
		var c := canvas()
		var im := Image.create(c.x, c.y, false, Image.FORMAT_RGBA8)
		_stamp(im, Vector2i.ZERO, _layers(l), 1 if slot == "back" else 0, "idle_0")
		var box: Array = [34, 24, 60, 60]
		for s in slots():
			if s["id"] == slot:
				box = s["thumb"]
		if slot == "body":
			box = [30, 30, 72, 112]
		_thumbs[key] = ImageTexture.create_from_image(im.get_region(Rect2i(int(box[0]), int(box[1]), int(box[2]), int(box[3]))))
	return _thumbs[key]

# Shows one frame of a composed sheet with the feet on the sprite's origin.
func pose(s: Sprite2D, sheet: Dictionary, view: String, pose_name: String, flip: bool, raise := 0.0) -> void:
	s.texture = sheet["%s_%s" % [view, pose_name]]
	Art.make_double_density(s, SCALE)
	var a := Vector2(db["anchor"][0], db["anchor"][1])
	s.flip_h = flip
	s.offset = -a
	if flip:
		s.offset.x = -(canvas().x - a.x)
	s.offset.y -= raise / SCALE

# ---- NPCs: a small cast of random looks, built the first time each one is needed

const CAST := 10

func _npc_look(k: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7001 + k * 131
	return random_look(rng, "m" if k % 2 == 0 else "f")

func npc(i: int) -> Dictionary:
	var k := posmod(i, CAST)
	if not _npc.has(k):
		_npc[k] = compose(_npc_look(k))
	return _npc[k]

# Builds the cast a little each frame so nobody's first visit causes a hitch.
var _warm: Array = []

func warm_cast() -> void:
	if not _warm.is_empty() or _npc.size() >= CAST:
		return
	for k in CAST:
		if _npc.has(k):
			continue
		var l := _npc_look(k)
		var f := _files(l)
		for s in f:
			if s == "face":
				continue
			for kind in ["r", "o", "a", "l"]:
				var part: String = f[s] + "_" + kind
				if db["parts"].has(part):
					var col: String = l["skin"] if s == "body" else (l["eyes"] if s == "iris" else l["colors"][s])
					_warm.append(_tinted.bind(part, col, REF_SKIN if s == "body" else REF))
		_warm.append(npc.bind(k))

func _process(_dt: float) -> void:
	if not _warm.is_empty():
		(_warm.pop_front() as Callable).call()

func intern() -> Dictionary:
	if not _npc.has("intern"):
		var l := default_look()
		l["skin"] = "c8605c"
		l["eyes"] = "de9634"
		l["expr"] = "happy"
		l["items"].merge({"hair": "hair_m5", "top": "top_vest", "bottom": "bottom_slacks", "shoes": "shoes_shoes", "gloves": "gloves_mitts"}, true)
		l["colors"].merge({"hair": "9a2c34", "top": "6a48a8", "bottom": "2c2830", "shoes": "2c2830", "gloves": "d8b048"}, true)
		_npc["intern"] = compose(l)
	return _npc["intern"]
