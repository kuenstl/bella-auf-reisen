class_name FotoSafari
extends MinigameBase
## Wien: find the landmark and take a photo of it.

const SCREEN := Vector2(1920, 1200)
const MIN_TARGET := 160.0

var _world := Control.new()
var _marks := Marks.new()
var _photos: HBoxContainer
var _choices: Control
var _flash := ColorRect.new()
var _visible_objects: Array[Dictionary] = []


## Camera frame and hint ring, drawn above the scene.
class Marks extends Control:
	var frame := Rect2()
	var ring := Rect2()
	var time := 0.0

	func _process(delta: float) -> void:
		time += delta
		if ring.size.x > 0:
			queue_redraw()

	func _draw() -> void:
		if ring.size.x > 0:
			var r := maxf(ring.size.x, ring.size.y) * 0.56 * (0.95 + 0.06 * sin(time * 4))
			draw_circle(ring.get_center(), r, Color(1, 0.85, 0.2, 0.22), true, -1, true)
			draw_circle(ring.get_center(), r, UI.GOLD, false, 12, true)
		if frame.size.x > 0:
			for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var p: Vector2 = frame.position + frame.size * corner
				var dir: Vector2 = Vector2.ONE - corner * 2
				for color_width in [[Color(0, 0, 0, 0.45), 18], [Color.WHITE, 11]]:
					draw_polyline(PackedVector2Array([p + Vector2(dir.x * 52, 0), p, p + Vector2(0, dir.y * 52)]), color_width[0], color_width[1], true)


## A distant green hill behind the roofs, so that Schönbrunn does not float in the sky.
class Hill extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for layer in [[0.0, Color("b9cfa6")], [14.0, Color("a5c08f")]]:
			var pts := PackedVector2Array()
			for i in 41:
				var a := PI * i / 40.0
				pts.append(Vector2(size.x / 2 - cos(a) * size.x / 2, size.y - sin(a) * (size.y - layer[0])))
			draw_colored_polygon(pts, layer[1])


func _build_world() -> void:
	_world.clip_contents = false
	UI.place(self, _world, Rect2(Vector2.ZERO, SCREEN))
	_world.gui_input.connect(_on_world_input)
	_add_art("wien_scene", Rect2(Vector2.ZERO, SCREEN))
	var objects: Array = land.objects.filter(func(o): return o.level_min <= level)
	for t in tasks:
		if t.type == "odd":
			objects.append(t.object)
	for o: Dictionary in objects:
		_visible_objects.append(o)
	UI.place(_world, Hill.new(), Rect2(1080, 345, 800, 200))
	for o in _visible_objects:
		if o.layer == "back":
			_add_art(o.id, rect_of(o))
	_add_art("wien_scene_front", Rect2(Vector2.ZERO, SCREEN))
	for o in _visible_objects:
		if o.layer == "front":
			_add_art(o.id, rect_of(o))
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(_world, _marks, Rect2(Vector2.ZERO, SCREEN))
	_photos = HBoxContainer.new()
	_photos.alignment = BoxContainer.ALIGNMENT_END
	_photos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, _photos, Rect2(1100, 20, 796, 130))
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, _flash, Rect2(Vector2.ZERO, SCREEN))


func _add_art(id: String, rect: Rect2) -> void:
	UI.place(_world, ArtView.new(id), rect)


static func rect_of(o: Dictionary) -> Rect2:
	return Rect2(o.rect[0], o.rect[1], o.rect[2], o.rect[3])


## Touch area: never smaller than a child's finger needs.
static func touch_rect(o: Dictionary) -> Rect2:
	var r := rect_of(o)
	return r.grow_individual(maxf(0, (MIN_TARGET - r.size.x) / 2), maxf(0, (MIN_TARGET - r.size.y) / 2), maxf(0, (MIN_TARGET - r.size.x) / 2), maxf(0, (MIN_TARGET - r.size.y) / 2))


func _start_task(task: Dictionary) -> void:
	_marks.ring = Rect2()
	_marks.frame = Rect2()
	_marks.queue_redraw()
	if task.type == "choice":
		_show_choices(task.question)
	elif level == 1:
		_zoom_to(rect_of(task.object).get_center(), 1.3)


func _end_task(_task: Dictionary) -> void:
	if _choices:
		_choices.queue_free()
		_choices = null
	_zoom_to(SCREEN / 2, 1.0)


func _zoom_to(center: Vector2, zoom: float) -> void:
	var pos := (SCREEN / 2 - center * zoom).clamp(SCREEN * (1 - zoom), Vector2.ZERO)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	t.tween_property(_world, "scale", Vector2(zoom, zoom), 0.8)
	t.tween_property(_world, "position", pos, 0.8)


func _on_world_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap(event.position)


func tap(pos: Vector2) -> void:
	if not accepting or current().type == "choice":
		return
	var target: Dictionary = current().object
	if touch_rect(target).has_point(pos):
		_take_photo(target)
		return
	var hit := _object_at(pos)
	_marks.frame = rect_of(hit) if hit else Rect2(pos - Vector2(100, 80), Vector2(200, 160))
	_marks.queue_redraw()
	if hit:
		wrong("is_" + hit.id, "%s: %s" % [hit.name, Content.line("try_again")])
	else:
		wrong("nothing_here", Content.line("nothing_here"))


func _object_at(pos: Vector2) -> Dictionary:
	var best := {}
	for o in _visible_objects:
		if touch_rect(o).has_point(pos):
			if best.is_empty() or pos.distance_to(rect_of(o).get_center()) < pos.distance_to(rect_of(best).get_center()):
				best = o
	return best


func _take_photo(o: Dictionary) -> void:
	_marks.ring = Rect2()
	_marks.frame = rect_of(o).grow(16)
	_marks.queue_redraw()
	Sound.play("shutter")
	_flash.color.a = 0.85
	create_tween().tween_property(_flash, "color:a", 0.0, 0.5)
	_add_photo(o)
	if current().type == "odd":
		right("odd_" + o.id, o.text)
	else:
		right("fact_" + o.fact, Content.fact(land.id, o.fact).text)


func _add_photo(o: Dictionary) -> void:
	var photo := UI.panel(Color.WHITE, 8)
	photo.custom_minimum_size = Vector2(120, 126)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photos.add_child(photo)
	if o.layer == "painted":
		var crop := AtlasTexture.new()
		crop.atlas = load(ArtView.path_for("wien_scene"))
		var k := crop.atlas.get_width() / SCREEN.x
		crop.region = Rect2(rect_of(o).position * k, rect_of(o).size * k)
		var view := TextureRect.new()
		view.texture = crop
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		UI.place(photo, view, Rect2(10, 10, 100, 90))
	else:
		UI.place(photo, ArtView.new(o.id), Rect2(10, 10, 100, 90))


func _show_choices(q: Dictionary) -> void:
	_choices = Control.new()
	UI.place(self, _choices, Rect2(Vector2.ZERO, Vector2(1920, 860)))
	move_child(_choices, bubble.get_index())  # Bella and the home button stay on top.
	var order := range(q.options.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	var dim := ColorRect.new()
	dim.color = Color(1, 1, 1, 0.35)
	UI.place(_choices, dim, Rect2(0, 0, 1920, 1200))
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in order.size():
		var option: int = order[i]
		var b := UI.button(q.options[option], func(): _answer(option), Color("2f6f9f"), 56)
		b.set_meta("option", option)
		UI.place(_choices, b, Rect2(510, 190 + i * 200, 900, 170))
		UI.pop_in(b)


func choice_buttons() -> Array:
	return _choices.get_children().filter(func(c): return c is Button) if _choices else []


func _answer(option: int) -> void:
	if not accepting:
		return
	var q: Dictionary = current().question
	if option == int(q.answer):
		Sound.play("success")
		right("fact_" + q.fact, Content.fact(land.id, q.fact).text)
	else:
		for b in choice_buttons():
			if b.get_meta("option") == option:
				b.disabled = true
		wrong("try_again", Content.line("try_again"))


func _show_hint(task: Dictionary) -> void:
	if task.type == "choice":
		# Leave only the right answer and, if one is still open, a single wrong one.
		var open_wrong := choice_buttons().filter(func(b): return not b.disabled and b.get_meta("option") != int(task.question.answer))
		for b in open_wrong.slice(1):
			b.disabled = true
	else:
		_marks.ring = rect_of(task.object)
		_marks.queue_redraw()
		_zoom_to(rect_of(task.object).get_center(), 1.4)
