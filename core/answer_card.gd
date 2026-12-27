class_name AnswerCard
extends Button
## One answer of a quiz question: a light card with a coloured letter, large enough for two lines.

const COLORS := ["e8a33d", "4aa3a8", "c97fb0"]
const LETTERS := "ABC"

var tint: Color
var _letter: Label
var _label: Label


func _init(text_: String, place: int, size_: Vector2) -> void:
	tint = Color(COLORS[place % COLORS.size()])
	size = size_
	focus_mode = Control.FOCUS_NONE
	_paint(UI.CARD, tint)
	_letter = UI.label(LETTERS[place % LETTERS.length()], 48, Color.WHITE)
	var disc := Panel.new()
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_theme_stylebox_override("panel", UI.box(tint, 46))
	UI.place(self, disc, Rect2(size.x / 2 - 46, 30, 92, 92))
	UI.place(disc, _letter, Rect2(0, 0, 92, 92))
	_label = UI.label(text_, 52)
	UI.place(self, _label, Rect2(24, 132, size.x - 48, size.y - 152))


func _ready() -> void:
	UI.fit_text(_label, 52, 30)


func _paint(fill: Color, border: Color) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := UI.box(fill.darkened(0.06) if state == "pressed" else fill, 44, 9, border)
		style.shadow_color = Color(0, 0, 0, 0.16)
		style.shadow_size = 12
		style.shadow_offset = Vector2(0, 6)
		add_theme_stylebox_override(state, style)


func text_size() -> int:
	return _label.get_theme_font_size("font_size")


func fits() -> bool:
	return UI.text_height(_label) <= _label.size.y


## The right answer: green, with a tick and stars.
func show_right() -> void:
	_paint(Color("dcf3dd"), Feedback.RIGHT)
	Feedback.right(self)


## A wrong answer that was tapped.
func show_wrong() -> void:
	close()
	Feedback.wrong(self)


## No longer possible, pale.
func close() -> void:
	disabled = true
	create_tween().tween_property(self, "modulate", Color(1, 1, 1, 0.45), 0.25)
