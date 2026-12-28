extends Node
## A robot player that uses real touch positions and takes screenshots.
## Run: xvfb-run godot --path . --fixed-fps 60 res://tests/playthrough.tscn -- level=1 out=/tmp/shots

var level := 1
var land := "wien"
var out := "/tmp/shots"
var main: Control
var problems := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("level="):
			level = int(a.trim_prefix("level="))
		elif a.begins_with("land="):
			land = a.trim_prefix("land=")
		elif a.begins_with("out="):
			out = a.trim_prefix("out=")
	DirAccess.make_dir_recursive_absolute(out)
	Save.path = "user://playthrough_%s_%d.json" % [land, level]
	DirAccess.remove_absolute(Save.path)
	Save.load_game()
	Save.data.level = level
	if land == "kaernten" and level == 3:
		Save.data.gates = 10  # One visit before the end.
	# Draw only the captured frames. Needs --fixed-fps 60; remove if the game gets GPU particles.
	RenderingServer.render_loop_enabled = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.size = Vector2(1920, 1200)
	_run()


func expect(ok: bool, what: String) -> void:
	if not ok:
		problems += 1
		printerr("PROBLEM %s level %d: %s" % [land, level, what])


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func tap(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		get_viewport().push_input(e, true)
		await get_tree().process_frame


func tap_control(c: Control) -> void:
	await tap(c.get_global_transform() * (c.size / 2))


func find_button(node: Node, text: String) -> Button:
	for b: Button in node.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion() and (b.text == text or (b is IconButton and b.icon_name == text)):
			return b
	expect(false, "button missing: " + text)
	return null


func shot(id: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	get_viewport().get_texture().get_image().save_jpg("%s/%sL%d_%s.jpg" % [out, "" if land == "wien" else land + "_", level, id], 0.9)
	_check_layout(id)


## Touch targets and text overflow on whatever is visible right now.
func _check_layout(id: String) -> void:
	for b: Button in main.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and minf(b.size.x, b.size.y) < UI.MIN_TOUCH:
			expect(false, "%s: button '%s' too small %s" % [id, b.text, b.size])
		if b.get_minimum_size().x > b.size.x + 1:
			expect(false, "%s: button '%s' text too wide" % [id, b.text])
	for l: Label in main.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text == "":
			continue
		if not Rect2(-1, -1, 1922, 1202).encloses(l.get_global_rect()):
			expect(false, "%s: label '%s' is off screen" % [id, l.text])
		if UI.text_height(l) > l.size.y + 3 or l.get_visible_line_count() < l.get_line_count():
			expect(false, "%s: label '%s' overflows" % [id, l.text])


func _run() -> void:
	await wait(1.5)
	await _read_story()
	await wait(1.5)
	await shot("01_map")
	var map: MapScreen = main.screen
	await tap(map.pin("tirol"))
	await wait(1)
	await shot("02_tirol")
	expect(map._rails.way.is_empty(), "no railway on the map before the trip")
	await tap(map.pin(land))
	await wait(2.4)
	await shot("03_train")
	expect(map._rails.way == MapScreen.route("niederoesterreich" if land == "wien" else "wien", land), "only the line of this trip is shown")
	expect(map._rails.travelled.size() > 1, "the train leaves a golden line behind")
	for i in 40:
		if main.screen != map:
			break
		await wait(0.2)
	expect(Save.data.at == land, "Bella remembers where she is")
	expect(main.screen is MinigameBase, "tapping the place starts the game")
	if main.screen is ClockGame:
		await _play_clock(main.screen)
	elif main.screen is GateGame:
		await _play_gates(main.screen)
	else:
		await _play_places(main.screen)
	await _after_round()


## Wien and Salzburg: walk through the places.
func _play_places(game: FotoSafari) -> void:
	await wait(Sound.duration(game.land.lines.arrival))
	expect(Sound.last_id == "friend_" + land, "the friend is introduced")
	await shot("04_friend")
	var toured := false
	var missed_bell := false
	for n in game.tasks.size():
		if not game.accepting:
			await game.task_ready
		await wait(1.2)
		var task := game.current()
		# A pyramid must not stand around while the child looks for something else.
		expect(game._hidden.get("id", "") == (task.id if task.get("object", {}).has("hidden") else ""), "only the thing asked for is hidden")
		await shot("1%d_%s_%s" % [n, task.type, task.id])
		if task.type == "tune":
			await _play_bells(game, not missed_bell)
			missed_bell = true
			expect(task.id in Save.data.seen, "task %s is remembered" % task.id)
			continue
		if n > 0 and not toured:
			toured = true
			await _visit_everything(game)
		if n == 0:
			await _miss(game)
			await _miss(game)
			await wait(1.2)
			await shot("1%d_hint" % n)
		if task.type != "choice":
			await _walk_to(game, task.object)
		if task.type == "choice":
			var wrong: Array = game.choice_buttons().filter(func(b): return b.get_meta("option") != int(task.question.answer))
			await tap_control(wrong[0])
			expect(wrong[0].disabled and game.current() == task, "wrong answer keeps the question open")
			await wait(0.5)
			for b in game.choice_buttons():
				if b.get_meta("option") == int(task.question.answer):
					await tap_control(b)
					expect(_ticked(b), "the right answer gets a tick")
					break
		else:
			await tap(game._world.get_global_transform() * FotoSafari.rect_of(task.object).get_center())
		await wait(0.6)
		if n <= 1 or task.type != "find":
			await shot("1%d_found" % n)
		expect(not game.accepting, "task %s was solved" % task.id)
		expect(task.id in Save.data.seen, "task %s is remembered" % task.id)
	if game is ConcertGame:
		while game.index < game.tasks.size():
			await wait(0.2)
		await wait(Sound.duration(Sound.last_text) + 1)
		await shot("7_concert")


## Stamp, sticker, map, settings, second visit and break.
func _after_round() -> void:
	while not main.screen is PassportScreen:
		await wait(0.5)
	await wait(1.5)
	await shot("20_stamp")
	for i in 30:  # The card appears when the spoken line has ended.
		if main.screen._card:
			break
		await wait(0.5)
	await wait(0.5)
	await shot("21_sticker")
	expect(Save.data.stamps == [land] and Save.data.stickers.size() == 1, "stamp and sticker saved")
	await tap_control(find_button(main.screen, "Schön!"))
	await wait(0.5)
	await shot("22_passport")
	await tap_control(find_button(main.screen, "home"))
	await wait(1)
	expect(main.screen is MapScreen, "back on the map")
	expect(Sound.last_id == ("next_steiermark" if land == "wien" else "next_wien"), "Bella names the next stamp")
	expect(MapScreen.here() == land, "the train waits where Bella is")
	await shot("23_map_done")
	await tap_control(find_button(main.screen, "gear"))
	await wait(0.5)
	var s: SettingsScreen = main.screen
	await shot("31_settings")
	for page in ["Über das Spiel", "Von vorne beginnen"]:
		await tap_control(find_button(s, page))
		await wait(0.3)
		await shot("32_" + page.left(4))
		s._show_settings()
		await wait(0.2)
	# A second visit greets shortly, gives no second stamp, and says so.
	var hello := "friend_restart_" if Save.data.gates == GateGame.GATES else "friend_again_"
	main.play(land)
	var game: MinigameBase = main.screen
	await wait(Sound.duration(game.land.lines.arrival) + 1)
	expect(Sound.last_id == hello + land, "short hello on the second visit")
	await shot("35_again")
	main.show_passport(land, false, "")
	await wait(1)
	expect(Sound.last_id == "stamp_again_" + land, "no second stamp is promised")
	await shot("36_stamp_again")
	await tap_control(find_button(main.screen, "right"))
	await wait(0.3)
	expect(main.screen._page_land != land, "the arrow turns to the next sticker page")
	await shot("37_next_page")
	main._go(StartScreen.new())  # Used in the browser only.
	await wait(0.5)
	await shot("39_start")
	await tap_control(find_button(main.screen, "play"))
	await wait(0.5)
	expect(main.screen is MapScreen, "start button opens the map")
	main._go(SleepScreen.new())
	await wait(0.5)
	await shot("40_sleep")
	# Starting again clears everything and tells the story once more.
	main.show_settings()
	await wait(0.3)
	await tap_control(find_button(main.screen, "Von vorne beginnen"))
	await wait(0.3)
	await tap_control(find_button(main.screen, "Ja, von vorne"))
	await wait(1)
	expect(main.screen is StoryScreen and Save.data.stamps.is_empty() and Save.data.stickers.is_empty(), "a new start begins with the story")
	DirAccess.remove_absolute(Save.path)
	print("playthrough %s level %d done, %d problems" % [land, level, problems])
	get_tree().quit(1 if problems else 0)


## Turn every page of the opening, once back, and on to the map.
func _read_story() -> void:
	expect(main.screen is StoryScreen, "the game starts with the story")
	var story: StoryScreen = main.screen
	for i in Content.common.story.size():
		await wait(0.6)
		expect(story.page == i, "story page %d" % i)
		expect(Sound.last_id == "story_" + Content.common.story[i].id, "story page %d is spoken" % i)
		await shot("00_story_%d" % i)
		if i == 1:
			await tap_control(story._back)
			await wait(0.3)
			expect(story.page == 0 and not story._back.visible, "a page back")
			await tap_control(story._next)
			await wait(0.3)
		await tap_control(story._next)
	expect(main.screen is MapScreen, "the story leads to the map")


## Kärnten: solve every puzzle, the first one with mistakes. Starts at gate 12 on level 3 to see the end.
func _play_gates(game: GateGame) -> void:
	await wait(Sound.duration(game.land.lines.arrival))
	expect(Sound.last_id == "friend_" + land, "the friend is introduced")
	await shot("04_friend")
	var before: int = Save.data.gates
	for n in game.tasks.size():
		if not game.accepting:
			await game.task_ready
		await wait(0.8)
		var task := game.current()
		await shot("1%d_%s" % [n, task.id])
		if task.type == "choice":
			for b in game.choice_buttons():
				if b.get_meta("option") == int(task.question.answer):
					await tap_control(b)
					expect(_ticked(b), "the right answer gets a tick")
					break
		elif task.id == "pairs":
			await _find_pairs(game, n == 0)
		else:
			var wrong: Array = game._options.filter(func(c): return c.thing.id != task.thing.id)
			for i in (2 if n == 0 else 1):
				await tap_control(wrong.filter(func(c): return not c.disabled)[0])
				await wait(0.3)
			expect(wrong.any(func(c): return c.disabled) and game.current() == task and game.accepting, "a wrong picture keeps the puzzle open")
			if n == 0:
				expect(Sound.last_id == "hint_choice", "help after two mistakes")
			for c in game._options:
				if c.thing.id == task.thing.id:
					await tap_control(c)
					expect(_ticked(c), "the right picture gets a tick")
					break
		await wait(0.7)
		expect(not game.accepting, "puzzle %s was solved" % task.id)
		await shot("1%d_done" % n)
	while Save.data.gates < before + game.tasks.size():
		await wait(0.1)
	await wait(0.4)
	await shot("60_gates")
	if Save.data.gates == GateGame.GATES:
		await wait(3)
		expect("sticker_schluessel" in Save.data.stickers, "the last gate brings the golden key")
		await shot("61_treasure")


## Steiermark: turn the hands by dragging, the first time with two mistakes.
func _play_clock(game: ClockGame) -> void:
	await wait(Sound.duration(game.land.lines.arrival))
	expect(Sound.last_id == "friend_" + land, "the friend is introduced")
	await shot("04_friend")
	for n in game.tasks.size():
		if not game.accepting:
			await game.task_ready
		await wait(0.8)
		var task := game.current()
		await shot("1%d_%s" % [n, task.id])
		if task.type == "choice":
			for b in game.choice_buttons():
				if b.get_meta("option") == int(task.question.answer):
					await tap_control(b)
					break
		else:
			var clock := game._clock
			if n == 0:
				for i in 2:
					await tap_control(game._confirm)
					await wait(0.4)
					expect(game.current() == task and game.accepting, "a wrong time keeps the task open")
				expect(Sound.last_id == "hint_clock" and clock.help == task.time, "the right place glows after two mistakes")
				await shot("6_clock_hint")
			await _turn(clock, clock.tip(ClockFace.hour_angle(clock.hour, clock.minute), false), clock.tip(ClockFace.hour_angle(task.time[0], 0), false))
			if clock.step < 60:
				await _turn(clock, clock.tip(ClockFace.minute_angle(clock.minute), true), clock.tip(ClockFace.minute_angle(task.time[1]), true))
			await wait(0.3)
			expect(clock.shows(task.time), "%s: the clock shows %s" % [task.id, ClockFace.words(clock.hour, clock.minute)])
			expect(not clock.get_children().any(func(c): return c is Feedback.Badge), "the cross is gone after turning")
			await shot("6_set_%d" % n)
			await tap_control(game._confirm)
			while game._panel:  # The bell strikes.
				await wait(0.2)
		await wait(0.6)
		expect(not game.accepting, "%s was solved" % task.id)
		await shot("1%d_done" % n)
	while Sound.last_id != "surprise_" + land:
		await wait(0.2)
	await wait(4.5)
	await shot("61_surprise")


func _turn(clock: ClockFace, from: Vector2, to: Vector2) -> void:
	var center := clock.size / 2
	var to_screen := clock.get_global_transform()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = to_screen * from
	press.global_position = press.position
	get_viewport().push_input(press, true)
	for i in range(1, 11):
		await get_tree().process_frame
		var move := InputEventMouseMotion.new()
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		move.position = to_screen * (center + Vector2.from_angle(lerp_angle((from - center).angle(), (to - center).angle(), i / 10.0)) * (to - center).length())
		move.global_position = move.position
		get_viewport().push_input(move, true)
	var release := press.duplicate()
	release.pressed = false
	release.position = to_screen * to
	release.global_position = release.position
	get_viewport().push_input(release, true)
	await get_tree().process_frame


func _find_pairs(game: GateGame, miss: bool) -> void:
	if miss:
		var a: GateGame.Card = game._cards[0]
		var b: GateGame.Card = game._cards.filter(func(c): return c.thing.id != a.thing.id)[0]
		for i in game.current().things.size() * 2:
			for c in [a, b]:
				await tap_control(c)
				await wait(0.3)
			await wait(1.9)
			expect(not a.face_up and not b.face_up, "different cards turn back")
		expect(Sound.last_id == "hint_pair", "help after a long search")
	for c in game._cards.duplicate():
		if c.face_up:
			continue
		await tap_control(c)
		await wait(0.3)
		if miss:
			expect(game._partner(c).glow, "the partner glows")
			await shot("6_pair_help")
			miss = false
		await tap_control(game._partner(c))
		await wait(0.4)
	await wait(0.6)


## Listen, then ring the bells. With `miss` first two wrong bells, which must bring the glowing help.
func _play_bells(game: ConcertGame, miss: bool) -> void:
	var task := game.current()
	while game._listening:
		await wait(0.2)
	await shot("6_%s" % task.id)
	if miss:
		for i in 2:
			while game._listening:
				await wait(0.2)
			var others: Array = game._bells.keys().filter(func(b): return b != task.notes[0])
			await tap_control(game._bells[others[0]])
			await wait(0.3)
		expect(Sound.last_id == "hint_bell" and game._bells[task.notes[0]].glow, "the right bell glows after two misses")
		await shot("6_hint")
	for note: String in task.notes:
		expect(game.current() == task and game.accepting, "the piece is not finished too early")
		await tap_control(game._bells[note])
		await wait(0.3)
	await wait(0.8)
	expect(not game.accepting, "%s was played" % task.id)
	await shot("6_%s_done" % task.id)


func _ticked(card: Control) -> bool:
	return card.get_children().any(func(c): return c is Feedback.Badge and c.ok)


## Follow the arrows to the thing, exactly as a child would.
func _walk_to(game: FotoSafari, o: Dictionary) -> void:
	for i in 6:
		var direction := game.direction_to(o)
		if direction == 0:
			break
		var arrow := game._left if direction < 0 else game._right
		expect(arrow.visible, "arrow towards %s is visible" % o.id)
		if game._guided:
			expect(arrow.glow, "arrow towards %s glows" % o.id)
		await tap_control(arrow)
		await wait(1.0)
	expect(game.is_here(o), "reached %s" % o.id)
	await shot("5_at_" + o.id)


## Every place can be reached, and walking is not an error.
func _visit_everything(game: FotoSafari) -> void:
	if game.current().type == "choice":
		return
	var before := game.rules.errors
	while game._left.visible:
		await tap_control(game._left)
		await wait(1.0)
	for i in game.land.places.size():
		expect(game.place == i, "place %d reached" % i)
		await shot("4_place_%d" % i)
		if i < game.land.places.size() - 1:
			await tap_control(game._right)
			await wait(1.0)
	expect(not game._right.visible, "no arrow after the last place")
	expect(game.rules.errors == before, "walking is not an error")


func _miss(game: FotoSafari) -> void:
	var before := game.rules.errors
	for pos in [Vector2(960, 230), Vector2(960, 700), Vector2(600, 600), Vector2(400, 350)]:
		if not (game.is_here(game.current().object) and FotoSafari.touch_rect(game.current().object).has_point(pos)):
			await tap(pos)
			expect(game.rules.errors == before + 1, "wrong tap is counted")
			await wait(0.6)
			return
