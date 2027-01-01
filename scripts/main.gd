extends Node
## Root scene: owns the synthwave background, the CRT filter and whichever
## screen (menu, game, designer) is showing.

const SCREENS := {
	"menu": "res://scenes/menu.tscn",
	"game": "res://scenes/game.tscn",
	"designer": "res://scenes/designer.tscn",
}

var _screen_root: Node
var _current: Node
var _crt_rect: ColorRect


func _ready() -> void:
	Game.main = self
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_mat := ShaderMaterial.new()
	bg_mat.shader = load("res://shaders/synthwave.gdshader")
	bg.material = bg_mat
	bg_layer.add_child(bg)
	Game.bg_material = bg_mat

	_screen_root = Node.new()
	_screen_root.name = "Screen"
	add_child(_screen_root)

	var crt_layer := CanvasLayer.new()
	crt_layer.layer = 100
	add_child(crt_layer)
	_crt_rect = ColorRect.new()
	_crt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var crt_mat := ShaderMaterial.new()
	crt_mat.shader = load("res://shaders/crt.gdshader")
	_crt_rect.material = crt_mat
	crt_layer.add_child(_crt_rect)
	Game.crt_material = crt_mat
	set_crt_visible(Game.crt_enabled)

	get_window().files_dropped.connect(_on_files_dropped)
	Sfx.play_music()
	show_screen("menu")


func show_screen(screen: String, data := {}) -> void:
	if _current:
		_current.queue_free()
		_screen_root.remove_child(_current)
	var scene: PackedScene = load(SCREENS[screen])
	_current = scene.instantiate()
	if _current.has_method("configure"):
		_current.configure(data)
	_screen_root.add_child(_current)


func set_crt_visible(on: bool) -> void:
	_crt_rect.visible = on


## Dropping a picture anywhere opens it in the head designer.
func _on_files_dropped(files: PackedStringArray) -> void:
	for f in files:
		if f.get_extension().to_lower() in Game.IMAGE_EXTS:
			if _current and _current.has_method("load_image_file"):
				_current.load_image_file(f)
			else:
				show_screen("designer", {"image_file": f})
			return
