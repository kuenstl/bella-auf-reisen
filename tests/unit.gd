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
	_save()
	_map()
	_objects()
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
		check(Tasks.build(land, 1, [], rng).size() == 4, "level 1 has 4 tasks")
		check(Tasks.build(land, 2, [], rng).size() == 5, "level 2 has 5 tasks")
		check(Tasks.build(land, 3, [], rng).size() == 7, "level 3 has 7 tasks")
		for t in Tasks.build(land, 1, [], rng):
			check(t.type == "find" and t.object.level_min == 1, "level 1 only uses easy objects")
		var ids := Tasks.build(land, 3, ["fiaker", "q_people"], rng).map(func(t): return t.id)
		check("fiaker" in ids and "q_people" in ids, "missed tasks come back")
		var unique := {}
		for id in ids:
			unique[id] = true
		check(unique.size() == ids.size(), "no task appears twice")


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
	Save.reset_progress()
	Save.reset_progress()
	check(Save.data.stamps.is_empty() and Save.DEFAULTS.stamps.is_empty(), "reset clears progress")


func _map() -> void:
	var m := MapScreen.new()
	check(m._polys.size() == 9, "nine Bundesländer")
	for land: String in Content.common.laender:
		check(m.land_at(m.pin(land)) == land, "capital of %s lies in %s" % [land, land])
	check(m.land_at(Vector2(10, 10)) == "", "outside Austria is empty")
	check(m._bubble != null, "map has Bella")
	m._bubble.free()
	m.free()


func _objects() -> void:
	var land: Dictionary = Content.laender.wien
	var screen := Rect2(0, 0, 1920, 1200)
	# Bubble, Bella, home, sign, photos and arrows must not cover the middle of anything.
	var controls := [Rect2(300, 1000, 910, 180), Rect2(20, 860, 290, 330), Rect2(24, 24, 144, 144), Rect2(190, 46, 620, 100), Rect2(1000, 20, 896, 130), FotoSafari.LEFT_ARROW, FotoSafari.RIGHT_ARROW]
	var things: Array = land.objects.duplicate()
	for p: Dictionary in land.places:
		for i in p.spots.size():
			for side in [FotoSafari.SMALL_SIZE, FotoSafari.ODD_SIZE]:
				things.append({"id": "%s spot %d" % [p.id, i], "rect": FotoSafari.spot_rect(p.spots[i], side)})
	for o: Dictionary in things:
		var r := FotoSafari.touch_rect(o)
		check(r.size.x >= UI.MIN_TOUCH and r.size.y >= UI.MIN_TOUCH, "%s is large enough to touch" % o.id)
		check(screen.encloses(FotoSafari.rect_of(o)), "%s is on screen" % o.id)
		for c: Rect2 in controls:
			check(not c.has_point(r.get_center()), "%s is not hidden behind a control" % o.id)
	var seen := {}
	for n in 30:
		var game := FotoSafari.new("wien")
		game.tasks = Tasks.build(land, 3, [], game.rng)
		game._hide_things()
		check(game._hidden.size() == 2, "one small and one odd thing are hidden")
		check(game._hidden[0].rect != game._hidden[1].rect or game._hidden[0].place != game._hidden[1].place, "no two things share a spot")
		for h in game._hidden:
			seen[[h.place, h.rect[0]]] = true
		check(not land.small_objects[0].has("place"), "content itself is not changed")
		for c: Node in [game.bubble, game._sign, game._sign_text, game._flash]:
			c.free()
		game.free()
	check(seen.size() > 8, "hiding spots change between rounds")


func _voices() -> void:
	var online := {"language": "de_AT", "id": "de-at-x-abc-network"}
	var german := {"language": "de_DE", "id": "de-de-x-abc-local"}
	var austrian := {"language": "de_AT", "id": "de-at-x-abc-local"}
	var english := {"language": "en_US", "id": "en-us-x-abc-local"}
	check(Sound.pick_voice([english, online, german]) == german.id, "voices that need internet are skipped")
	check(Sound.pick_voice([german, austrian]) == austrian.id, "Austrian voice is preferred")
	check(Sound.pick_voice([english, online]) == "", "no offline German voice")
