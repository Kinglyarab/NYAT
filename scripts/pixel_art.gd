extends Node
# Small runtime-drawn art (autoload "PixelArt"): fish icons (driven by
# data/fishing_drops.json colours), the bobber and the light texture.
# Rooms, props and the avatar are baked PNGs in assets/art (see Art autoload).

const OUT := Color("1e1520")
var _cache: Dictionary = {}

# ---------------------------------------------------------------- helpers

func _new(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8)

func _r(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var rect := Rect2i(x, y, w, h).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if rect.size.x > 0 and rect.size.y > 0:
		img.fill_rect(rect, c)

func _p(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)

func _ell(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
		for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_p(img, x, y, c)

func _outline(img: Image, c: Color = OUT) -> void:
	var src := img.duplicate() as Image
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.5:
				continue
			var hit := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and src.get_pixel(nx, ny).a > 0.5:
					hit = true
					break
			if hit:
				img.set_pixel(x, y, c)

func _tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)

func _cached(key: String, maker: Callable) -> Texture2D:
	if not _cache.has(key):
		_cache[key] = maker.call()
	return _cache[key]

func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r

func _vary(c: Color, rng: RandomNumberGenerator, amt: float) -> Color:
	var v := rng.randf_range(-amt, amt)
	return Color(clampf(c.r + v, 0, 1), clampf(c.g + v, 0, 1), clampf(c.b + v * 0.8, 0, 1), c.a)

func bobber_tex() -> Texture2D:
	return _cached("bobber", func():
		var img := _new(8, 10)
		_ell(img, 4, 4, 3, 3, Color("e84a3a"))
		_r(img, 1, 5, 6, 2, Color("f5f1ea"))
		_r(img, 3, 0, 2, 2, Color("3a3430"))
		_outline(img)
		return _tex(img))

# ---------------------------------------------------------------- fish icons

func fish_icon(id: String) -> Texture2D:
	return _cached("fish_" + id, func():
		var f: Dictionary = GameState.fish(id)
		if f.get("container", false):
			return _chest_icon(f.get("chest", "wood"))
		var art: Dictionary = f.get("art", {})
		if art.get("crab", false):
			return _crab_icon(art)
		var body := Color(art.get("body", "#999999"))
		var belly := Color(art.get("belly", "#dddddd"))
		var fin := Color(art.get("fin", "#666666"))
		var pattern: String = art.get("pattern", "none")
		var ln: float = art.get("len", 1.0)
		var img := _new(32, 18)
		var rx := 9.0 + 3.0 * ln
		var ry := 4.6
		var cx := 18.0
		var cy := 9.0
		var eel: bool = art.get("eel", false)
		if eel:
			rx = 13.0
			ry = 3.0
		if art.get("tall", false):
			ry = 6.0
			# tall dorsal and anal fins
			for i in 7:
				_r(img, int(cx - 4 + i), int(cy - 8 + absi(i - 3) * 0.5), 1, 3, fin)
				_r(img, int(cx - 4 + i), int(cy + 5 - absi(i - 3) * 0.3), 1, 3, fin)
		# tail
		for i in 6:
			_r(img, int(cx - rx) - 5 + i, int(cy - 1 - i * 0.8), 1, int(2 + i * 1.6), fin)
		# fins
		for i in 5:
			_r(img, int(cx - 3 + i), int(cy - 5 - (4 - i) * 0.6), 2, 2, fin)
		_r(img, int(cx), int(cy + 3), 3, 3, fin)
		_ell(img, cx, cy, rx, ry, body)
		for y in range(int(cy) + 1, int(cy + ry) + 1):
			for x in range(int(cx - rx), int(cx + rx) + 1):
				if img.get_pixel(x, y) == body:
					_p(img, x, y, belly)
		match pattern:
			"stripes":
				for k in range(-2, 3):
					_r(img, int(cx + k * 3), int(cy - 3), 1, 5, body.darkened(0.3))
			"spots":
				var rng := _rng(id.hash())
				for k in 6:
					_p(img, int(cx + rng.randf_range(-rx + 3, rx - 3)), int(cy + rng.randf_range(-3, 1)), body.darkened(0.35))
			"scales":
				for x in range(int(cx - rx + 3), int(cx + rx - 2), 2):
					_p(img, x, int(cy - 1) + (x % 4) / 2, body.darkened(0.2))
			"shine":
				_r(img, int(cx - 4), int(cy - 3), 6, 1, Color("fffbe0"))
			"koi":
				_ell(img, cx - 2, cy - 2, 3, 2, Color("e8743b"))
				_ell(img, cx + 4, cy, 2.5, 2, Color("e8743b"))
			"crystal":
				for k in range(-2, 3):
					_p(img, int(cx + k * 3), int(cy - 2), Color("ffffff"))
					_p(img, int(cx + k * 3 + 1), int(cy - 1), body.lightened(0.3))
			"glow":
				for k in range(-3, 4):
					_p(img, int(cx + k * 3), int(cy + 2), fin)
				_r(img, int(cx - 3), int(cy - 2), 4, 1, fin.lightened(0.3))
			"prism":
				var bands := [Color("ff6a6a"), Color("ffd84a"), Color("7fe07f"), Color("4fc3e8"), Color("b48cff")]
				for k in bands.size():
					_r(img, int(cx - 6 + k * 3), int(cy - 3), 2, 4, bands[k])
			"mirror":
				for k in range(-4, 5, 2):
					_r(img, int(cx + k * 2), int(cy - 2), 2, 2, Color("ffffff"))
					_p(img, int(cx + k * 2 + 1), int(cy), body.darkened(0.25))
			"aurora":
				for x in range(int(cx - rx + 2), int(cx + rx - 2)):
					var yy := int(cy - 1 + sin(x * 0.8) * 1.5)
					_p(img, x, yy, Color("e04ab0") if x % 3 else Color("ffffff"))
			"sunbeam":
				for k in range(-3, 4):
					_p(img, int(cx + k * 2), int(cy - 2 + absi(k) % 2), Color("fff6d0"))
				_r(img, int(cx - 6), int(cy - 4), 10, 1, Color("ff8a3d"))
		if art.get("shine", false):
			_r(img, int(cx - 5), int(cy - 4), 8, 1, Color("ffffff"))
		if not art.get("no_eye", false):
			_r(img, int(cx + rx - 4), int(cy - 2), 2, 2, Color("1e1520"))
			_p(img, int(cx + rx - 4), int(cy - 2), Color("ffffff"))
		else:
			_p(img, int(cx + rx - 4), int(cy - 2), body.darkened(0.15))
		_outline(img)
		return _tex(img))

func _crab_icon(art: Dictionary) -> Texture2D:
	var img := _new(28, 18)
	var shell := Color(art.get("body", "#8a6a5a"))
	var gem := Color(art.get("belly", "#b48cff"))
	var leg := Color(art.get("fin", "#5a4038"))
	for i in 3:
		_r(img, 4 + i * 2, 11 + i, 4, 1, leg)
		_r(img, 20 - i * 2, 11 + i, 4, 1, leg)
	_ell(img, 14, 10, 8, 5, shell)
	_ell(img, 14, 8, 6, 3, shell.lightened(0.15))
	# geode opening on the shell
	_ell(img, 14, 8, 3.5, 2.2, gem.darkened(0.3))
	_ell(img, 14, 8, 2.5, 1.5, gem)
	_p(img, 13, 7, Color("ffffff"))
	# claws
	_ell(img, 4, 6, 3, 2.5, shell)
	_ell(img, 24, 6, 3, 2.5, shell)
	_r(img, 4, 4, 1, 2, Color("1e1520"))
	_r(img, 24, 4, 1, 2, Color("1e1520"))
	_r(img, 11, 4, 1, 2, Color("1e1520")); _r(img, 17, 4, 1, 2, Color("1e1520"))
	_outline(img)
	return _tex(img)

func _chest_icon(kind := "wood") -> Texture2D:
	var img := _new(26, 20)
	var body := Color("7a4e2d"); var lid := Color("8a5a35"); var band := Color("d4a24c"); var lock := Color("f5d061"); var moss := Color("5fa39a")
	if kind == "crystal":
		body = Color("3a3a6a"); lid = Color("4a4a8a"); band = Color("8ff0f0"); lock = Color("ff6ad5"); moss = Color("b48cff")
	_r(img, 2, 7, 22, 12, body); _r(img, 2, 7, 22, 1, body.lightened(0.2))
	_r(img, 3, 2, 20, 6, lid); _r(img, 3, 2, 20, 1, lid.lightened(0.25))
	_r(img, 2, 8, 22, 2, band); _r(img, 6, 2, 2, 17, band); _r(img, 18, 2, 2, 17, band)
	_r(img, 11, 9, 4, 4, lock); _p(img, 12, 11, Color("1e1520"))
	_p(img, 4, 16, moss); _p(img, 5, 15, moss); _p(img, 21, 5, moss)
	if kind == "crystal":
		_r(img, 9, 0, 2, 3, Color("8ff0f0")); _r(img, 15, 0, 2, 2, Color("b48cff")); _p(img, 12, 1, Color("ffffff"))
	_outline(img)
	return _tex(img)

# Soft radial texture for PointLight2D.
func light_tex() -> Texture2D:
	return _cached("light", func():
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.45))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 256
		t.height = 256
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		return t)
