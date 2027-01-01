extends Node
## Global state: the head library, the selected head, high scores, fonts and
## theme, input actions and switching between screens.

signal heads_reloaded

const USER_HEADS_DIR := "user://heads"
const IMAGE_EXTS: Array[String] = ["png", "jpg", "jpeg", "webp"]

var heads: Array[HeadDef] = []
var selected_index := 0
## The head the next fight uses (may be an unsaved one from the designer).
var fight_def: HeadDef
## Where the game screen returns to: "menu" or "designer".
var return_screen := "menu"
var designer_def: HeadDef

var crt_enabled := true
var main: Node
var bg_material: ShaderMaterial
var crt_material: ShaderMaterial

var title_font: Font
var mono_font: Font
var theme: Theme

var _scores := ConfigFile.new()
const SCORES_PATH := "user://scores.cfg"


func _ready() -> void:
	_setup_input()
	title_font = load("res://assets/fonts/Audiowide.ttf")
	mono_font = load("res://assets/fonts/VT323.ttf")
	theme = UiTheme.build(mono_font)
	_scores.load(SCORES_PATH)
	DirAccess.make_dir_recursive_absolute(USER_HEADS_DIR)
	reload_heads()


# --- Screens -----------------------------------------------------------------

func change_screen(screen: String, data := {}) -> void:
	if main:
		main.show_screen(screen, data)


func start_fight(def: HeadDef, from_screen := "menu") -> void:
	fight_def = def
	return_screen = from_screen
	change_screen("game")


# --- Head library ------------------------------------------------------------

## Every folder that is scanned for heads. Drop a PNG (and optionally a JSON
## file with the same name) in any of them.
func head_dirs() -> Array[String]:
	var dirs: Array[String] = ["res://heads", USER_HEADS_DIR]
	if not OS.has_feature("editor"):
		dirs.append(OS.get_executable_path().get_base_dir().path_join("heads"))
	return dirs


func reload_heads(select_id := "") -> void:
	var previous_id := select_id
	if previous_id == "" and not heads.is_empty():
		previous_id = selected_head().id
	heads.clear()
	var seen := {}
	for dir in head_dirs():
		for def in _scan_dir(dir):
			if seen.has(def.id):
				continue
			seen[def.id] = true
			heads.append(def)
	selected_index = 0
	for i in heads.size():
		if heads[i].id == previous_id:
			selected_index = i
	heads_reloaded.emit()


func selected_head() -> HeadDef:
	if heads.is_empty():
		return null
	return heads[clampi(selected_index, 0, heads.size() - 1)]


func _scan_dir(dir: String) -> Array[HeadDef]:
	var found: Array[HeadDef] = []
	if not DirAccess.dir_exists_absolute(dir):
		return found
	var names := {}
	for f in DirAccess.get_files_at(dir):
		# Exported games list imported files as "name.png.import"/".remap".
		f = f.trim_suffix(".import").trim_suffix(".remap")
		names[f] = true
	var jsons: Array[String] = []
	var images: Array[String] = []
	for f in names.keys():
		var ext: String = f.get_extension().to_lower()
		if ext == "json":
			jsons.append(f)
		elif ext in IMAGE_EXTS:
			images.append(f)
	jsons.sort()
	images.sort()
	var claimed := {}
	for f in jsons:
		var path := dir.path_join(f)
		var text := FileAccess.get_file_as_string(path)
		var data = JSON.parse_string(text)
		if not data is Dictionary:
			push_warning("Skipping head file that isn't valid JSON: " + path)
			continue
		var def := HeadDef.from_dict(data, dir)
		if def.image_path == "":
			# No "image" given: look for a picture with the same name.
			for img in images:
				if img.get_basename() == f.get_basename():
					def.image_path = dir.path_join(img)
		def.id = f.get_basename()
		def.json_path = path
		def.user_made = not dir.begins_with("res://")
		if def.image_path != "":
			claimed[def.image_path.get_file()] = true
			found.append(def)
	# Pictures without a JSON file still become heads, with default settings.
	for img in images:
		if claimed.has(img):
			continue
		var def := HeadDef.new()
		def.id = img.get_basename()
		def.name = img.get_basename().replace("_", " ").replace("-", " ").capitalize()
		def.tagline = "Fresh from the heads folder."
		def.image_path = dir.path_join(img)
		def.user_made = not dir.begins_with("res://")
		found.append(def)
	return found


## Saves a designed head (picture + JSON) into the user heads folder.
## Returns the new head's id.
func save_user_head(def: HeadDef) -> String:
	var slug := def.id
	if slug == "" or not def.user_made:
		slug = _slugify(def.name)
		var base := slug
		var n := 2
		while FileAccess.file_exists(USER_HEADS_DIR.path_join(slug + ".json")) or _builtin_id(slug):
			slug = "%s_%d" % [base, n]
			n += 1
	var img_name := slug + ".png"
	var img := def.get_image()
	if img:
		img.save_png(USER_HEADS_DIR.path_join(img_name))
	var f := FileAccess.open(USER_HEADS_DIR.path_join(slug + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(def.to_dict(img_name), "  "))
	f.close()
	reload_heads(slug)
	return slug


func delete_user_head(def: HeadDef) -> void:
	if not def.user_made or def.json_path == "":
		return
	var img := def.image_path
	DirAccess.remove_absolute(def.json_path)
	if img != "" and img.begins_with(USER_HEADS_DIR):
		DirAccess.remove_absolute(img)
	reload_heads()


func _builtin_id(slug: String) -> bool:
	for h in heads:
		if h.id == slug and not h.user_made:
			return true
	return false


func _slugify(s: String) -> String:
	var out := ""
	for c in s.to_lower():
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
		elif not out.ends_with("_"):
			out += "_"
	out = out.strip_edges().trim_prefix("_").trim_suffix("_")
	return out if out != "" else "my_head"


# --- Scores ------------------------------------------------------------------

func best_score(head_id: String) -> int:
	return int(_scores.get_value("best", head_id, 0))


## Returns true if this is a new best.
func submit_score(head_id: String, score: int) -> bool:
	if score <= best_score(head_id):
		return false
	_scores.set_value("best", head_id, score)
	_scores.save(SCORES_PATH)
	return true


# --- CRT filter --------------------------------------------------------------

func set_crt(on: bool) -> void:
	crt_enabled = on
	if main:
		main.set_crt_visible(on)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_crt"):
		set_crt(not crt_enabled)
	elif event.is_action_pressed("fullscreen"):
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


# --- Input -------------------------------------------------------------------

func _setup_input() -> void:
	_action("move_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_action("move_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_action("fire", [KEY_SPACE, KEY_Z], [JOY_BUTTON_A], [])
	_action("pause", [KEY_P], [JOY_BUTTON_START], [])
	_action("back", [KEY_ESCAPE], [JOY_BUTTON_B], [])
	_action("confirm", [KEY_ENTER, KEY_KP_ENTER], [JOY_BUTTON_A], [])
	_action("toggle_crt", [KEY_C], [], [])
	_action("fullscreen", [KEY_F11], [], [])


func _action(action: String, keys: Array, buttons: Array, axes: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.3)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	for a in axes:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = a[1]
		InputMap.action_add_event(action, e)
