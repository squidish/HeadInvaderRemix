extends Control
## Head designer: load any picture, clean it up, drag the jaw and eyes into
## place, pick behaviours, watch the live puppet, test-fight it and save it.

var def: HeadDef
var _canvas: RigCanvas
var _preview_box: Control
var _preview: Head
var _preview_dirty := true
var _preview_timer := 0.0
var _status: Label
var _file_dialog: FileDialog
var _undo: Array[Image] = []
var _delete_button: Button
var _image_buttons: Array[Button] = []
var _tolerance: HSlider
var _building := false

var _name_edit: LineEdit
var _tagline_edit: LineEdit
var _hp: HSlider
var _speed: HSlider
var _size: HSlider
var _rate: HSlider
var _movement: OptionButton
var _attack: OptionButton
var _rage_movement: OptionButton
var _rage_attack: OptionButton
var _eye_style: OptionButton
var _hinge: OptionButton
var _tint: ColorPickerButton
var _outline: ColorPickerButton
var _shot: ColorPickerButton
var _move_info: Label
var _attack_info: Label


func configure(data: Dictionary) -> void:
	if data.get("keep", false) and Game.designer_def:
		def = Game.designer_def
	elif data.has("def"):
		var src: HeadDef = data["def"]
		def = src.duplicate_def()
		if not src.user_made:
			# Remixing a built-in head makes a new head of your own.
			def.id = ""
			def.user_made = false
			def.json_path = ""
			def.name = src.name + " Remix"
	else:
		def = HeadDef.new()
		def.name = "My Head"
		def.tagline = "Hand-made menace."
	if data.has("image_file"):
		call_deferred("load_image_file", data["image_file"])


func _ready() -> void:
	theme = Game.theme
	if def == null:
		configure({})
	Game.designer_def = def

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 16)
	margin.add_child(split)

	# Left: title, rig canvas, hints.
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(left)
	var title := Label.new()
	title.text = "HEAD DESIGNER"
	title.label_settings = UiTheme.neon(Game.title_font, 34, Color.WHITE, UiTheme.PINK)
	left.add_child(title)
	_canvas = RigCanvas.new()
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.changed.connect(_on_rig_changed)
	left.add_child(_canvas)
	var hint := Label.new()
	hint.text = "Drag the yellow JAW box over the mouth and chin; its pink dot is the hinge.\nDrag eyes to move them • right-click to add or remove an eye • mouse wheel on an eye to resize."
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	left.add_child(hint)
	var image_row := HBoxContainer.new()
	image_row.add_theme_constant_override("separation", 8)
	left.add_child(image_row)
	image_row.add_child(_btn("Load picture…", _open_file, false))
	image_row.add_child(_btn("Remove background", _remove_bg, true))
	_tolerance = HSlider.new()
	_tolerance.min_value = 0.02
	_tolerance.max_value = 0.5
	_tolerance.step = 0.01
	_tolerance.value = 0.15
	_tolerance.custom_minimum_size = Vector2(90, 0)
	_tolerance.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tolerance.tooltip_text = "How different a colour can be and still count as background"
	image_row.add_child(_tolerance)
	image_row.add_child(_btn("Circle crop", _circle, true))
	image_row.add_child(_btn("Pixelate", _pixelate, true))
	image_row.add_child(_btn("Undo", _undo_image, true))

	# Right: live preview and settings.
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	split.add_child(panel)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	panel.add_child(right)
	_preview_box = Control.new()
	_preview_box.custom_minimum_size = Vector2(400, 190)
	_preview_box.clip_contents = true
	right.add_child(_preview_box)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 4)
	scroll.add_child(form)

	_name_edit = LineEdit.new()
	_name_edit.text_changed.connect(func(t): def.name = t)
	_row(form, "Name", _name_edit)
	_tagline_edit = LineEdit.new()
	_tagline_edit.text_changed.connect(func(t): def.tagline = t)
	_row(form, "Tagline", _tagline_edit)
	_hp = _slider(form, "Hit points", 5, 300, 1, func(v): def.hp = int(v))
	_speed = _slider(form, "Speed", 40, 260, 5, func(v): def.speed = v)
	_size = _slider(form, "Size", 120, 380, 5, func(v): def.height = v)
	_movement = _options(form, "Movement", HeadDef.MOVEMENTS, func(v): def.movement = v)
	_move_info = _info(form)
	_attack = _options(form, "Attack", HeadDef.ATTACKS, func(v): def.attack = v)
	_attack_info = _info(form)
	_rate = _slider(form, "Attack rate", 0.3, 3.0, 0.05, func(v): def.attack_rate = v)
	var same: Array[String] = ["(same)"]
	_rage_movement = _options(form, "Enraged moves", same + HeadDef.MOVEMENTS, func(v): def.enraged_movement = "" if v == "(same)" else v)
	_rage_attack = _options(form, "Enraged attack", same + HeadDef.ATTACKS, func(v): def.enraged_attack = "" if v == "(same)" else v)
	_eye_style = _options(form, "Eyes", HeadDef.EYE_STYLES, func(v): def.eye_style = v)
	_hinge = _options(form, "Jaw hinge", HeadDef.HINGES, func(v): def.hinge = v)
	_tint = _color(form, "Tint", func(c): def.tint = c)
	_outline = _color(form, "Outline glow", func(c): def.outline = c)
	_shot = _color(form, "Shot colour", func(c): def.shot_color = c)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	right.add_child(buttons)
	buttons.add_child(_btn("Test fight", _test_fight, true))
	buttons.add_child(_btn("Save", _save, true))
	_delete_button = _btn("Delete", _delete, false)
	buttons.add_child(_delete_button)
	buttons.add_child(_btn("Back", _back, false))
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(400, 0)
	_status.add_theme_font_size_override("font_size", 22)
	_status.add_theme_color_override("font_color", UiTheme.YELLOW)
	right.add_child(_status)

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.use_native_dialog = true
	_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"])
	_file_dialog.file_selected.connect(load_image_file)
	add_child(_file_dialog)

	_sync_form()
	_canvas.set_def(def)


func _process(delta: float) -> void:
	_preview_timer -= delta
	if _preview_dirty and _preview_timer <= 0.0:
		_rebuild_preview()
	if _preview:
		_preview.position = _preview_box.size * 0.5 + Vector2(0, 10)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("back"):
		_back()


# --- Form helpers ------------------------------------------------------------

func _row(parent: Control, label: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(150, 0)
	l.clip_text = true
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.custom_minimum_size.x = 200
	row.add_child(control)
	parent.add_child(row)


func _slider(parent: Control, label: String, lo: float, hi: float, step: float, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(54, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v):
		value_label.text = str(int(v)) if step >= 1.0 else "%.2f" % v
		if not _building:
			cb.call(v)
			_changed())
	var box := HBoxContainer.new()
	box.add_child(s)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(value_label)
	_row(parent, label, box)
	return s


func _options(parent: Control, label: String, items: Array, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(it)
	o.item_selected.connect(func(i):
		if not _building:
			cb.call(items[i])
			_changed())
	_row(parent, label, o)
	return o


func _color(parent: Control, label: String, cb: Callable) -> ColorPickerButton:
	var c := ColorPickerButton.new()
	c.custom_minimum_size = Vector2(0, 30)
	c.edit_alpha = false
	c.color_changed.connect(func(col):
		if not _building:
			cb.call(col)
			_changed())
	_row(parent, label, c)
	return c


func _info(parent: Control) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(380, 0)
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0, 0.75))
	parent.add_child(l)
	return l


func _btn(text: String, cb: Callable, needs_image: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	if needs_image:
		_image_buttons.append(b)
	return b


func _select(o: OptionButton, value: String) -> void:
	for i in o.item_count:
		if o.get_item_text(i) == value:
			o.select(i)
			return
	o.select(0)


func _sync_form() -> void:
	_building = true
	_name_edit.text = def.name
	_tagline_edit.text = def.tagline
	_hp.value = def.hp
	_speed.value = def.speed
	_size.value = def.height
	_rate.value = def.attack_rate
	_select(_movement, def.movement)
	_select(_attack, def.attack)
	_select(_rage_movement, def.enraged_movement if def.enraged_movement != "" else "(same)")
	_select(_rage_attack, def.enraged_attack if def.enraged_attack != "" else "(same)")
	_select(_eye_style, def.eye_style)
	_select(_hinge, def.hinge)
	_tint.color = def.tint
	_outline.color = def.outline
	_shot.color = def.shot_color
	_building = false
	_update_buttons()
	_update_info()


func _update_info() -> void:
	_move_info.text = HeadDef.MOVEMENT_INFO.get(def.movement, "")
	_attack_info.text = HeadDef.ATTACK_INFO.get(def.attack, "")


func _update_buttons() -> void:
	var has_image := def.get_texture() != null
	for b in _image_buttons:
		b.disabled = not has_image
	_delete_button.disabled = not (def.user_made and def.json_path != "")


func _changed() -> void:
	_preview_dirty = true
	_preview_timer = 0.12
	_update_info()
	_canvas.queue_redraw()


func _on_rig_changed() -> void:
	_preview_dirty = true
	_preview_timer = 0.05


func _rebuild_preview() -> void:
	_preview_dirty = false
	if _preview:
		_preview.queue_free()
		_preview = null
	if def.get_texture() == null:
		return
	var d := def.duplicate_def()
	d.height = minf(170.0, def.height)
	_preview = Head.new()
	_preview_box.add_child(_preview)
	_preview.setup(d, null, true)
	_preview.position = _preview_box.size * 0.5


# --- Pictures ----------------------------------------------------------------

func _open_file() -> void:
	if OS.has_feature("web"):
		_say("Loading files isn't supported in the browser build yet.")
		return
	_file_dialog.popup_centered_ratio(0.7)


func load_image_file(path: String) -> void:
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		_say("Couldn't read that picture.")
		return
	_set_image(ImageTools.normalize(img), true)
	if def.name == "My Head" or def.name == "":
		def.name = path.get_file().get_basename().replace("_", " ").capitalize()
		_name_edit.text = def.name
	_say("Loaded %s. Now drag the jaw and eyes into place." % path.get_file())


func _set_image(img: Image, reset_undo: bool) -> void:
	if reset_undo:
		_undo.clear()
	elif def.get_image():
		_undo.append(def.get_image())
		if _undo.size() > 10:
			_undo.pop_front()
	def.set_image(img)
	_canvas.set_def(def)
	_update_buttons()
	_changed()


func _remove_bg() -> void:
	_say("Removing background…")
	await get_tree().process_frame
	_set_image(ImageTools.remove_background(def.get_image(), _tolerance.value), false)
	_say("Background removed. Too much or too little? Undo and move the slider.")


func _circle() -> void:
	_set_image(ImageTools.crop_circle(def.get_image()), false)


func _pixelate() -> void:
	_set_image(ImageTools.pixelate(def.get_image()), false)


func _undo_image() -> void:
	if _undo.is_empty():
		return
	def.set_image(_undo.pop_back())
	_canvas.set_def(def)
	_changed()


# --- Actions -----------------------------------------------------------------

func _test_fight() -> void:
	if def.get_texture() == null:
		return
	Game.designer_def = def
	var d := def.duplicate_def()
	Game.start_fight(d, "designer")


func _save() -> void:
	if def.get_texture() == null:
		return
	if def.name.strip_edges() == "":
		def.name = "My Head"
	var id := Game.save_user_head(def)
	def.id = id
	def.user_made = true
	def.json_path = Game.USER_HEADS_DIR.path_join(id + ".json")
	def.image_path = Game.USER_HEADS_DIR.path_join(id + ".png")
	_update_buttons()
	Sfx.play("select")
	_say("Saved! Find it in the head picker. (%s)" % ProjectSettings.globalize_path(def.json_path))


func _delete() -> void:
	var dlg := ConfirmationDialog.new()
	dlg.dialog_text = "Delete \"%s\" for good?" % def.name
	dlg.confirmed.connect(func():
		Game.delete_user_head(def)
		Game.designer_def = null
		Game.change_screen("menu"))
	add_child(dlg)
	dlg.popup_centered()


func _back() -> void:
	Game.designer_def = null
	Game.change_screen("menu")


func _say(text: String) -> void:
	_status.text = text
