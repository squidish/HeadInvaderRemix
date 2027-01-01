class_name UiTheme
extends RefCounted
## Neon UI theme, built in code so there is no .tres file to keep in sync.

const CYAN := Color(0.0, 0.94, 1.0)
const PINK := Color(1.0, 0.17, 0.84)
const YELLOW := Color(1.0, 0.86, 0.25)
const BG := Color(0.05, 0.0, 0.1, 0.85)


static func build(font: Font) -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 24

	var normal := _box(BG, CYAN.darkened(0.3))
	var hover := _box(Color(0.12, 0.0, 0.22, 0.95), CYAN)
	var pressed := _box(Color(0.25, 0.0, 0.3, 0.95), PINK)
	var disabled := _box(Color(0.05, 0.05, 0.05, 0.6), Color(0.3, 0.3, 0.3))
	for type in ["Button", "OptionButton", "ColorPickerButton", "CheckBox"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("disabled", type, disabled)
		t.set_stylebox("focus", type, _box(Color(0, 0, 0, 0), PINK))
		t.set_color("font_color", type, Color(0.85, 1.0, 1.0))
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, YELLOW)
	t.set_stylebox("normal", "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("hover", "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("pressed", "CheckBox", StyleBoxEmpty.new())

	t.set_stylebox("normal", "LineEdit", _box(Color(0.02, 0.0, 0.06, 0.9), CYAN.darkened(0.4)))
	t.set_stylebox("focus", "LineEdit", _box(Color(0, 0, 0, 0), PINK))
	t.set_color("font_color", "LineEdit", Color.WHITE)

	t.set_stylebox("panel", "PanelContainer", _box(Color(0.03, 0.0, 0.08, 0.88), PINK.darkened(0.2), 2, 6))
	t.set_stylebox("panel", "PopupMenu", _box(Color(0.05, 0.0, 0.1, 0.98), CYAN))
	t.set_color("font_color", "Label", Color(0.85, 1.0, 1.0))

	var slider_track := StyleBoxFlat.new()
	slider_track.bg_color = Color(0.2, 0.05, 0.3)
	slider_track.content_margin_top = 3
	slider_track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", slider_track)
	var fill := slider_track.duplicate()
	fill.bg_color = PINK
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	return t


static func _box(bg: Color, border: Color, width := 2, margin := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(4)
	s.content_margin_left = margin + 4
	s.content_margin_right = margin + 4
	s.content_margin_top = margin * 0.5
	s.content_margin_bottom = margin * 0.5
	s.shadow_color = Color(border, 0.35)
	s.shadow_size = 4
	return s


## A LabelSettings with a neon outline/glow, for titles and big messages.
static func neon(font: Font, size: int, color: Color, glow: Color) -> LabelSettings:
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = maxi(4, size / 10)
	ls.outline_color = glow
	ls.shadow_size = maxi(8, size / 5)
	ls.shadow_color = Color(glow, 0.5)
	ls.shadow_offset = Vector2.ZERO
	return ls
