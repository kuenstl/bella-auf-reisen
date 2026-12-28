class_name IconButton
extends Button
## Round button with an icon drawn in code.

var icon_name: String:
	set(value):
		icon_name = value
		queue_redraw()
var tint: Color
var glow := false:  ## Pulsing golden ring to guide the child.
	set(value):
		glow = value
		queue_redraw()


func _init(name_: String, on_press: Callable, tint_ := UI.RED) -> void:
	icon_name = name_
	tint = tint_
	custom_minimum_size = Vector2(UI.MIN_TOUCH, UI.MIN_TOUCH)
	focus_mode = Control.FOCUS_NONE
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	pressed.connect(func(): Sound.play("tap"))
	pressed.connect(on_press)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func _process(_delta: float) -> void:
	if glow:
		queue_redraw()


func _draw() -> void:
	var c := size / 2
	var r := minf(size.x, size.y) / 2 - 4
	if glow:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		draw_circle(c, r + 14 + 16 * pulse, Color(UI.GOLD, 0.55), true, -1, true)
		draw_circle(c, r + 10, UI.GOLD, true, -1, true)
	draw_circle(c + Vector2(0, 5), r, Color(0, 0, 0, 0.18), true, -1, true)
	draw_circle(c, r, tint.darkened(0.2) if is_pressed() else tint, true, -1, true)
	draw_circle(c, r - 5, Color(1, 1, 1, 0.5), false, 4, true)
	var u := r / 60.0
	draw_set_transform(c, 0, Vector2(u, u))
	var w := Color.WHITE
	match icon_name:
		"home":
			draw_colored_polygon(PackedVector2Array([Vector2(-36, -2), Vector2(0, -34), Vector2(36, -2)]), w)
			draw_rect(Rect2(-24, -4, 48, 34), w)
			draw_rect(Rect2(-7, 10, 14, 20), tint)
		"ear":
			draw_colored_polygon(PackedVector2Array([Vector2(-34, -10), Vector2(-18, -10), Vector2(0, -28), Vector2(0, 28), Vector2(-18, 10), Vector2(-34, 10)]), w)
			for i in 3:
				draw_arc(Vector2(2, 0), 12 + i * 11, -0.9, 0.9, 16, w, 5, true)
		"gear":
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8)
				draw_line(d * 18, d * 36, w, 13, true)
			draw_circle(Vector2.ZERO, 26, w)
			draw_circle(Vector2.ZERO, 11, tint)
		"passport":
			draw_rect(Rect2(-24, -34, 48, 68), w)
			draw_circle(Vector2(0, -6), 14, tint, false, 4, true)
			draw_line(Vector2(-14, -6), Vector2(14, -6), tint, 3)
			draw_line(Vector2(0, -20), Vector2(0, 8), tint, 3)
			draw_line(Vector2(-14, 21), Vector2(14, 21), tint, 5)
		"book":
			draw_colored_polygon(PackedVector2Array([Vector2(-3, -20), Vector2(-36, -28), Vector2(-36, 22), Vector2(-3, 30)]), w)
			draw_colored_polygon(PackedVector2Array([Vector2(3, -20), Vector2(36, -28), Vector2(36, 22), Vector2(3, 30)]), w)
			for y in [-10, 4]:
				draw_line(Vector2(-28, y - 5), Vector2(-11, y), tint, 4)
				draw_line(Vector2(28, y - 5), Vector2(11, y), tint, 4)
		"left":
			draw_colored_polygon(PackedVector2Array([Vector2(-36, 0), Vector2(0, -34), Vector2(0, -14), Vector2(34, -14), Vector2(34, 14), Vector2(0, 14), Vector2(0, 34)]), w)
		"right":
			draw_colored_polygon(PackedVector2Array([Vector2(36, 0), Vector2(0, -34), Vector2(0, -14), Vector2(-34, -14), Vector2(-34, 14), Vector2(0, 14), Vector2(0, 34)]), w)
		"check":
			draw_polyline(PackedVector2Array([Vector2(-30, 2), Vector2(-9, 24), Vector2(31, -24)]), w, 15, true)
		"play":
			draw_colored_polygon(PackedVector2Array([Vector2(-18, -30), Vector2(34, 0), Vector2(-18, 30)]), w)
