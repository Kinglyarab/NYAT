extends Node
# Baked art lookup (autoload "Art"). Reads assets/art/meta.json, written by
# tools/art/gen_art.py. To swap in real art, replace a PNG and keep its anchor.

var meta: Dictionary = {}
var _tex: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open("res://assets/art/meta.json", FileAccess.READ)
	if f == null:
		push_error("Missing assets/art/meta.json - run tools/art/gen_art.py")
		return
	meta = JSON.parse_string(f.get_as_text())

func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load("res://assets/art/%s.png" % name)
	return _tex[name]

func sprite(name: String) -> Dictionary:
	return meta.get("sprites", {}).get(name, {})

func anchor(name: String) -> Vector2:
	var a: Array = sprite(name).get("anchor", [0, 0])
	return Vector2(a[0], a[1])

func footprint(name: String) -> Vector2:
	var fp: Array = sprite(name).get("footprint", [0, 0])
	return Vector2(fp[0], fp[1])

# Light position relative to the sprite's anchor, or null if the sprite has no light.
func light_offset(name: String) -> Variant:
	var s := sprite(name)
	if not s.has("light"):
		return null
	return Vector2(s["light"][0], s["light"][1]) - anchor(name)

# Art density. 1.0 = one texture pixel per world unit (older art). 0.5 = double density
# (meta "scale"): twice the detail at the same size on screen.
func density(name: String) -> float:
	return float(sprite(name).get("scale", 1.0))

var _crisp: ShaderMaterial

func apply_density(s: Sprite2D, name: String) -> float:
	var k := density(name)
	s.scale = Vector2(k, k)
	if k != 1.0:
		if _crisp == null:
			_crisp = ShaderMaterial.new()
			_crisp.shader = load("res://shaders/crisp.gdshader")
		s.material = _crisp
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return k

# Shows a character frame with its feet on the node's origin. `raise` is in world px.
func pose(s: Sprite2D, name: String, flip: bool, raise := 0.0) -> void:
	s.texture = tex(name)
	var k := apply_density(s, name)
	var a := anchor(name)
	s.flip_h = flip
	s.offset = -a
	if flip:
		s.offset.x = -(s.texture.get_width() - a.x)
	s.offset.y -= raise / k

func room(name: String) -> Dictionary:
	return meta.get("rooms", {}).get(name, {})
