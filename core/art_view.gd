class_name ArtView
extends Control
## Shows assets/images/<id>.webp, or a simple drawing until that image exists.

var id: String
var centered := false  ## Otherwise the picture stands on the bottom edge.
var _tex: Texture2D


static func path_for(art_id: String) -> String:
	return "res://assets/images/%s.webp" % art_id


func _init(art_id: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_art(art_id)


func set_art(art_id: String) -> void:
	id = art_id
	_tex = load(path_for(id)) if ResourceLoader.exists(path_for(id)) else null
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if _tex:
		var s := _tex.get_size()
		s *= minf(size.x / s.x, size.y / s.y)
		draw_texture_rect(_tex, Rect2(Vector2((size.x - s.x) / 2, (size.y - s.y) * (0.5 if centered else 1.0)), s), false)
		return
	# Placeholders are drawn on a 100 x 100 canvas.
	var k := minf(size.x, size.y) / 100.0
	draw_set_transform((size - Vector2(100, 100) * k) / 2, 0, Vector2(k, k))
	match id:
		"schoenbrunn": _palace(k)
		"elefant": _elephant()
		"iglu": _igloo()
		"pyramide": _pyramid()
		"eiffelturm": _tower()
		"sticker_schneekugel": _snow_globe()
		"sticker_schnitzel": _schnitzel()
		"sticker_lipizzaner": _horse()
		_: draw_rect(Rect2(0, 0, 100, 100), Color.MAGENTA)


func _poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _palace(k: float) -> void:
	var y := Color("ecc565")
	draw_set_transform(Vector2(0, size.y - 100 * k), 0, Vector2(size.x / 100.0, k))
	draw_rect(Rect2(2, 40, 96, 60), y)
	draw_rect(Rect2(36, 20, 28, 80), y.lightened(0.15))
	draw_rect(Rect2(0, 34, 100, 7), Color("b5654a"))
	draw_rect(Rect2(34, 14, 32, 7), Color("b5654a"))
	for row in 2:
		for i in 14:
			draw_rect(Rect2(5 + i * 6.7, 47 + row * 24, 3, 14), Color("4f7f5c"))


func _elephant() -> void:
	var g := Color("8f98a3")
	draw_circle(Vector2(54, 48), 27, g)
	for x in [34, 48, 60, 72]:
		draw_rect(Rect2(x, 58, 10, 38), g.darkened(0.08))
	draw_circle(Vector2(24, 36), 19, g.lightened(0.06))
	draw_circle(Vector2(35, 36), 14, g.darkened(0.15))
	draw_arc(Vector2(18, 58), 13, PI * 0.6, PI * 1.5, 16, g, 8, true)
	draw_circle(Vector2(17, 32), 2.6, UI.INK)
	draw_line(Vector2(80, 44), Vector2(90, 60), g, 4)


func _igloo() -> void:
	var c := Color("eaf5fb")
	draw_set_transform(Vector2.ZERO, 0, size / 100.0)
	var pts: Array = []
	for i in 25:
		pts.append(Vector2(50, 96) + Vector2(-cos(PI * i / 24) * 46, -sin(PI * i / 24) * 84))
	_poly(pts, c)
	for y in [34, 56, 76]:
		var half := 46 * sqrt(1 - pow((96 - y) / 84.0, 2))
		draw_line(Vector2(50 - half, y), Vector2(50 + half, y), Color("a9cfe2"), 2)
	draw_circle(Vector2(50, 84), 15, Color("4c6b80"))
	draw_rect(Rect2(35, 84, 30, 12), Color("4c6b80"))


func _pyramid() -> void:
	draw_set_transform(Vector2.ZERO, 0, size / 100.0)
	_poly([Vector2(50, 6), Vector2(4, 94), Vector2(62, 96)], Color("e3bf72"))
	_poly([Vector2(50, 6), Vector2(62, 96), Vector2(96, 86)], Color("bf9650"))
	for i in 4:
		var t := 0.3 + i * 0.18
		draw_line(Vector2(50, 6).lerp(Vector2(4, 94), t), Vector2(50, 6).lerp(Vector2(62, 96), t), Color("c9a257"), 1.5)


func _tower() -> void:
	var c := Color("7d5a43")
	var k := size.y / 100.0
	draw_set_transform(Vector2(size.x / 2 - 50 * k, 0), 0, Vector2(k, k))
	_poly([Vector2(49, 2), Vector2(51, 2), Vector2(56, 52), Vector2(44, 52)], c)
	_poly([Vector2(44, 52), Vector2(56, 52), Vector2(61, 72), Vector2(39, 72)], c)
	_poly([Vector2(39, 72), Vector2(47, 72), Vector2(38, 100), Vector2(28, 100)], c)
	_poly([Vector2(53, 72), Vector2(61, 72), Vector2(72, 100), Vector2(62, 100)], c)
	draw_rect(Rect2(41, 50, 18, 4), c.darkened(0.2))
	draw_rect(Rect2(36, 70, 28, 4), c.darkened(0.2))


func _snow_globe() -> void:
	draw_circle(Vector2(50, 44), 38, Color("bfe0ee"))
	_poly([Vector2(46, 70), Vector2(46, 34), Vector2(50, 14), Vector2(54, 34), Vector2(54, 70)], Color("8d7a62"))
	draw_rect(Rect2(28, 50, 30, 20), Color("a8927a"))
	for p in [Vector2(28, 34), Vector2(66, 28), Vector2(72, 50), Vector2(38, 22), Vector2(62, 60), Vector2(22, 52)]:
		draw_circle(p, 2.6, Color.WHITE)
	draw_circle(Vector2(50, 44), 38, Color.WHITE, false, 3, true)
	draw_rect(Rect2(22, 78, 56, 16), Color("5b3a29"))


func _schnitzel() -> void:
	draw_circle(Vector2(50, 50), 46, Color.WHITE)
	draw_circle(Vector2(50, 50), 46, Color("c9d3da"), false, 3, true)
	draw_circle(Vector2(42, 48), 25, Color("d99a3d"))
	draw_circle(Vector2(58, 54), 23, Color("d99a3d"))
	for p in [Vector2(36, 42), Vector2(50, 56), Vector2(64, 48), Vector2(46, 38), Vector2(60, 66)]:
		draw_circle(p, 3, Color("b97a28"))
	draw_circle(Vector2(72, 30), 11, Color("f6dd4e"))
	draw_circle(Vector2(72, 30), 8, Color("fbf0a0"))


func _horse() -> void:
	var w := Color("f4f1ea")
	draw_rect(Rect2(26, 42, 48, 24), w)
	for x in [28, 38, 58, 67]:
		draw_rect(Rect2(x, 62, 6, 32), w.darkened(0.06))
	_poly([Vector2(62, 50), Vector2(74, 56), Vector2(86, 20), Vector2(74, 14)], w)
	_poly([Vector2(74, 12), Vector2(98, 28), Vector2(94, 36), Vector2(76, 28)], w)
	_poly([Vector2(74, 12), Vector2(78, 4), Vector2(81, 15)], w)
	draw_line(Vector2(73, 14), Vector2(62, 46), Color("cfc8ba"), 6)
	draw_line(Vector2(27, 45), Vector2(14, 72), Color("cfc8ba"), 6)
	draw_circle(Vector2(84, 22), 1.8, UI.INK)
