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
			return _chest_icon()
		var art: Dictionary = f.get("art", {})
		var body := Color(art.get("body", "#999999"))
		var belly := Color(art.get("belly", "#dddddd"))
		var fin := Color(art.get("fin", "#666666"))
		var pattern: String = art.get("pattern", "none")
		var ln: float = art.get("len", 1.0)
		var img := _new(32, 18)
		var rx := 9.0 + 3.0 * ln
		var cx := 18.0
		var cy := 9.0
		# tail
		for i in 6:
			_r(img, int(cx - rx) - 5 + i, int(cy - 1 - i * 0.8), 1, int(2 + i * 1.6), fin)
		# fins
		for i in 5:
			_r(img, int(cx - 3 + i), int(cy - 5 - (4 - i) * 0.6), 2, 2, fin)
		_r(img, int(cx), int(cy + 3), 3, 3, fin)
		_ell(img, cx, cy, rx, 4.6, body)
		for y in range(int(cy) + 1, int(cy) + 5):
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
			"sunbeam":
				for k in range(-3, 4):
					_p(img, int(cx + k * 2), int(cy - 2 + absi(k) % 2), Color("fff6d0"))
				_r(img, int(cx - 6), int(cy - 4), 10, 1, Color("ff8a3d"))
		_r(img, int(cx + rx - 4), int(cy - 2), 2, 2, Color("1e1520"))
		_p(img, int(cx + rx - 4), int(cy - 2), Color("ffffff"))
		_outline(img)
		return _tex(img))

func _chest_icon() -> Texture2D:
	var img := _new(26, 20)
	_r(img, 2, 7, 22, 12, Color("7a4e2d")); _r(img, 2, 7, 22, 1, Color("9a6a3e"))
	_r(img, 3, 2, 20, 6, Color("8a5a35")); _r(img, 3, 2, 20, 1, Color("b07a48"))
	_r(img, 2, 8, 22, 2, Color("d4a24c")); _r(img, 6, 2, 2, 17, Color("d4a24c")); _r(img, 18, 2, 2, 17, Color("d4a24c"))
	_r(img, 11, 9, 4, 4, Color("f5d061")); _p(img, 12, 11, Color("3a2416"))
	_p(img, 4, 16, Color("5fa39a")); _p(img, 5, 15, Color("5fa39a")); _p(img, 21, 5, Color("5fa39a"))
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
