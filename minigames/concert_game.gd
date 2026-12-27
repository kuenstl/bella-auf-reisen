class_name ConcertGame
extends FotoSafari
## Salzburg: the wind has blown away the notes for Murmel's concert. Find a thing in the city,
## then play a piece of the melody on coloured bells. At the end the whole melody sounds.

const NOTES := {1: [2, 3, 3], 2: [3, 4, 4], 3: [4, 5, 5]}  ## Notes to repeat in the three pieces.
const MIN_BELLS := {1: 3, 2: 4, 3: 5}
const COLORS := ["e0483e", "f08a35", "f2c53d", "58b368", "35a7b8", "4a72c9", "9a5fc0", "e57fa9", "8d6e55", "7f8c98", "b5c334", "2f8f7a"]
const PITCH := {"C": 0, "C#": 1, "D": 2, "Eb": 3, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "Bb": 10, "B": 11}
const DEMO_STEP := 0.65

var _panel: Control
var _bells := {}  ## note -> Bell
var _dots: Dots
var _notes: Array = []  ## What the child has to play.
var _step := 0
var _listening := false  ## The bells are playing, or the piece is done.
var _help := false  ## The next bell glows.
var _run := 0


## A painted white bell, tinted. Rings on touch down, so that it feels like an instrument.
class Bell extends Button:
	var tint: Color
	var glow := false
	var _light := 0.0
	var _tex: Texture2D = load(ArtView.path_for("glocke"))

	func _init(color: Color) -> void:
		tint = color
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for s in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())

	func _process(delta: float) -> void:
		if _light > 0 or glow:
			_light = maxf(_light - delta * 2.2, 0)
			queue_redraw()

	func ring() -> void:
		_light = 1.0
		pivot_offset = Vector2(size.x / 2, 0)
		var t := create_tween().set_trans(Tween.TRANS_SINE)
		for angle in [0.16, -0.12, 0.06, 0.0]:
			t.tween_property(self, "rotation", angle, 0.1)

	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) * 0.52
		if glow:
			draw_circle(c, r * (0.97 + 0.05 * sin(Time.get_ticks_msec() * 0.006)), UI.GOLD, false, 14, true)
		if _light > 0:
			draw_circle(c, r, Color(1, 0.92, 0.45, 0.75 * _light), true, -1, true)
		var s := _tex.get_size() * minf(size.x / _tex.get_width(), size.y / _tex.get_height()) * 0.92
		draw_texture_rect(_tex, Rect2(c - s / 2, s), false, tint.lerp(Color.WHITE, 0.35 * _light))


## One circle per note: shows how long the piece is and how far the child has come.
class Dots extends Control:
	var colors: Array[Color] = []
	var count := 0

	func _draw() -> void:
		for i in count:
			var c := Vector2(size.x / 2 + (i - (count - 1) / 2.0) * 90, size.y / 2)
			draw_circle(c, 30, colors[i] if i < colors.size() else Color(1, 1, 1, 0.9), true, -1, true)
			draw_circle(c, 30, UI.INK, false, 5, true)


class NoteIcon extends Control:
	var tint := UI.GOLD

	func _init(color := UI.GOLD) -> void:
		tint = color
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var k := minf(size.x, size.y) / 100.0
		draw_set_transform((size - Vector2(100, 100) * k) / 2, 0, Vector2(k, k))
		for outline in [true, false]:
			var color := UI.INK if outline else tint
			var extra := 5.0 if outline else 0.0
			draw_circle(Vector2(36, 76), 17 + extra, color, true, -1, true)
			draw_line(Vector2(49, 76), Vector2(49, 16 - extra), color, 8 + extra * 2)
			draw_line(Vector2(49, 18), Vector2(76, 40), color, 11 + extra * 2)


static func midi(note: String) -> int:
	return PITCH[note.left(-1)] + 12 * (int(note.right(1)) + 1)


static func pitch_scale(note: String) -> float:
	return pow(2, (midi(note) - midi("C5")) / 12.0)


static func by_pitch(notes: Array) -> Array:
	var out := []
	for n in notes:
		if n not in out:
			out.append(n)
	out.sort_custom(func(a, b): return midi(a) < midi(b))
	return out


## The bells for one piece: its own notes, and others from the same melody up to the number for this level.
static func bells_for(notes: Array, melody: Dictionary, level_: int) -> Array:
	var out := by_pitch(notes)
	for n in by_pitch(melody_notes(melody)):
		if out.size() >= MIN_BELLS[level_]:
			break
		if n not in out:
			out.append(n)
	return by_pitch(out)


static func melody_notes(melody: Dictionary) -> Array:
	return melody.notes.map(func(n): return n[0])


## Large bells for low notes on the left, small ones for high notes on the right.
static func bell_rects(count: int, bottom: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var cell := minf(320, 1740.0 / count)
	for i in count:
		var side := maxf(cell * (0.95 - 0.25 * i / maxf(count - 1, 1)), minf(cell, UI.MIN_TOUCH))
		var x := 960 + (i - (count - 1) / 2.0) * cell
		out.append(Rect2(x - side / 2, bottom - side, side, side))
	return out


func _start_task(task: Dictionary) -> void:
	super(task)
	if task.type != "tune":
		return
	Save.mark_seen(task.melody.id)
	_notes = task.notes
	_help = false
	_show_bells(bells_for(_notes, task.melody, level), 760)
	_dots = Dots.new()
	_dots.count = _notes.size()
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(_panel, _dots, Rect2(460, 210, 1000, 100))
	UI.place(_panel, IconButton.new("play", _repeat, UI.GREEN), Rect2(1300, 980, 180, 180))
	_demo(Sound.duration(task.prompt))


func _show_bells(notes: Array, bottom: float) -> void:
	_panel = Control.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.place(self, _panel, Rect2(Vector2.ZERO, SCREEN))
	move_child(_panel, bubble.get_index())  # Bella and the home button stay on top.
	var dim := ColorRect.new()
	dim.color = Color(1, 1, 1, 0.5)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(_panel, dim, Rect2(Vector2.ZERO, SCREEN))
	_bells.clear()
	var rects := bell_rects(notes.size(), bottom)
	for i in notes.size():
		var bell := Bell.new(Color(COLORS[i % COLORS.size()]))
		bell.button_down.connect(_on_bell.bind(notes[i]))
		UI.place(_panel, bell, rects[i])
		UI.pop_in(bell)
		_bells[notes[i]] = bell


func _ring(note: String) -> void:
	Sound.bell(pitch_scale(note))
	var bell: Bell = _bells[note]
	bell.ring()
	var icon := UI.place(_panel, NoteIcon.new(bell.tint), Rect2(bell.position + Vector2(bell.size.x / 2 - 40, -70), Vector2(80, 80)))
	var t := create_tween().set_parallel()
	t.tween_property(icon, "position:y", icon.position.y - 90, 0.8)
	t.tween_property(icon, "modulate:a", 0.0, 0.8)
	t.chain().tween_callback(icon.queue_free)


## Play the piece once. The child may answer afterwards.
func _demo(delay: float) -> void:
	_run += 1
	var run := _run
	_listening = true
	_set_step(0)
	await get_tree().create_timer(delay).timeout
	for note: String in _notes:
		if run != _run:
			return
		_ring(note)
		await get_tree().create_timer(DEMO_STEP).timeout
	if run == _run:
		_listening = false


func _repeat() -> void:
	if accepting and _step < _notes.size():
		Sound.stop()
		_demo(0.3)


func _set_step(step: int) -> void:
	_step = step
	if _dots:
		_dots.colors.clear()
		for note in _notes.slice(0, step):
			_dots.colors.append(_bells[note].tint)
		_dots.queue_redraw()
	for note in _bells:
		_bells[note].glow = _help and step < _notes.size() and note == _notes[step]
		_bells[note].queue_redraw()


func _on_bell(note: String) -> void:
	if not accepting or _listening or current().type != "tune":
		return
	_ring(note)
	if note == _notes[_step]:
		_set_step(_step + 1)
		if _step == _notes.size():
			_listening = true
			_add_note()
			await get_tree().create_timer(0.7).timeout
			right("found_" + current().id, current().text)
		return
	_set_step(0)
	wrong("try_again", Content.line("try_again"))
	if not _help:
		_demo(Sound.duration(Content.line("try_again")))


## Every piece that was found joins the row at the top.
func _add_note() -> void:
	var card := UI.panel(Color.WHITE, 8)
	card.custom_minimum_size = Vector2(120, 126)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photos.add_child(card)
	UI.place(card, NoteIcon.new(), Rect2(10, 13, 100, 100))


func _show_hint(task: Dictionary) -> String:
	if task.type != "tune":
		return super(task)
	_help = true
	_set_step(0)
	return "hint_bell"


func _end_task(task: Dictionary) -> void:
	super(task)
	if _panel:
		_panel.queue_free()
		_panel = null
		_dots = null


## No camera here: a found thing gets a frame and Bella tells about it.
func _take_photo(o: Dictionary) -> void:
	_marks.ring = Rect2()
	_marks.frame = rect_of(o).grow(16)
	_marks.queue_redraw()
	Sound.play("success")
	_tell(o)
	_refresh_controls()


func _finish() -> void:
	await _concert(tasks.filter(func(t): return t.type == "tune")[0].melody)
	super()


func _concert(melody: Dictionary) -> void:
	_show_bells(by_pitch(melody_notes(melody)), 830)
	var murmel := UI.place(_panel, ArtView.new(land.friend), Rect2(730, 150, 460, 470))
	UI.pop_in(murmel)
	await say("concert_" + melody.id, melody.text)
	bubble.pose("cheer")
	for n: Array in melody.notes:
		_ring(n[0])
		await get_tree().create_timer(n[1] * melody.beat).timeout
	await get_tree().create_timer(1.2).timeout
