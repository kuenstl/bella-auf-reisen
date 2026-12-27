class_name UI
extends RefCounted
## Shared colours and small builders for controls.

const INK := Color("3a2f2a")
const PAPER := Color("fbf3de")
const CARD := Color("fffaf0")
const RED := Color("c8392f")
const GOLD := Color("f2b632")
const GREEN := Color("3f8f5f")
const MIN_TOUCH := 144.0  ## 96 dp on the Tab A11+ (240 dpi)


static func box(color: Color, radius := 36, border := 0, border_color := INK) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = border_color
	s.set_content_margin_all(24)
	s.anti_aliasing = true
	return s


static func label(text: String, size := 44, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.clip_text = true  # Otherwise a wrapping label grows far beyond its box.
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func text_height(l: Label) -> float:
	return l.get_line_count() * (l.get_line_height() + l.get_theme_constant("line_spacing"))


## Use the largest font size up to `biggest` at which the whole text is visible.
static func fit_text(l: Label, biggest: int, smallest := 24) -> void:
	for s in range(biggest, smallest - 1, -2):
		l.add_theme_font_size_override("font_size", s)
		if text_height(l) <= l.size.y:
			return


static func button(text: String, on_press: Callable, color := RED, size := 44) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(MIN_TOUCH * 1.6, MIN_TOUCH)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.6))
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, box(color))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.2)))
	b.add_theme_stylebox_override("disabled", box(Color(color.lerp(Color.GRAY, 0.8), 0.6)))
	b.pressed.connect(func(): Sound.play("tap"))
	b.pressed.connect(on_press)
	return b


## For settings: the chosen option is green, the others are light with dark text.
static func set_selected(b: Button, selected: bool) -> void:
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, box(GREEN) if selected else box(CARD, 36, 4, Color("cbb88f")))
	for c in ["font_color", "font_hover_color"]:
		b.add_theme_color_override(c, Color.WHITE if selected else INK)


static func panel(color := CARD, radius := 48) -> Panel:
	var p := Panel.new()
	var s := box(color, radius, 6, Color("d9c49a"))
	s.shadow_color = Color(0, 0, 0, 0.18)
	s.shadow_size = 14
	p.add_theme_stylebox_override("panel", s)
	return p


static func place(parent: Node, c: Control, rect: Rect2) -> Control:
	parent.add_child(c)
	c.position = rect.position
	c.size = rect.size
	return c


static func pop_in(c: Control) -> void:
	c.pivot_offset = c.size / 2
	c.scale = Vector2(0.6, 0.6)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
