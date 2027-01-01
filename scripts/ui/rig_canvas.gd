class_name RigCanvas
extends Control
## Shows a head's picture and lets you drag its rig around:
## the jaw box (move it, or drag its edges/corners) and the eyes.
## Right-click adds an eye (or removes the one under the cursor);
## the mouse wheel over an eye resizes the eyes.

signal changed

const HANDLE := 10.0

var def: HeadDef
var _drag := ""
var _drag_eye := -1
var _drag_offset := Vector2.ZERO
var _hover := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func set_def(d: HeadDef) -> void:
	def = d
	queue_redraw()


## Where the picture is drawn, fitted inside the control.
func image_rect() -> Rect2:
	if def == null or def.get_texture() == null:
		return Rect2()
	var ts := Vector2(def.get_texture().get_size())
	var avail := size - Vector2(40, 40)
	var k := minf(avail.x / ts.x, avail.y / ts.y)
	var s := ts * k
	return Rect2((size - s) * 0.5, s)


func _to_frac(p: Vector2) -> Vector2:
	var r := image_rect()
	return ((p - r.position) / r.size).clamp(Vector2.ZERO, Vector2.ONE)


func _to_screen(f: Vector2) -> Vector2:
	var r := image_rect()
	return r.position + f * r.size


func _jaw_screen() -> Rect2:
	var r := image_rect()
	return Rect2(r.position + def.jaw.position * r.size, def.jaw.size * r.size)


func _eye_radius_screen() -> float:
	return def.eye_size * image_rect().size.x


func _draw() -> void:
	# Checkerboard so transparency is visible.
	var cell := 16.0
	for y in int(size.y / cell) + 1:
		for x in int(size.x / cell) + 1:
			var c := Color(0.09, 0.05, 0.13) if (x + y) % 2 == 0 else Color(0.06, 0.03, 0.09)
			draw_rect(Rect2(Vector2(x, y) * cell, Vector2(cell, cell)), c)
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.CYAN.darkened(0.4), false, 2.0)
	if def == null or def.get_texture() == null:
		var font := get_theme_default_font()
		draw_string(font, Vector2(0, size.y * 0.5), "Drop a picture here, or press \"Load picture…\"",
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 30, Color(1, 1, 1, 0.6))
		return
	var r := image_rect()
	draw_texture_rect(def.get_texture(), r, false)

	var jr := _jaw_screen()
	var jaw_col := UiTheme.YELLOW
	draw_rect(jr, Color(jaw_col, 0.12))
	draw_rect(jr, jaw_col, false, 2.0 if _hover != "jaw" else 3.5)
	var font := get_theme_default_font()
	draw_string(font, jr.position + Vector2(6, 20), "JAW", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, jaw_col)
	for corner in [jr.position, Vector2(jr.end.x, jr.position.y), jr.end, Vector2(jr.position.x, jr.end.y)]:
		draw_rect(Rect2(corner - Vector2(5, 5), Vector2(10, 10)), jaw_col)
	# Hinge marker.
	var hinge := Vector2(jr.get_center().x, jr.position.y)
	if def.hinge == "left":
		hinge = jr.position
	elif def.hinge == "right":
		hinge = Vector2(jr.end.x, jr.position.y)
	draw_circle(hinge, 7.0, UiTheme.PINK)
	draw_arc(hinge, 12.0, 0, TAU, 20, UiTheme.PINK, 2.0)

	var er := _eye_radius_screen()
	for i in def.eyes.size():
		var c := _to_screen(def.eyes[i])
		var col := UiTheme.CYAN if _hover != "eye%d" % i else Color.WHITE
		draw_arc(c, er, 0, TAU, 32, col, 2.5)
		draw_line(c - Vector2(6, 0), c + Vector2(6, 0), col, 2.0)
		draw_line(c - Vector2(0, 6), c + Vector2(0, 6), col, 2.0)


func _hit(p: Vector2) -> String:
	if def == null or def.get_texture() == null:
		return ""
	var er := maxf(_eye_radius_screen(), 10.0)
	for i in def.eyes.size():
		if p.distance_to(_to_screen(def.eyes[i])) <= er:
			return "eye%d" % i
	var jr := _jaw_screen()
	var near_l := absf(p.x - jr.position.x) < HANDLE
	var near_r := absf(p.x - jr.end.x) < HANDLE
	var near_t := absf(p.y - jr.position.y) < HANDLE
	var near_b := absf(p.y - jr.end.y) < HANDLE
	var in_x := p.x > jr.position.x - HANDLE and p.x < jr.end.x + HANDLE
	var in_y := p.y > jr.position.y - HANDLE and p.y < jr.end.y + HANDLE
	if in_x and in_y:
		var edge := ""
		if near_t: edge += "t"
		if near_b: edge += "b"
		if near_l: edge += "l"
		if near_r: edge += "r"
		if edge != "":
			return "edge_" + edge
		return "jaw"
	return ""


func _gui_input(event: InputEvent) -> void:
	if def == null or def.get_texture() == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag = _hit(mb.position)
				if _drag.begins_with("eye"):
					_drag_eye = int(_drag.substr(3))
					_drag_offset = _to_screen(def.eyes[_drag_eye]) - mb.position
				elif _drag == "jaw":
					_drag_offset = _jaw_screen().position - mb.position
			else:
				_drag = ""
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var h := _hit(mb.position)
			if h.begins_with("eye"):
				def.eyes.remove_at(int(h.substr(3)))
			elif image_rect().has_point(mb.position) and def.eyes.size() < 6:
				def.eyes.append(_to_frac(mb.position))
			_changed()
			accept_event()
		elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if _hit(mb.position).begins_with("eye"):
				var k := 1.08 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.08
				def.eye_size = clampf(def.eye_size * k, 0.01, 0.3)
				_changed()
				accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _drag == "":
			var h := _hit(mm.position)
			if h != _hover:
				_hover = h
				queue_redraw()
			mouse_default_cursor_shape = _cursor_for(h)
			return
		_do_drag(mm.position)


func _do_drag(p: Vector2) -> void:
	if _drag.begins_with("eye") and _drag_eye >= 0 and _drag_eye < def.eyes.size():
		def.eyes[_drag_eye] = _to_frac(p + _drag_offset)
	elif _drag == "jaw":
		var f := _to_frac(p + _drag_offset)
		def.jaw.position = f.clamp(Vector2.ZERO, Vector2.ONE - def.jaw.size)
	elif _drag.begins_with("edge_"):
		var f := _to_frac(p)
		var l := def.jaw.position.x
		var t := def.jaw.position.y
		var r := def.jaw.end.x
		var b := def.jaw.end.y
		var e := _drag.substr(5)
		if "l" in e: l = minf(f.x, r - 0.03)
		if "r" in e: r = maxf(f.x, l + 0.03)
		if "t" in e: t = minf(f.y, b - 0.03)
		if "b" in e: b = maxf(f.y, t + 0.03)
		def.jaw = Rect2(l, t, r - l, b - t)
	_changed()


func _cursor_for(h: String) -> CursorShape:
	if h.begins_with("eye") or h == "jaw":
		return Control.CURSOR_MOVE
	if h.begins_with("edge_"):
		var e := h.substr(5)
		if e in ["tl", "br"]:
			return Control.CURSOR_FDIAGSIZE
		if e in ["tr", "bl"]:
			return Control.CURSOR_BDIAGSIZE
		if e in ["t", "b"]:
			return Control.CURSOR_VSIZE
		return Control.CURSOR_HSIZE
	return Control.CURSOR_CROSS


func _changed() -> void:
	queue_redraw()
	changed.emit()
