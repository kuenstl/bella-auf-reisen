class_name MinigameBase
extends Control
## Everything the minigames share: arrival, prompts, hints, level rules, stamp and sticker.
## A minigame overrides _build_world, _start_task, _show_hint and _end_task.

signal task_ready  ## The child may answer now.

var main: Node
var land: Dictionary
var level: int
var rules: Adaptivity
var tasks: Array[Dictionary]
var index := -1
var accepting := false
var bubble := Bubble.new(1190)
var rng := RandomNumberGenerator.new()
var bonus := ""  ## A special sticker earned in this round, shown instead of the usual one.
var _choices: Control


func _init(land_id: String) -> void:
	land = Content.laender[land_id]
	level = Save.data.level
	rules = Adaptivity.new(level)
	rng.randomize()


func _ready() -> void:
	tasks = Tasks.build(land, level, Save.data.missed, Save.data.seen, rng)
	_build_world()
	UI.place(self, bubble, Rect2(20, 860, 1190, 330))
	UI.place(self, IconButton.new("home", main.show_map), Rect2(24, 24, 144, 144))
	bubble.pose("walk")
	await say("arrival_" + land.id, land.lines.arrival)
	bubble.pose("wave")
	var friend := UI.place(self, ArtView.new(land.friend), Rect2(1240, 850, 260, 320)) as Control
	UI.pop_in(friend)
	for line: String in _greeting():
		await say("%s_%s" % [line, land.id], land.lines[line])
	var leave := create_tween()
	leave.tween_property(friend, "position:x", 2000.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	leave.tween_callback(friend.queue_free)
	next_task()


## The whole story only until the stamp is earned. After that a short hello is enough.
func _greeting() -> Array:
	return ["friend_again"] if land.id in Save.data.stamps else ["friend", "goal", "intro"]


func say(id: String, text: String) -> void:
	Sound.say(id, text)
	await get_tree().create_timer(Sound.duration(text)).timeout


func current() -> Dictionary:
	return tasks[index]


func next_task() -> void:
	index += 1
	if index >= tasks.size():
		_finish()
		return
	bubble.pose("idle")
	Save.mark_seen(current().id)
	if current().has("thing"):
		Save.mark_seen(current().thing.id)
	Save.save_game()  # So the next visit brings new tasks even after leaving early.
	_start_task(current())
	Sound.say("task_" + current().id, current().prompt)
	accepting = true
	task_ready.emit()


## Call for a wrong answer. `text` explains what was tapped.
func wrong(id: String, text: String) -> void:
	Sound.play("try_again")
	Save.add_unique("missed", current().id)
	bubble.pose("think")
	if rules.error():
		var hint := _show_hint(current())
		Sound.say(hint, Content.line(hint))
	else:
		Sound.say(id, text)


## Call for the right answer. `text` is the fact to remember.
func right(id: String, text: String) -> void:
	accepting = false
	if rules.success():
		Save.data.missed.erase(current().id)
	bubble.pose("cheer")
	await say(id, "%s %s" % [Content.line("found"), text])
	await _end_task(current())
	next_task()


func _finish() -> void:
	var is_new := Save.add_unique("stamps", land.id)
	var sticker := bonus
	for s: Dictionary in land.stickers:
		if sticker == "" and not s.get("bonus", false) and Save.add_unique("stickers", s.id):
			sticker = s.id
			break
	var up := false
	if Save.data.auto_level:
		up = rules.next_level() > level
		Save.data.level = rules.next_level()
	Save.save_game()
	Sound.play("fanfare")
	if up:
		await say("level_up", Content.line("level_up"))
	main.show_passport(land.id, is_new, sticker)


## The question in large letters, below it the answers side by side.
func _show_choices(q: Dictionary) -> void:
	_choices = Control.new()
	UI.place(self, _choices, Rect2(0, 0, 1920, 1200))
	move_child(_choices, bubble.get_index())  # Bella and the home button stay on top.
	var dim := ColorRect.new()
	dim.color = Color(UI.PAPER, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(_choices, dim, Rect2(0, 0, 1920, 1200))
	var board := UI.place(_choices, UI.panel(UI.CARD, 56), Rect2(260, 170, 1400, 210))
	var title := UI.label(q.prompt, 62)
	UI.place(board, title, Rect2(60, 14, 1280, 182))
	UI.fit_text(title, 62, 40)
	UI.pop_in(board)
	var order := Tasks._shuffled(range(q.options.size()), rng)
	for i in order.size():
		var option: int = order[i]
		var card := AnswerCard.new(q.options[option], i, Vector2(530, 340))
		card.pressed.connect(_answer.bind(option))
		card.set_meta("option", option)
		UI.place(_choices, card, Rect2(960 + (i - order.size() / 2.0) * 570 + 20, 440, 530, 340))
		UI.pop_in(card)


func choice_buttons() -> Array:
	return _choices.get_children().filter(func(c): return c is AnswerCard) if _choices else []


func _answer(option: int) -> void:
	if not accepting:
		return
	var q: Dictionary = current().question
	var tapped: AnswerCard = choice_buttons().filter(func(c): return c.get_meta("option") == option)[0]
	if option == int(q.answer):
		Sound.play("success")
		for card: AnswerCard in choice_buttons():
			if card != tapped and not card.disabled:
				card.close()
		tapped.show_right()
		right("fact_" + q.fact, Content.fact(land.id, q.fact).text)
	else:
		tapped.show_wrong()
		wrong("try_again", Content.line("try_again"))


## Leave only the right answer and, if one is still open, a single wrong one.
func _hint_choices(q: Dictionary) -> String:
	var open_wrong := choice_buttons().filter(func(b): return not b.disabled and b.get_meta("option") != int(q.answer))
	for card: AnswerCard in open_wrong.slice(1):
		card.close()
	return "hint_choice"


func _hide_choices() -> void:
	if _choices:
		_choices.queue_free()
		_choices = null


func _build_world() -> void:
	pass


func _start_task(_task: Dictionary) -> void:
	pass


## Returns the id of the spoken line that explains the hint.
func _show_hint(_task: Dictionary) -> String:
	return "hint"


func _end_task(_task: Dictionary) -> void:
	pass
