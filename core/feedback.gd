class_name Feedback
extends RefCounted
## The same clear answer to every tap: right gets a green tick and stars, wrong a shake and a cross.

const RIGHT := Color("3f9d5f")
const WRONG := Color("d9674e")


## Round badge with a tick or a cross on the corner of a card.
class Badge extends Control:
	var ok: bool

	func _init(ok_: bool) -> void:
		ok = ok_
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2
		var r := size.x / 2
		draw_circle(c + Vector2(0, 4), r, Color(0, 0, 0, 0.2), true, -1, true)
		draw_circle(c, r, Color.WHITE, true, -1, true)
		draw_circle(c, r * 0.88, RIGHT if ok else WRONG, true, -1, true)
		var u := r / 40.0
		if ok:
			draw_polyline(PackedVector2Array([c + Vector2(-17, 1) * u, c + Vector2(-5, 14) * u, c + Vector2(18, -13) * u]), Color.WHITE, 9 * u, true)
		else:
			draw_line(c + Vector2(-13, -13) * u, c + Vector2(13, 13) * u, Color.WHITE, 9 * u, true)
			draw_line(c + Vector2(13, -13) * u, c + Vector2(-13, 13) * u, Color.WHITE, 9 * u, true)


class Stars extends Control:
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if _time > 1.1:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_time / 1.1, 0, 1)
		for i in 18:
			var dir := Vector2.from_angle(i * TAU / 18 + 0.2 * (i % 3))
			var start := size / 2 + dir * size / 2 * 0.8
			var p := start + dir * (90 + 70 * (i % 3)) * (1 - pow(1 - t, 3)) + Vector2(0, 70 * t * t)
			var points := PackedVector2Array()
			for k in 10:
				points.append(p + Vector2.from_angle(k * TAU / 10 + t * 3 + i) * (20 if k % 2 == 0 else 9) * (1.1 - t * 0.6))
			draw_colored_polygon(points, Color([UI.GOLD, Color("f08a35"), Color("58b368"), Color("e57fa9")][i % 4], 1 - t * t))


static func right(card: Control) -> void:
	_badge(card, true)
	var stars := Stars.new()
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars.z_index = 5
	UI.place(card, stars, Rect2(Vector2.ZERO, card.size))
	card.z_index = 3
	card.pivot_offset = card.size / 2
	var t := card.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(card, "scale", Vector2.ONE * 1.1, 0.2)
	t.tween_property(card, "scale", Vector2.ONE * 1.05, 0.2)


static func wrong(card: Control) -> void:
	_badge(card, false)
	var x := card.position.x
	var t := card.create_tween()
	for step in [-16, 14, -10, 6, 0]:
		t.tween_property(card, "position:x", x + step, 0.06)


static func _badge(card: Control, ok: bool) -> void:
	var badge := UI.place(card, Badge.new(ok), Rect2(card.size.x - 62, -26, 88, 88))
	UI.pop_in(badge)
