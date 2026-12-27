class_name StampView
extends Control
## One stamp field; empty fields show only a dashed circle.

var _name: String
var _done: bool
var _ink: Color


func _init(land_name: String, done: bool, ink := UI.RED) -> void:
	_name = land_name
	_done = done
	_ink = ink
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := Vector2(size.x / 2, size.y / 2 - 14)
	var r := 76.0
	var font := get_theme_default_font()
	var color := _ink if _done else Color("cbb88f")
	if _done:
		draw_circle(c, r, Color(_ink, 0.12), true, -1, true)
		draw_circle(c, r, color, false, 7, true)
		draw_circle(c, r - 13, color, false, 3, true)
		_draw_paw(c, color)
	else:
		for i in 16:
			draw_arc(c, r, i * TAU / 16, (i + 0.5) * TAU / 16, 6, color, 4, true)
	draw_string(font, Vector2(0, size.y - 4), _name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, UI.INK if _done else Color("8a7a5a"))


func _draw_paw(c: Vector2, color: Color) -> void:
	draw_circle(c + Vector2(0, 16), 24, color, true, -1, true)
	for p in [Vector2(-33, -6), Vector2(-13, -27), Vector2(13, -27), Vector2(33, -6)]:
		draw_circle(c + p, 11, color, true, -1, true)
