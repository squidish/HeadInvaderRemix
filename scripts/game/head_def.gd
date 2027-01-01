class_name HeadDef
extends RefCounted
## Everything that describes one head: its picture, how its face is rigged
## (jaw, eyes) and how it behaves. Loaded from / saved to a small JSON file
## that sits next to the picture. Every field is optional.

const MOVEMENTS: Array[String] = ["march", "sine", "teleport", "orbit", "dive", "bounce"]
const ATTACKS: Array[String] = ["none", "spit", "spray", "laser", "minis", "rain"]
const EYE_STYLES: Array[String] = ["googly", "pupils", "none"]
const HINGES: Array[String] = ["left", "center", "right"]

const MOVEMENT_INFO := {
	"march": "Classic invader: side to side, drops and speeds up at each edge.",
	"sine": "Marches while bobbing up and down like a buoy.",
	"teleport": "Glitches out and blinks to a new spot every few seconds.",
	"orbit": "Circles around a point that drifts down the screen.",
	"dive": "Hovers, then swoops at you and backs off.",
	"bounce": "Bounces around the screen like an old DVD logo.",
}
const ATTACK_INFO := {
	"none": "Doesn't fight back. Just looms.",
	"spit": "Spits a blob at you from its mouth.",
	"spray": "Sprays a fan of five blobs.",
	"laser": "Charges up and fires eye lasers straight down.",
	"minis": "Spits out little copies of itself that chase you.",
	"rain": "Shakes loose chunks of itself that rain from the sky.",
}

var id := ""
var name := "Mystery Head"
var tagline := ""
var image_path := ""
var hp := 80
var speed := 110.0
var height := 260.0
var movement := "march"
var attack := "spit"
var attack_rate := 1.0
## Jaw rectangle, as fractions (0..1) of the picture's width and height.
var jaw := Rect2(0.3, 0.62, 0.4, 0.3)
var hinge := "center"
## Eye centres, as fractions of the picture's width and height.
var eyes: Array[Vector2] = [Vector2(0.38, 0.4), Vector2(0.62, 0.4)]
## Eye radius, as a fraction of the picture's width.
var eye_size := 0.07
var eye_style := "googly"
var tint := Color.WHITE
var outline := Color(0.0, 0.95, 1.0)
var shot_color := Color(1.0, 0.3, 0.8)
## At half health the head can switch behaviour. Empty = keep the same.
var enraged_movement := ""
var enraged_attack := ""
var enraged_speed_mult := 1.4
var enraged_rate_mult := 1.6

var user_made := false
var json_path := ""

var _texture: Texture2D
var _image: Image


static func from_dict(d: Dictionary, base_dir: String) -> HeadDef:
	var h := HeadDef.new()
	h.name = str(d.get("name", h.name))
	h.tagline = str(d.get("tagline", ""))
	var img := str(d.get("image", ""))
	if img != "":
		h.image_path = img if (img.is_absolute_path() or img.begins_with("res://") or img.begins_with("user://")) else base_dir.path_join(img)
	h.hp = clampi(int(d.get("hp", h.hp)), 1, 999)
	h.speed = float(d.get("speed", h.speed))
	h.height = clampf(float(d.get("height", h.height)), 60.0, 500.0)
	h.movement = _pick(d.get("movement", h.movement), MOVEMENTS, h.movement)
	h.attack = _pick(d.get("attack", h.attack), ATTACKS, h.attack)
	h.attack_rate = clampf(float(d.get("attack_rate", h.attack_rate)), 0.1, 5.0)
	if d.get("jaw") is Dictionary:
		var j: Dictionary = d["jaw"]
		var l := float(j.get("left", 0.3))
		var t := float(j.get("top", 0.62))
		var r := float(j.get("right", 0.7))
		var b := float(j.get("bottom", 0.92))
		h.jaw = Rect2(l, t, maxf(r - l, 0.02), maxf(b - t, 0.02))
	h.hinge = _pick(d.get("hinge", h.hinge), HINGES, h.hinge)
	if d.get("eyes") is Array:
		var list: Array[Vector2] = []
		for e in d["eyes"]:
			if e is Array and e.size() >= 2:
				list.append(Vector2(float(e[0]), float(e[1])))
		h.eyes = list
	h.eye_size = clampf(float(d.get("eye_size", h.eye_size)), 0.01, 0.3)
	h.eye_style = _pick(d.get("eye_style", h.eye_style), EYE_STYLES, h.eye_style)
	h.tint = _color(d.get("tint"), h.tint)
	h.outline = _color(d.get("outline"), h.outline)
	h.shot_color = _color(d.get("shot_color"), h.shot_color)
	if d.get("enraged") is Dictionary:
		var e: Dictionary = d["enraged"]
		h.enraged_movement = _pick(e.get("movement", ""), MOVEMENTS, "")
		h.enraged_attack = _pick(e.get("attack", ""), ATTACKS, "")
		h.enraged_speed_mult = float(e.get("speed_mult", h.enraged_speed_mult))
		h.enraged_rate_mult = float(e.get("attack_rate_mult", h.enraged_rate_mult))
	return h


func to_dict(image_name: String) -> Dictionary:
	var eye_list := []
	for e in eyes:
		eye_list.append([snappedf(e.x, 0.001), snappedf(e.y, 0.001)])
	return {
		"name": name,
		"tagline": tagline,
		"image": image_name,
		"hp": hp,
		"speed": snappedf(speed, 1.0),
		"height": snappedf(height, 1.0),
		"movement": movement,
		"attack": attack,
		"attack_rate": snappedf(attack_rate, 0.01),
		"jaw": {
			"left": snappedf(jaw.position.x, 0.001),
			"top": snappedf(jaw.position.y, 0.001),
			"right": snappedf(jaw.end.x, 0.001),
			"bottom": snappedf(jaw.end.y, 0.001),
		},
		"hinge": hinge,
		"eyes": eye_list,
		"eye_size": snappedf(eye_size, 0.001),
		"eye_style": eye_style,
		"tint": "#" + tint.to_html(false),
		"outline": "#" + outline.to_html(false),
		"shot_color": "#" + shot_color.to_html(false),
		"enraged": {
			"movement": enraged_movement,
			"attack": enraged_attack,
			"speed_mult": snappedf(enraged_speed_mult, 0.01),
			"attack_rate_mult": snappedf(enraged_rate_mult, 0.01),
		},
	}


func duplicate_def() -> HeadDef:
	var h := HeadDef.from_dict(to_dict(image_path), "")
	h.id = id
	h.user_made = user_made
	h.json_path = json_path
	h._texture = _texture
	h._image = _image
	return h


## Replace the picture with an in-memory image (used by the designer).
func set_image(img: Image) -> void:
	_image = img
	_texture = ImageTexture.create_from_image(img)


func get_texture() -> Texture2D:
	if _texture == null:
		_load()
	return _texture


func get_image() -> Image:
	if _image == null:
		_load()
	return _image


func is_valid() -> bool:
	return get_texture() != null


func _load() -> void:
	if image_path == "":
		return
	if image_path.begins_with("res://") and ResourceLoader.exists(image_path):
		_texture = load(image_path)
		if _texture:
			_image = _texture.get_image()
			if _image and _image.is_compressed():
				_image.decompress()
		return
	var img := Image.load_from_file(image_path)
	if img == null or img.is_empty():
		push_warning("Could not load head image: " + image_path)
		return
	img.convert(Image.FORMAT_RGBA8)
	set_image(img)


static func _pick(value, allowed: Array[String], fallback: String) -> String:
	var s := str(value).to_lower().strip_edges()
	return s if s in allowed else fallback


static func _color(value, fallback: Color) -> Color:
	if value is String and Color.html_is_valid(value):
		return Color.html(value)
	return fallback
