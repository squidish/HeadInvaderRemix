extends Control
## Title screen and head picker: browse heads with a live puppet preview.

var _preview: Head
var _preview_holder: Node2D
var _name: Label
var _tagline: Label
var _info: Label
var _counter: Label
var _edit_button: Button
var _t := 0.0
var _title: Label


func _ready() -> void:
	theme = Game.theme
	Game.fight_def = null

	_title = Label.new()
	_title.text = "HEAD INVADER"
	_title.label_settings = UiTheme.neon(Game.title_font, 76, Color(1.0, 0.95, 1.0), UiTheme.PINK)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.position = Vector2(0, 18)
	_title.size = Vector2(1280, 100)
	_title.pivot_offset = Vector2(640, 50)
	add_child(_title)
	var remix := Label.new()
	remix.text = "R E M I X"
	remix.label_settings = UiTheme.neon(Game.title_font, 28, UiTheme.YELLOW, Color(1.0, 0.4, 0.0))
	remix.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	remix.position = Vector2(0, 108)
	remix.size = Vector2(1280, 40)
	add_child(remix)

	_preview_holder = Node2D.new()
	_preview_holder.position = Vector2(640, 330)
	add_child(_preview_holder)

	var left := _arrow_button("<", Vector2(330, 300), -1)
	var right := _arrow_button(">", Vector2(890, 300), 1)
	add_child(left)
	add_child(right)

	_name = Label.new()
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.position = Vector2(0, 478)
	_name.size = Vector2(1280, 50)
	add_child(_name)
	_tagline = _plain_label(Vector2(0, 526), 26, Color(1.0, 0.8, 0.95))
	_info = _plain_label(Vector2(0, 556), 24, Color(0.6, 0.95, 1.0))
	_counter = _plain_label(Vector2(0, 450), 22, Color(1, 1, 1, 0.5))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	row.position = Vector2(0, 600)
	row.size = Vector2(1280, 44)
	add_child(row)
	row.add_child(_button("FIGHT!  [Enter]", _fight))
	row.add_child(_button("New head  [N]", _new_head))
	_edit_button = _button("Edit head  [E]", _edit_head)
	row.add_child(_edit_button)

	var help := _plain_label(Vector2(0, 676), 22, Color(1, 1, 1, 0.55))
	help.text = "← → choose head    Drop a picture on the window to make it a head    C: CRT filter    F11: fullscreen"

	Game.heads_reloaded.connect(_refresh)
	_refresh()


func _arrow_button(text: String, pos: Vector2, step: int) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(60, 60)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 40)
	b.pressed.connect(func(): _browse(step))
	return b


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func _plain_label(pos: Vector2, size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = Vector2(1280, 30)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	add_child(l)
	return l


func _process(delta: float) -> void:
	_t += delta
	# A little glitch jitter on the title now and then.
	var glitching := fmod(_t, 3.7) < 0.12
	_title.position.x = randf_range(-6, 6) if glitching else 0.0
	_title.modulate = Color(1.3, 0.8, 1.3) if glitching else Color.WHITE
	if _preview:
		_preview.position.y = sin(_t * 1.4) * 8.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("move_left"):
		_browse(-1)
	elif event.is_action_pressed("move_right"):
		_browse(1)
	elif event.is_action_pressed("confirm") or event.is_action_pressed("fire"):
		_fight()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_N:
				_new_head()
			KEY_E:
				_edit_head()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.position.distance_to(_preview_holder.position) < 140.0:
			_fight()


func _browse(step: int) -> void:
	if Game.heads.is_empty():
		return
	Game.selected_index = wrapi(Game.selected_index + step, 0, Game.heads.size())
	Sfx.play("blip")
	_refresh()


func _refresh() -> void:
	if _preview:
		_preview.queue_free()
		_preview = null
	var def := Game.selected_head()
	if def == null or not def.is_valid():
		_name.text = "No heads found"
		_tagline.text = "Put a PNG in the heads folder, or press N to make one."
		_info.text = ""
		return
	_preview = Head.new()
	_preview_holder.add_child(_preview)
	# Previews are shown a bit smaller than in the fight.
	var d := def.duplicate_def()
	d.height = minf(def.height, 250.0)
	_preview.setup(d, null, true)
	_name.text = def.name.to_upper()
	_name.label_settings = UiTheme.neon(Game.title_font, 38, Color.WHITE, def.outline)
	_tagline.text = def.tagline
	var enraged := ""
	if def.enraged_movement != "" or def.enraged_attack != "":
		enraged = "   Enraged: %s / %s" % [
			def.enraged_movement if def.enraged_movement != "" else def.movement,
			def.enraged_attack if def.enraged_attack != "" else def.attack]
	var best := Game.best_score(def.id)
	_info.text = "HP %d   Moves: %s   Attack: %s%s%s" % [def.hp, def.movement, def.attack, enraged,
		("   Best: %d" % best) if best > 0 else ""]
	_counter.text = "%d / %d%s" % [Game.selected_index + 1, Game.heads.size(), "   (yours)" if def.user_made else ""]
	_edit_button.text = "Edit head  [E]" if def.user_made else "Remix head  [E]"


func _fight() -> void:
	var def := Game.selected_head()
	if def and def.is_valid():
		Sfx.play("select")
		Game.start_fight(def, "menu")


func _new_head() -> void:
	Sfx.play("select")
	Game.change_screen("designer", {"new": true})


func _edit_head() -> void:
	var def := Game.selected_head()
	if def:
		Sfx.play("select")
		Game.change_screen("designer", {"def": def})
