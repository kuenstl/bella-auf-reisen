extends Node
## Run: godot --headless --path . res://tests/unit.tscn

var failed := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _ready() -> void:
	Save.path = "user://test_save.json"
	_adaptivity()
	_tasks()
	_concert()
	_gates()
	_clock()
	_shadows()
	_save()
	_map()
	_rails()
	_objects()
	_texts()
	_voices()
	DirAccess.remove_absolute(Save.path)
	print("%d checks, %d failed" % [checks, failed])
	get_tree().quit(1 if failed else 0)


func _adaptivity() -> void:
	var a := Adaptivity.new(1)
	check(not a.error(), "first error gives no hint")
	check(a.error(), "second error gives a hint")
	check(not a.error(), "hint appears only once per task")
	check(not a.success(), "solved after errors is not a first try")
	check(a.next_level() == 1, "level stays after one hint")
	for i in 3:
		check(a.success(), "first try %d" % i)
	check(a.next_level() == 2, "three first tries raise the level")
	a.error()
	check(a.streak == 0, "error resets the streak")
	a = Adaptivity.new(3)
	for i in 3:
		a.success()
	check(a.next_level() == 3, "level 3 is the maximum")
	for i in 2:
		a.error()
		a.error()
		a.success()
	check(a.next_level() == 2, "two hints lower the level")
	a = Adaptivity.new(1)
	for i in 2:
		a.error()
		a.error()
		a.success()
	check(a.next_level() == 1, "level 1 is the minimum")


func _tasks() -> void:
	var land: Dictionary = Content.laender.wien
	var rng := RandomNumberGenerator.new()
	for s in 40:
		rng.seed = s
		check(Tasks.build(land, 1, [], [], rng).size() == 4, "level 1 has 4 tasks")
		check(Tasks.build(land, 2, [], [], rng).size() == 5, "level 2 has 5 tasks")
		check(Tasks.build(land, 3, [], [], rng).size() == 7, "level 3 has 7 tasks")
		for t in Tasks.build(land, 1, [], [], rng):
			check(t.type == "find" and t.object.level_min == 1, "level 1 only uses easy objects")
		var ids := Tasks.build(land, 3, ["fiaker", "q_people"], land.objects.map(func(o): return o.id), rng).map(func(t): return t.id)
		check("fiaker" in ids and "q_people" in ids, "missed tasks come back")
		var unique := {}
		for id in ids:
			unique[id] = true
		check(unique.size() == ids.size(), "no task appears twice")
	for level in [1, 2, 3]:
		for s in 20:
			rng.seed = s
			_visits(land, level, rng)


## Several visits in a row must bring new tasks, even if some were missed.
func _visits(land: Dictionary, level: int, rng: RandomNumberGenerator) -> void:
	Save.reset_progress()
	var last: Array = []
	var asked := {}
	var facts := {}
	for visit in 4:
		var tasks := Tasks.build(land, level, [], Save.data.seen, rng)
		var ids: Array = tasks.map(func(t): return t.id)
		check(not ids.any(func(id): return id in last), "level %d visit %d repeats nothing from the visit before" % [level, visit])
		facts.clear()
		for t in tasks:
			var fact: String = t.get("question", t.get("object", {})).get("fact", t.id)
			check(not facts.has(fact), "fact %s is told once per round" % fact)
			facts[fact] = true
			asked[t.id] = true
			Save.mark_seen(t.id)
		last = ids
	check(asked.size() >= {1: 12, 2: 17, 3: 26}[level], "level %d: %d different tasks in four visits" % [level, asked.size()])
	var again := Tasks.build(land, level, Save.data.seen.duplicate(), Save.data.seen, rng)
	check(again.filter(func(t): return t.id in last).size() <= 2, "missing everything does not repeat the round")


func _concert() -> void:
	var land: Dictionary = Content.laender.salzburg
	var rng := RandomNumberGenerator.new()
	check(is_equal_approx(ConcertGame.pitch_scale("C5"), 1.0) and is_equal_approx(ConcertGame.pitch_scale("C6"), 2.0), "an octave doubles the pitch")
	check(ConcertGame.midi("A4") == 69 and ConcertGame.midi("Eb5") == 75, "notes are read correctly")
	for level in [1, 2, 3]:
		for s in 20:
			rng.seed = s
			Save.reset_progress()
			var last: Array = []
			var melodies := {}
			for visit in 5:
				var tasks := Tasks.build(land, level, [], Save.data.seen, rng)
				check(tasks.map(func(t): return t.type).filter(func(t): return t != "choice") == ["find", "tune", "find", "tune", "find", "tune"], "every search is followed by a piece of the melody")
				check(tasks.size() == 6 + Tasks.QUESTION_COUNT[level], "level %d: number of questions" % level)
				var ids: Array = tasks.filter(func(t): return t.type != "tune").map(func(t): return t.id)
				check(not ids.any(func(id): return id in last), "level %d visit %d repeats nothing from the visit before" % [level, visit])
				last = ids
				for t in tasks:
					Save.mark_seen(t.id)
					if t.type == "tune":
						Save.mark_seen(t.melody.id)
						melodies[t.melody.id] = true
						var bells := ConcertGame.bells_for(t.notes, t.melody, level)
						check(bells.size() >= ConcertGame.MIN_BELLS[level] and bells.size() <= 6, "level %d: %d bells" % [level, bells.size()])
						check(t.notes.all(func(n): return n in bells), "every note has a bell")
			check(melodies.size() == 5, "five visits bring five melodies")
	for count in range(3, 13):
		var before := Rect2()
		for rect in ConcertGame.bell_rects(count, 760):
			check(Rect2(0, 0, 1920, 1200).encloses(rect) and rect.size.x >= 140 and not rect.intersects(before), "%d bells fit side by side" % count)
			before = rect
	for melody: Dictionary in land.melodies:
		check(ConcertGame.by_pitch(ConcertGame.melody_notes(melody)).size() <= ConcertGame.COLORS.size(), "enough colours for " + melody.id)


func _gates() -> void:
	var land: Dictionary = Content.laender.kaernten
	var rng := RandomNumberGenerator.new()
	for level in [1, 2, 3]:
		for s in 40:
			rng.seed = s
			Save.reset_progress()
			var last: Array = []
			for visit in 4:
				var tasks := Tasks.build(land, level, [], Save.data.seen, rng)
				check(tasks.size() == 3 + Tasks.QUESTION_COUNT[level], "level %d: number of gates in one visit" % level)
				var about: Array = []
				for t in tasks:
					about.append(t.thing.id if t.has("thing") else t.id)
					Save.mark_seen(about.back())
					if t.id == "pairs":
						check(t.things.size() == Tasks.PAIRS[level] and _distinct(t.things), "level %d: pairs" % level)
					elif t.has("options"):
						check(t.options.size() == Tasks.OPTIONS[level] and _distinct(t.options) and t.thing in t.options, "level %d: options of %s" % [level, t.id])
					if t.id == "row":
						var n: int = t.pattern.length()
						check(t.row.size() > n and t.row.size() <= 7, "a full pattern is shown")
						check((t.row + [t.thing])[t.row.size() - n] == t.thing, "the row goes on as it began")
				check(not about.any(func(id): return id in last), "level %d visit %d repeats nothing from the visit before" % [level, visit])
				last = about
	var controls := [Rect2(300, 1000, 910, 180), Rect2(20, 860, 290, 330), Rect2(24, 24, 144, 144)]
	for p: Array in land.gates:
		var door := GateGame.Way.tower(p)
		check(Rect2(0, 0, 1920, 1200).encloses(door) and not controls.any(func(c): return c.intersects(door)), "gate at %s can be seen" % [p])
	for a in land.gates.size():  # No tower hides the door of another one.
		var tower := GateGame.Way.tower(land.gates[a])
		var door := Rect2(tower.position + tower.size * Vector2(0.3, 0.65), tower.size * Vector2(0.4, 0.35))
		for b in land.gates.size():
			if a != b and land.gates[b][1] > land.gates[a][1]:
				check(not GateGame.Way.tower(land.gates[b]).intersects(door), "gate %d does not hide gate %d" % [b + 1, a + 1])
	# After the last gate everything starts again, and never more gates are opened than there are.
	for open in [0, 12, 13, 14]:
		Save.reset_progress()
		Save.data.gates = open
		var game := GateGame.new("kaernten")
		game.tasks = Tasks.build(land, 3, [], [], rng)
		game._build_world()
		check(Save.data.gates + game.tasks.size() <= 14 and game.tasks.size() == mini(5, 14 - open % 14), "%d gates are open, %d to do" % [open, game.tasks.size()])
		check(game._again == (open == 14), "starts again only after the last gate")
		game.bubble.free()
		game.free()
	Save.reset_progress()


func _clock() -> void:
	var land: Dictionary = Content.laender.steiermark
	var rng := RandomNumberGenerator.new()
	check(ClockFace.words(8, 0) == "8 Uhr" and ClockFace.words(8, 15) == "Viertel nach 8", "names of times")
	check(ClockFace.words(11, 30) == "halb 12" and ClockFace.words(12, 30) == "halb 1" and ClockFace.words(12, 45) == "Viertel vor 1", "half hours name the next hour")
	check(is_equal_approx(ClockFace.hour_angle(11, 30), deg_to_rad(345)) and is_equal_approx(ClockFace.hour_angle(12, 0), 0), "the short hand stands between two hours at half past")
	for level in [1, 2, 3]:
		var step: int = ClockGame.STEP[level]
		for s in 40:
			rng.seed = s
			Save.reset_progress()
			var last: Array = []
			for visit in 4:
				var tasks := Tasks.build(land, level, [], Save.data.seen, rng)
				var clocks := tasks.filter(func(t): return t.type == "clock")
				check(clocks.size() == Tasks.CLOCK_KINDS[level].size() and clocks.size() <= land.spots.size(), "level %d: times in one round" % level)
				check(tasks.size() == clocks.size() + Tasks.QUESTION_COUNT[level], "level %d: number of questions" % level)
				var about: Array = tasks.map(func(t): return t.thing.id if t.has("thing") else t.id)
				check(not about.any(func(id): return id in last), "level %d visit %d repeats nothing from the visit before" % [level, visit])
				last = about
				var facts := {}
				for t in tasks:
					facts[t.thing.fact if t.has("thing") else t.question.fact] = true
				check(facts.size() == tasks.size(), "no fact is told twice in one round")
				for id in about:
					Save.mark_seen(id)
				for t in clocks:
					check(int(t.time[1]) % step == 0, "level %d can show %s" % [level, t.time])
					var start := ClockGame.start_time(t.time, step, rng)
					check(start[0] != int(t.time[0]) and int(start[1]) % step == 0 and start[0] >= 1 and start[0] <= 12, "the clock starts with another time")
	# Both hands can be turned to every time, in any order, by dragging only.
	var face := ClockFace.new()
	add_child(face)
	face.size = ClockGame.CLOCK.size
	for step in [60, 30, 15]:
		face.step = step
		for h in range(1, 13):
			for m in range(0, 60, step):
				face.set_time((h + 4) % 12 + 1, 30 if step < 60 else 0)
				_drag(face, face.tip(ClockFace.hour_angle(face.hour, face.minute), false), face.tip(ClockFace.hour_angle(h, 0), false))
				if step < 60:
					_drag(face, face.tip(ClockFace.minute_angle(face.minute), true), face.tip(ClockFace.minute_angle(m), true))
				check(face.shows([h, m]), "step %d: turned to %s, shows %s" % [step, ClockFace.words(h, m), ClockFace.words(face.hour, face.minute)])
	for h in range(1, 13):  # A shaky finger on a number, whatever the long hand shows.
		for m in [0, 15, 30]:
			for shake in [-7, 0, 7]:
				check(ClockFace.hour_at(fposmod(h * 30 + shake, 360), m) == h, "a finger on the %d means %d (%d minutes, %d degrees off)" % [h, h, m, shake])
		for m in [0, 15, 30, 45]:  # And a finger where the hand belongs.
			for shake in [-5, 0, 5]:
				check(ClockFace.hour_at(fposmod(h * 30 + m * 0.5 + shake, 360), m) == h, "%s stays %s" % [ClockFace.words(h, m), h])
	face.set_time(12, 0)  # Both hands on top of each other.
	check(face._hand_at(face.size / 2 + Vector2(0, -250)) == "minute" and face._hand_at(face.size / 2 + Vector2(0, -100)) == "hour", "outside is the long hand, inside the short one")
	face.free()
	# The figures of the real Glockenspiel dance at 11, 3 and 6 o'clock.
	var bells: Dictionary = land.things.filter(func(t): return t.id == "uhr_glocken")[0]
	for kind in ["full", "half", "riddle"]:
		check(int(bells[kind].time[0]) in [11, 3, 6] and bells[kind].time[1] == 0, "true time of the Glockenspiel")
	for spot: Array in land.spots:
		var r := ClockGame.spot_rect(spot)
		check(Rect2(0, 0, 1920, 1200).encloses(r) and not r.intersects(Rect2(300, 1000, 910, 180)) and not r.intersects(Rect2(20, 860, 290, 330)), "place %s is free" % [spot])
	check(not ClockGame.CLOCK.intersects(ClockGame.CONFIRM) and ClockGame.CLOCK.end.y < 1000, "the clock covers no button")
	Save.reset_progress()


func _drag(face: ClockFace, from: Vector2, to: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = from
	face._gui_input(press)
	var center := face.size / 2
	for i in range(1, 13):  # Along the circle, as a finger does.
		var move := InputEventMouseMotion.new()
		var angle := lerp_angle((from - center).angle(), (to - center).angle(), i / 12.0)
		move.position = center + Vector2.from_angle(angle) * (to - center).length()
		face._gui_input(move)
	press.pressed = false
	face._gui_input(press)


## A plate or a board turns every dish into the same dark oval. Compares the outlines on a small grid.
func _shadows() -> void:
	const N := 48
	var masks := {"a plain oval": []}
	for i in N * N:
		masks["a plain oval"].append(Vector2(i % N + 0.5 - N / 2.0, i / N + 0.5 - N / 2.0).length() < N / 2.0)
	for t: Dictionary in Content.laender.kaernten.things:
		var img: Image = load(ArtView.path_for(t.art)).get_image()
		if img.is_compressed():
			img.decompress()
		img.resize(N, N, Image.INTERPOLATE_BILINEAR)
		var mask := []
		for i in N * N:
			mask.append(img.get_pixel(i % N, i / N).a > 0.5)
		masks[t.name] = mask
	var names: Array = masks.keys()
	for a in names.size():
		for b in range(a + 1, names.size()):
			var both := 0
			var any := 0
			for i in N * N:
				both += int(masks[names[a]][i] and masks[names[b]][i])
				any += int(masks[names[a]][i] or masks[names[b]][i])
			check(float(both) / any < 0.8, "the shadows of %s and %s differ (%.2f)" % [names[a], names[b], float(both) / any])


func _distinct(things: Array) -> bool:
	var ids := {}
	for t in things:
		ids[t.id] = true
	return ids.size() == things.size()


func _save() -> void:
	Save.data.level = 2
	Save.data.stamps = ["wien"]
	Save.data.voice_volume = 0.4
	Save.save_game()
	Save.data = {}
	Save.load_game()
	check(Save.data.level == 2 and Save.data.stamps == ["wien"] and Save.data.voice_volume == 0.4, "save and reload")
	check(typeof(Save.data.level) == TYPE_INT, "level is a whole number after loading")
	var f := FileAccess.open(Save.path, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	Save.load_game()
	check(Save.data.level == 1 and Save.data.stamps.is_empty(), "broken save starts fresh")
	Save.data.stamps.append("wien")
	Save.data.story = true
	Save.data.gates = 5
	Save.reset_progress()
	Save.reset_progress()
	check(Save.data.stamps.is_empty() and Save.DEFAULTS.stamps.is_empty() and not Save.data.story and Save.data.gates == 0, "a new start clears everything, even the story")


func _map() -> void:
	var m := MapScreen.new()
	check(m._polys.size() == 9, "nine Bundesländer")
	for land: String in Content.common.laender:
		check(m.land_at(m.pin(land)) == land, "capital of %s lies in %s" % [land, land])
	check(m.land_at(Vector2(10, 10)) == "", "outside Austria is empty")
	check(m._bubble != null, "map has Bella")
	Save.reset_progress()
	check(MapScreen.greeting() == "first_stamp", "starts with the first stamp")
	Save.data.stamps = ["wien"]
	check(MapScreen.greeting() == "next_steiermark", "then Steiermark")
	Save.data.stamps = ["wien", "steiermark"]
	check(MapScreen.greeting() == "next_kaernten", "then Kärnten")
	Save.data.stamps = ["wien", "steiermark", "kaernten"]
	check(MapScreen.greeting() == "next_salzburg", "then Salzburg")
	Save.data.stamps = ["salzburg"]
	check(MapScreen.greeting() == "next_wien", "or Wien")
	Save.data.stamps = ["salzburg", "wien", "steiermark"]
	check(MapScreen.greeting() == "next_kaernten", "only Kärnten is missing")
	Save.data.stamps = Content.common.playable.duplicate()
	check(MapScreen.greeting() == "welcome_back", "all stamps are there")
	Save.reset_progress()
	m._bubble.free()
	m._rails.free()
	m._train.free()
	m.free()


func _rails() -> void:
	var lands: Array = Content.common.laender.keys()
	var k := MapScreen.MAP_RECT.size.x / 1000.0
	var pin := func(land: String) -> Vector2:
		var c: Array = Content.map.laender[land].capital
		return MapScreen.MAP_RECT.position + Vector2(c[0], c[1]) * k
	for a: String in lands:
		for b: String in lands:
			if a == b:
				continue
			var way := MapScreen.route(a, b)
			check(way[0].distance_to(pin.call(a)) < 2 and way[-1].distance_to(pin.call(b)) < 2, "%s-%s joins both capitals" % [a, b])
			var direct := way[0].distance_to(way[-1])
			var length := MapScreen.length_of(way)
			check(length >= direct and length < direct * 3 + 120, "%s-%s is no strange detour" % [a, b])
			for i in way.size() - 1:
				check(way[i].distance_to(way[i + 1]) < 130, "%s-%s has no gap" % [a, b])
	var over_graz := MapScreen.route("wien", "kaernten")
	check(Array(over_graz).any(func(p): return p.distance_to(pin.call("steiermark")) < 12), "Wien-Klagenfurt runs over Graz")
	var line := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10)])
	check(MapScreen.point_at(line, 15) == Vector2(10, 5) and MapScreen.point_at(line, 99) == Vector2(10, 10), "points along a line")
	Save.reset_progress()
	check(MapScreen.start_for("salzburg") == "wien", "the first trip starts in Wien")
	check(MapScreen.start_for("wien") == "niederoesterreich", "in Wien itself the train comes from the neighbour")
	for trip in [["wien", "steiermark"], ["steiermark", "kaernten"], ["kaernten", "salzburg"], ["salzburg", "wien"]]:
		Save.data.at = trip[0]
		check(MapScreen.start_for(trip[1]) == trip[0], "the round trip goes on from " + trip[0])
	Save.reset_progress()


func _objects() -> void:
	for id: String in Content.common.playable:
		if Content.laender[id].has("places"):
			_objects_in(Content.laender[id])


func _objects_in(land: Dictionary) -> void:
	var largest: float = (land.small_objects + land.odd_objects).map(func(o): return o.get("size", FotoSafari.SMALL_SIZE)).max()
	var screen := Rect2(0, 0, 1920, 1200)
	# Bubble, Bella, home, sign, photos and arrows must not cover the middle of anything.
	var controls := [Rect2(300, 1000, 910, 180), Rect2(20, 860, 290, 330), Rect2(24, 24, 144, 144), Rect2(190, 46, 620, 100), Rect2(1000, 20, 896, 130), FotoSafari.LEFT_ARROW, FotoSafari.RIGHT_ARROW]
	var things: Array = land.objects.duplicate()
	for p: Dictionary in land.places:
		for i in p.spots.size():
			for side in [FotoSafari.SMALL_SIZE, largest]:
				things.append({"id": "%s spot %d" % [p.id, i], "rect": FotoSafari.spot_rect(p.spots[i], side)})
	for o: Dictionary in things:
		var r := FotoSafari.touch_rect(o)
		check(r.size.x >= UI.MIN_TOUCH and r.size.y >= UI.MIN_TOUCH, "%s is large enough to touch" % o.id)
		check(screen.encloses(FotoSafari.rect_of(o)), "%s is on screen" % o.id)
		for c: Rect2 in controls:
			check(not c.has_point(r.get_center()), "%s is not hidden behind a control" % o.id)
	var spots := {}
	var game := FotoSafari.new(land.id)
	for n in 200:
		game.place = n % land.places.size()
		var thing := game._hide(land.small_objects[0])
		check(not game.is_here(thing), "nothing pops up in front of the child")
		spots[[thing.place, thing.rect[0]]] = true
	check(spots.size() > 20, "hiding spots change")
	check(not land.small_objects[0].has("place"), "content itself is not changed")
	for c: Node in [game.bubble, game._sign, game._sign_text, game._flash, game]:
		c.free()


## Everything Bella says must fit into her bubble in large letters, every answer on its button.
func _texts() -> void:
	for id: String in Content.common.playable:
		_texts_in(Content.laender[id])


func _texts_in(land: Dictionary) -> void:
	var bubble := Bubble.new()
	add_child(bubble)
	var texts: Array = [land.get("odd_prompt", "")] + land.get("puzzles", {}).values() + land.get("places", []).map(func(p): return p.line) + land.lines.values() + land.get("tunes", []).map(func(t): return t.prompt) + land.get("melodies", []).map(func(m): return m.text)
	for x: Dictionary in land.get("objects", []) + land.get("small_objects", []) + land.questions:
		texts.append(x.prompt)
	if land.game == "clock":
		for thing: Dictionary in land.things:
			for kind in ["full", "half", "quarter", "riddle"]:
				texts.append(thing[kind].prompt)
		texts.append(Content.line("clock_shows") % ClockFace.words(12, 15))
	for x: Dictionary in land.facts + land.get("objects", []) + land.get("small_objects", []) + land.get("tunes", []):
		if x.has("text"):
			texts.append("%s %s" % [Content.line("found"), x.text])
	for text: String in texts:
		bubble._show_text(text)
		var font_size: int = bubble._text.get_theme_font_size("font_size")
		check(UI.text_height(bubble._text) <= bubble._text.size.y and font_size >= 30, "bubble fits at size %d: %s" % [font_size, text])
	for line: String in ["first_stamp", "next_wien", "next_salzburg", "next_steiermark", "next_kaernten", "hint_clock", "hint_pair", "welcome_back", "passport", "hint_bell"]:
		bubble._show_text(Content.line(line))
		check(UI.text_height(bubble._text) <= bubble._text.size.y, "bubble fits: " + line)
	bubble.free()
	for q: Dictionary in land.questions:
		for option: String in q.options:
			var card := AnswerCard.new(option, 0, Vector2(530, 340))
			add_child(card)
			check(card.fits() and card.text_size() >= 40, "answer fits its card at size %d: %s" % [card.text_size(), option])
			card.free()


func _voices() -> void:
	var online := {"language": "de_AT", "id": "de-at-x-abc-network"}
	var german := {"language": "de_DE", "id": "de-de-x-abc-local"}
	var austrian := {"language": "de_AT", "id": "de-at-x-abc-local"}
	var english := {"language": "en_US", "id": "en-us-x-abc-local"}
	check(Sound.pick_voice([english, online, german]) == german.id, "voices that need internet are skipped")
	check(Sound.pick_voice([german, austrian]) == austrian.id, "Austrian voice is preferred")
	check(Sound.pick_voice([english, online]) == "", "no offline German voice")
