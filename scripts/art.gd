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

func room(name: String) -> Dictionary:
	return meta.get("rooms", {}).get(name, {})
