class_name ClockGame
extends MinigameBase
## Steiermark: the clock of the Uhrturm in Graz has stopped. Every time that is set right strikes the
## bell and brings something from the Steiermark into the picture.

const SCREEN := Vector2(1920, 1200)
const CLOCK := Rect2(890, 150, 690, 690)
const CONFIRM := Rect2(1655, 395, 200, 200)
const STEP := {1: 60, 2: 30, 3: 15}
const THING_SIZE := 270.0

var _panel: Control
var _clock: ClockFace
var _confirm: IconButton
var _solved := 0


func _build_world() -> void:
	UI.place(self, ArtView.new(land.scene), Rect2(Vector2.ZERO, SCREEN))


static func spot_rect(spot: Array) -> Rect2:
	return Rect2(spot[0] - THING_SIZE / 2, spot[1] - THING_SIZE, THING_SIZE, THING_SIZE)


func _open_panel() -> void:
	_panel = Control.new()
	UI.place(self, _panel, Rect2(Vector2.ZERO, SCREEN))
	move_child(_panel, bubble.get_index())  # Bella and the home button stay on top.
	var dim := ColorRect.new()
	dim.color = Color(1, 1, 1, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(_panel, dim, Rect2(Vector2.ZERO, SCREEN))
	_clock = ClockFace.new()
	_clock.step = STEP[level]


func _start_task(task: Dictionary) -> void:
	if task.type == "choice":
		_show_choices(task.question)
		return
	_open_panel()
	var start := start_time(task.time, STEP[level], rng)
	_clock.set_time(start[0], start[1])
	_clock.turned.connect(_clear_badge)
	UI.place(_panel, _clock, CLOCK)
	UI.pop_in(_clock)
	var board := UI.place(_panel, UI.panel(UI.CARD, 50), Rect2(210, 190, 600, 610))
	var art := ArtView.new(task.thing.art)
	art.centered = true
	UI.place(board, art, Rect2(70, 30, 460, 360))
	var time := UI.place(board, UI.label(task.board, 84, UI.RED), Rect2(20, 400, 560, 190)) as Label
	UI.fit_text(time, 84, 44)
	_confirm = IconButton.new("check", _check, UI.GREEN)
	UI.place(_panel, _confirm, CONFIRM)


## The stopped clock never shows the right time by accident, not even in one of the two hands.
static func start_time(target: Array, step: int, rng_: RandomNumberGenerator) -> Array:
	var h := (int(target[0]) + rng_.randi_range(3, 8)) % 12 + 1
	var m := 0
	if step < 60 and int(target[1]) == 0:
		m = 30
	return [h, m]


## The cross of a wrong try goes away as soon as the hands move again.
func _clear_badge() -> void:
	for c in _clock.get_children():
		if c is Feedback.Badge:
			c.queue_free()


func _check() -> void:
	if not accepting:
		return
	_clear_badge()
	if not _clock.shows(current().time):
		Feedback.wrong(_clock)
		wrong("clock_%d_%d" % [_clock.hour, _clock.minute], Content.line("clock_shows") % ClockFace.words(_clock.hour, _clock.minute))
		return
	accepting = false
	_clock.enabled = false
	_clock.help = []
	_confirm.hide()
	Feedback.right(_clock)
	# The bell strikes the hour; for half and quarter hours one to three times, as church clocks do.
	var strikes := _clock.hour if _clock.minute == 0 else _clock.minute / 15
	for i in strikes:
		Sound.bell(0.5 if _clock.minute == 0 else 0.75)
		await get_tree().create_timer(0.4).timeout
	await get_tree().create_timer(0.5).timeout
	_close_panel()
	var thing := UI.place(self, ArtView.new(current().thing.art), spot_rect(land.spots[_solved]))
	move_child(thing, 1 + _solved)  # In front of the scene, behind everything else.
	UI.pop_in(thing)
	_solved += 1
	Sound.play("success")
	var fact: String = current().thing.fact
	right("fact_" + fact, Content.fact(land.id, fact).text)


func _close_panel() -> void:
	if _panel:
		_panel.queue_free()
		_panel = null


func _show_hint(task: Dictionary) -> String:
	if task.type == "choice":
		return _hint_choices(task.question)
	_clock.help = task.time
	return "hint_clock"


func _end_task(_task: Dictionary) -> void:
	_hide_choices()


## Once, before the first stamp: on the real Uhrturm the hands are the other way round.
func _finish() -> void:
	if land.id not in Save.data.stamps:
		_open_panel()
		_clock.enabled = false
		_clock.set_time(3, 0)
		UI.place(_panel, _clock, CLOCK)
		UI.place(_panel, ArtView.new("uhrturm"), Rect2(260, 170, 480, 670))
		UI.pop_in(_clock)
		bubble.pose("think")
		create_tween().tween_property(_clock, "swap", 1.0, 1.2).set_delay(2.5).set_trans(Tween.TRANS_SINE)
		await say("surprise_" + land.id, land.lines.surprise)
		_close_panel()
	super()
