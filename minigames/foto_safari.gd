class_name FotoSafari
extends MinigameBase
## Wien: walk between five real places, find the right thing and take a photo of it.
## Landmarks belong to one place. Small and odd things hide in a random spot and are only
## in the picture while Bella asks for them.

const SCREEN := Vector2(1920, 1200)
const MIN_TARGET := 160.0
const SMALL_SIZE := 140.0
const LEFT_ARROW := Rect2(24, 500, 160, 160)
const RIGHT_ARROW := Rect2(1736, 500, 160, 160)

var place := 0  ## Index into land.places, ordered as on a walk from west to east.
var _hidden := {}  ## The small or odd thing of the current task with its place and rect. Empty otherwise.
var _hidden_view: ArtView  ## Its picture, if it is in the current place.
var _world: Control
var _marks: Marks
var _left: IconButton
var _right: IconButton
var _sign := UI.panel(UI.CARD, 40)
var _sign_text := UI.label("", 38)
var _photos: HBoxContainer
var _choices: Control
var _flash := ColorRect.new()
var _walking := false
var _moves := 0
var _guided := false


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


func _build_world() -> void:
	place = place_index(land.start_place)
	_world = _build_place()
	add_child(_world)
	_left = UI.place(self, IconButton.new("left", walk.bind(-1), Color("2f6f9f")), LEFT_ARROW) as IconButton
	_right = UI.place(self, IconButton.new("right", walk.bind(1), Color("2f6f9f")), RIGHT_ARROW) as IconButton
	UI.place(self, _sign, Rect2(190, 46, 620, 100))
	UI.place(_sign, _sign_text, Rect2(20, 6, 580, 88))
	_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photos = HBoxContainer.new()
	_photos.alignment = BoxContainer.ALIGNMENT_END
	_photos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, _photos, Rect2(1000, 20, 896, 130))
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, _flash, Rect2(Vector2.ZERO, SCREEN))
	_refresh_controls()


func place_index(id: String) -> int:
	for i in land.places.size():
		if land.places[i].id == id:
			return i
	push_error("Unknown place " + id)
	return 0


## Put the small or odd thing of this task on a random spot. Never in the place the child
## is looking at, or it would pop up before their eyes.
func _hide(o: Dictionary) -> Dictionary:
	var others: Array = land.places.filter(func(p): return p.id != land.places[place].id)
	var at: Dictionary = others[rng.randi_range(0, others.size() - 1)]
	var thing := o.duplicate()
	thing.place = at.id
	thing.rect = spot_rect(at.spots[rng.randi_range(0, at.spots.size() - 1)], o.get("size", SMALL_SIZE))
	thing.hidden = true
	return thing


## A spot is the point on the ground where the thing stands.
static func spot_rect(spot: Array, side: float) -> Array:
	return [spot[0] - side / 2, spot[1] - side, side, side]


func _build_place() -> Control:
	var world := Control.new()
	world.size = SCREEN
	world.gui_input.connect(_on_world_input)
	UI.place(world, ArtView.new(land.places[place].scene), Rect2(Vector2.ZERO, SCREEN))
	_hidden_view = null
	if _hidden and is_here(_hidden):
		_hidden_view = UI.place(world, ArtView.new(_hidden.get("art", _hidden.id)), rect_of(_hidden)) as ArtView
	_marks = Marks.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(world, _marks, Rect2(Vector2.ZERO, SCREEN))
	return world


static func rect_of(o: Dictionary) -> Rect2:
	return Rect2(o.rect[0], o.rect[1], o.rect[2], o.rect[3])


## Touch area: never smaller than a child's finger needs.
static func touch_rect(o: Dictionary) -> Rect2:
	var r := rect_of(o)
	var extra := (Vector2(MIN_TARGET, MIN_TARGET) - r.size).max(Vector2.ZERO) / 2
	return Rect2(r.position - extra, r.size + extra * 2)


static func is_search(task: Dictionary) -> bool:
	return task.type in ["find", "odd"]


func is_here(o: Dictionary) -> bool:
	return o.place == land.places[place].id


## Direction of the place where the thing is: -1, 0 or 1.
func direction_to(o: Dictionary) -> int:
	return signi(place_index(o.place) - place)


## The arrows. Walking around is never counted as an error.
func walk(step: int) -> void:
	if _walking or not accepting or place + step < 0 or place + step >= land.places.size():
		return
	_walking = true
	_moves += 1
	place += step
	var old := _world
	_world = _build_place()
	_world.position.x = SCREEN.x * step
	add_child(_world)
	move_child(_world, old.get_index() + 1)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	t.tween_property(old, "position:x", -SCREEN.x * step, 0.7)
	t.tween_property(_world, "position:x", 0.0, 0.7)
	t.chain().tween_callback(func():
		old.queue_free()
		_walking = false)
	if _moves >= land.places.size() * 2:
		_guided = true  # Searched for long enough.
	_refresh_controls()
	if _guided and is_here(current().object):
		_marks.ring = rect_of(current().object)
	Sound.say("place_%s_%s" % [land.places[place].id, current().id], "%s %s" % [land.places[place].line, current().prompt])


func _refresh_controls() -> void:
	var searching: bool = index >= 0 and index < tasks.size() and accepting and is_search(current())
	_left.visible = searching and place > 0
	_right.visible = searching and place < land.places.size() - 1
	_sign_text.text = land.places[place].name
	var direction := direction_to(current().object) if searching and _guided else 0
	_left.glow = direction < 0
	_right.glow = direction > 0


func _start_task(task: Dictionary) -> void:
	_marks.ring = Rect2()
	_marks.frame = Rect2()
	_marks.queue_redraw()
	_moves = 0
	_guided = level == 1  # The youngest always see which way to go.
	if is_search(task) and not task.object.has("place"):
		_hidden = _hide(task.object)
		task.object = _hidden
	if task.type == "choice":
		_show_choices(task.question)
	_refresh_controls.call_deferred()


func _end_task(_task: Dictionary) -> void:
	_hidden = {}
	if _hidden_view:
		var t := create_tween()
		t.tween_property(_hidden_view, "modulate:a", 0.0, 0.4)
		t.tween_callback(_hidden_view.queue_free)
		_hidden_view = null
	if _choices:
		_choices.queue_free()
		_choices = null


func _on_world_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap(event.position)


func tap(pos: Vector2) -> void:
	if not accepting or _walking or not is_search(current()):
		return
	var target: Dictionary = current().object
	if is_here(target) and touch_rect(target).has_point(pos):
		_take_photo(target)
		return
	var hit := _object_at(pos)
	_marks.frame = rect_of(hit) if hit else Rect2(pos - Vector2(100, 80), Vector2(200, 160))
	_marks.queue_redraw()
	if hit:
		wrong("is_" + hit.id, "%s: %s" % [hit.name, Content.line("try_again")])
	elif is_here(target):
		wrong("nothing_here", Content.line("nothing_here"))
	else:
		wrong("not_this_place", Content.line("not_this_place"))


func _object_at(pos: Vector2) -> Dictionary:
	var best := {}
	for o: Dictionary in land.objects + ([_hidden] if _hidden else []):
		if is_here(o) and touch_rect(o).has_point(pos):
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
	_tell(o)
	_refresh_controls()


func _tell(o: Dictionary) -> void:
	if o.has("fact"):
		right("fact_" + o.fact, Content.fact(land.id, o.fact).text)
	else:
		right("found_" + o.id, o.text)


func _add_photo(o: Dictionary) -> void:
	var photo := UI.panel(Color.WHITE, 8)
	photo.custom_minimum_size = Vector2(120, 126)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photos.add_child(photo)
	if o.has("hidden"):
		UI.place(photo, ArtView.new(o.get("art", o.id)), Rect2(10, 10, 100, 90))
		return
	var crop := AtlasTexture.new()
	crop.atlas = load(ArtView.path_for(land.places[place].scene))
	var k := crop.atlas.get_width() / SCREEN.x
	crop.region = Rect2(rect_of(o).position * k, rect_of(o).size * k)
	var view := TextureRect.new()
	view.texture = crop
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	view.clip_contents = true
	UI.place(photo, view, Rect2(10, 10, 100, 90))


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


func _show_hint(task: Dictionary) -> String:
	if task.type == "choice":
		# Leave only the right answer and, if one is still open, a single wrong one.
		var open_wrong := choice_buttons().filter(func(b): return not b.disabled and b.get_meta("option") != int(task.question.answer))
		for b in open_wrong.slice(1):
			b.disabled = true
		return "hint_choice"
	_guided = true
	_refresh_controls()
	if not is_here(task.object):
		return "hint_arrow"
	_marks.ring = rect_of(task.object)
	_marks.queue_redraw()
	return "hint"
