class_name GateGame
extends MinigameBase
## Kärnten: the way up to Burg Hochosterwitz leads through 14 gates. Every solved puzzle opens one.
## The gates stay open until the next visit; the last one brings the golden key.

const SCREEN := Vector2(1920, 1200)
const GATES := 14

var _way := Way.new()
var _walker := ArtView.new("bella_walk")
var _panel: Control
var _options: Array[Card] = []
var _hidden_art: ArtView  ## Shadow or last place of the row; shows its colours when solved.
var _cards: Array[Card] = []
var _open_card: Card
var _busy := false
var _misses := 0
var _help := false  ## Pairs: the partner of an open card glows.
var _again := false


## The gate towers along the path, small ones in the distance. They open one after the other.
class Way extends Control:
	const HEIGHT := 178.0
	var points: Array = []
	var open := 0
	var swing := 1.0:  ## 0 to 1 while the newest gate opens.
		set(value):
			swing = value
			queue_redraw()
	var _closed_tex: Texture2D = load(ArtView.path_for("tor_zu"))
	var _open_tex: Texture2D = load(ArtView.path_for("tor_offen"))

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	static func scale_at(y: float) -> float:
		return remap(y, 500, 1160, 0.72, 1.15)

	## The picture of a tower that stands on this point.
	static func tower(point: Array) -> Rect2:
		var h := HEIGHT * scale_at(point[1])
		var w := h * 0.61
		return Rect2(point[0] - w / 2, point[1] - h, w, h)

	func _draw() -> void:
		var font := get_theme_default_font()
		for i in range(points.size() - 1, -1, -1):  # The far ones first.
			var r := tower(points[i])
			var newest := i == open - 1 and swing < 1
			if newest:  # A little hop and a glow while the doors swing open.
				var hop := sin(PI * swing)
				r = Rect2(r.position - r.size * Vector2(0.05, 0.1) * hop, r.size * (1 + 0.1 * hop))
				draw_circle(r.get_center(), r.size.y * 0.62, Color(1, 0.88, 0.4, 0.7 * hop), true, -1, true)
			if i >= open or newest:
				draw_texture_rect(_closed_tex, r, false)
			if i < open:
				draw_texture_rect(_open_tex, r, false, Color(1, 1, 1, swing if newest else 1.0))
			# The number hangs above the arch like a house number.
			var c := r.position + r.size * Vector2(0.5, 0.42)
			var radius := maxf(r.size.y * 0.115, 15)
			var text := str(i + 1)
			var font_size := int(radius * 1.45)
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			draw_circle(c, radius + 2.5, UI.CARD, true, -1, true)
			draw_circle(c, radius, UI.GREEN if i < open else UI.RED, true, -1, true)
			draw_string(font, c + Vector2(-width / 2, font_size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)


## A picture card. Face down it shows a paw, like the cover of Oma's Reisepass.
class Card extends Button:
	var thing: Dictionary
	var face_up := true
	var glow := false:
		set(value):
			glow = value
			queue_redraw()
	var _face := Control.new()
	var _name := UI.label("", 30)

	func _init(thing_: Dictionary, size_: Vector2, face_up_ := true) -> void:
		thing = thing_
		size = size_
		focus_mode = Control.FOCUS_NONE
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(self, _face, Rect2(Vector2.ZERO, size))
		var art := ArtView.new(thing.get("art", thing.id))
		art.centered = true
		UI.place(_face, art, Rect2(size.x * 0.1, 16, size.x * 0.8, size.y - 88))
		UI.place(_face, _name, Rect2(8, size.y - 70, size.x - 16, 62))
		_show(face_up_)

	func _ready() -> void:
		_name.text = thing.name
		UI.fit_text(_name, 30, 18)

	func _process(_delta: float) -> void:
		if glow:
			queue_redraw()

	func _show(up: bool) -> void:
		face_up = up
		_face.visible = up
		var style := UI.box(UI.CARD if up else Color("7c2d2a"), 30, 6, Color("d9c49a"))
		for s in ["normal", "hover", "pressed", "disabled"]:
			add_theme_stylebox_override(s, style)
		queue_redraw()

	func turn(up: bool) -> void:
		pivot_offset = size / 2
		var t := create_tween()
		t.tween_property(self, "scale:x", 0.05, 0.12)
		t.tween_callback(_show.bind(up))
		t.tween_property(self, "scale:x", 1.0, 0.12)

	func _draw() -> void:
		if not face_up:
			var c := size / 2
			draw_circle(c + Vector2(0, 18), 30, UI.GOLD, true, -1, true)
			for p in [Vector2(-42, -8), Vector2(-16, -34), Vector2(16, -34), Vector2(42, -8)]:
				draw_circle(c + p, 14, UI.GOLD, true, -1, true)
		if glow:
			var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
			draw_style_box(UI.box(Color(UI.GOLD, 0.15), 34, 10 + int(6 * pulse), UI.GOLD), Rect2(Vector2(-8, -8), size + Vector2(16, 16)))


class Fireworks extends Control:
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		for i in 7:
			var t := fmod(_time * 0.7 + i * 0.37, 1.0)
			var c := Vector2(260 + (i * 577) % 1450, 170 + (i * 211) % 330)
			for ray in 16:
				var tip := Vector2.from_angle(ray * TAU / 16) * 190 * sqrt(t) + Vector2(0, 60 * t * t)
				draw_circle(c + tip, 9 * (1 - t) + 2, Color(Color.from_hsv(i / 7.0, 0.75, 0.95), 1 - t), true, -1, true)


func _build_world() -> void:
	if Save.data.gates >= GATES:
		Save.data.gates = 0
		_again = true
	tasks = tasks.slice(0, GATES - Save.data.gates)
	UI.place(self, ArtView.new(land.scene), Rect2(Vector2.ZERO, SCREEN))
	_way.points = land.gates
	_way.open = Save.data.gates
	_way.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, _way, Rect2(Vector2.ZERO, SCREEN))
	var spot := _walker_rect(Save.data.gates)
	UI.place(self, _walker, spot)


func _greeting() -> Array:
	return ["friend_restart"] if _again else super()


## Bella stands beside the last open gate, at first in front of all of them.
func _walker_rect(open: int) -> Rect2:
	var p: Array = land.gates[open - 1] if open > 0 else land.start
	var side := 130 * Way.scale_at(p[1])
	return Rect2(p[0] - side / 2 + (side * 0.5 if open else 0.0), p[1] - side + 16, side, side)


func _start_task(task: Dictionary) -> void:
	if task.type == "choice":
		_show_choices(task.question)
		return
	_panel = Control.new()
	UI.place(self, _panel, Rect2(Vector2.ZERO, SCREEN))
	move_child(_panel, bubble.get_index())  # Bella and the home button stay on top.
	var dim := ColorRect.new()
	dim.color = Color(1, 1, 1, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(_panel, dim, Rect2(Vector2.ZERO, SCREEN))
	match task.id:
		"pairs": _show_pairs(task.things)
		"shadow": _show_shadow(task)
		"row": _show_row(task)


func _show_pairs(things: Array) -> void:
	_cards.clear()
	_open_card = null
	_busy = false
	_misses = 0
	_help = false
	var deck := Tasks._shuffled(things + things, rng)
	var columns := things.size()
	var width := minf(300, 1560.0 / columns - 24)
	for i in deck.size():
		var card := Card.new(deck[i], Vector2(width, 310), false)
		card.pressed.connect(_turn_card.bind(card))
		var x := 980 + (i % columns - columns / 2.0) * (width + 24) + 12
		UI.place(_panel, card, Rect2(x, 190 + (i / columns) * 334, width, 310))
		_cards.append(card)


func _turn_card(card: Card) -> void:
	if not accepting or _busy or card.face_up:
		return
	Sound.play("tap")
	card.turn(true)
	card.face_up = true  # At once, so that a second tap does not count.
	Sound.say("name_" + card.thing.id, card.thing.name)
	if _open_card == null:
		_open_card = card
		if _help:
			_partner(card).glow = true
		return
	var first := _open_card
	_open_card = null
	for c in _cards:
		c.glow = false
	if first.thing.id == card.thing.id:
		Sound.play("success")
		for c in [first, card]:  # When the card has finished turning.
			c.create_tween().tween_callback(Feedback.right.bind(c)).set_delay(0.3)
		if _cards.all(func(c): return c.face_up):
			_busy = true
			await get_tree().create_timer(0.9).timeout
			_solved()
		return
	_busy = true
	_misses += 1
	await get_tree().create_timer(1.4).timeout
	first.turn(false)
	card.turn(false)
	await get_tree().create_timer(0.25).timeout
	_busy = false
	if not _help and _misses >= current().things.size() * 2:
		# Turning cards is no mistake. Only after a long search it counts as needing help.
		rules.errors = Adaptivity.ERRORS_FOR_HINT - 1
		wrong("try_again", Content.line("try_again"))


func _partner(card: Card) -> Card:
	for c in _cards:
		if c != card and c.thing.id == card.thing.id:
			return c
	return card


func _show_shadow(task: Dictionary) -> void:
	_hidden_art = ArtView.new(task.thing.get("art", task.thing.id))
	_hidden_art.centered = true
	_hidden_art.modulate = Color(0.13, 0.11, 0.16)
	UI.place(_panel, UI.panel(Color("f3e8cc"), 40), Rect2(210, 190, 620, 640))
	UI.place(_panel, _hidden_art, Rect2(260, 230, 520, 560))
	for i in task.options.size():
		_add_option(task.options[i], Rect2(890 + (i % 2) * 420, 190 + (i / 2) * 330, 390, 310))


func _show_row(task: Dictionary) -> void:
	var count: int = task.row.size() + 1
	var side := minf(200, 1500.0 / count)
	for i in count:
		var frame := UI.place(_panel, UI.panel(UI.CARD if i < count - 1 else Color("ffe9a8"), 26), Rect2(980 + (i - count / 2.0) * side + 5, 200, side - 10, side))
		var thing: Dictionary = task.row[i] if i < count - 1 else task.thing
		var art := ArtView.new(thing.get("art", thing.id))
		art.centered = true
		UI.place(frame, art, Rect2(14, 14, side - 38, side - 28))
		if i == count - 1:
			_hidden_art = art
			art.hide()
			var question := UI.label("?", 90, UI.RED)
			question.name = "Question"
			UI.place(frame, question, Rect2(0, 0, side - 10, side))
	var n: int = task.options.size()
	for i in n:
		_add_option(task.options[i], Rect2(980 + (i - n / 2.0) * 350 + 10, 490, 330, 330))


func _add_option(thing: Dictionary, rect: Rect2) -> void:
	var card := Card.new(thing, rect.size)
	card.pressed.connect(_pick.bind(card))
	UI.place(_panel, card, rect)
	UI.pop_in(card)
	_options.append(card)


func _pick(card: Card) -> void:
	if not accepting or card.disabled:
		return
	if card.thing.id == current().thing.id:
		Sound.play("success")
		for other in _options:
			if other != card:
				_close_option(other)
		Feedback.right(card)
		var question := _panel.find_child("Question", true, false)
		if question:
			question.hide()
		_hidden_art.show()
		create_tween().tween_property(_hidden_art, "modulate", Color.WHITE, 0.5)
		_solved()
	else:
		_close_option(card)
		Feedback.wrong(card)
		wrong("try_again", Content.line("try_again"))


func _close_option(card: Card) -> void:
	card.disabled = true
	card.create_tween().tween_property(card, "modulate", Color(1, 1, 1, 0.45), 0.25)


func _solved() -> void:
	var fact: String = current().thing.fact
	right("fact_" + fact, Content.fact(land.id, fact).text)


func _show_hint(task: Dictionary) -> String:
	if task.type == "choice":
		return _hint_choices(task.question)
	if task.id == "pairs":
		_help = true
		return "hint_pair"
	var open_wrong := _options.filter(func(c): return not c.disabled and c.thing.id != task.thing.id)
	for c in open_wrong.slice(1):
		_close_option(c)
	return "hint_choice"


## The puzzle is put away, the next gate opens and Bella walks through.
func _end_task(_task: Dictionary) -> void:
	_hide_choices()
	if _panel:
		_panel.queue_free()
		_panel = null
	_options.clear()
	_cards.clear()
	Save.data.gates += 1
	Save.save_game()
	_way.open = Save.data.gates
	_way.swing = 0
	Sound.play("stamp")
	var spot := _walker_rect(Save.data.gates)
	var t := create_tween()
	t.tween_property(_way, "swing", 1.0, 0.6)
	t.tween_property(_walker, "position", spot.position, 0.9).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_walker, "size", spot.size, 0.9)
	await t.finished
	await get_tree().create_timer(0.4).timeout


func _finish() -> void:
	if Save.data.gates >= GATES:
		await _celebrate()
	super()


func _celebrate() -> void:
	for s: Dictionary in land.stickers:
		if s.get("bonus", false) and Save.add_unique("stickers", s.id):
			bonus = s.id
	var fireworks := Fireworks.new()
	fireworks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, fireworks, Rect2(Vector2.ZERO, SCREEN))
	var key := UI.place(self, ArtView.new("schluessel"), Rect2(420, 200, 420, 560))
	UI.pop_in(key)
	Sound.play("fanfare")
	await say("treasure_" + land.id, land.lines.treasure)
