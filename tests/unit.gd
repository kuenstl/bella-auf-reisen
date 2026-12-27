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
		check(Tasks.build(land, 1, [], rng).size() == 3, "level 1 has 3 tasks")
		check(Tasks.build(land, 2, [], rng).size() == 5, "level 2 has 5 tasks")
		check(Tasks.build(land, 3, [], rng).size() == 6, "level 3 has 6 tasks")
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
	for o: Dictionary in land.objects + land.odd_objects:
		var r := FotoSafari.touch_rect(o)
		check(r.size.x >= UI.MIN_TOUCH and r.size.y >= UI.MIN_TOUCH, "%s is large enough to touch" % o.id)
		check(Rect2(0, 0, 1920, 1200).encloses(FotoSafari.rect_of(o)), "%s is on screen" % o.id)
		for covered in [Rect2(300, 1000, 910, 180), Rect2(24, 24, 144, 144)]:
			check(not covered.has_point(r.get_center()), "%s is not hidden behind a control" % o.id)


func _voices() -> void:
	var online := {"language": "de_AT", "id": "de-at-x-abc-network"}
	var german := {"language": "de_DE", "id": "de-de-x-abc-local"}
	var austrian := {"language": "de_AT", "id": "de-at-x-abc-local"}
	var english := {"language": "en_US", "id": "en-us-x-abc-local"}
	check(Sound.pick_voice([english, online, german]) == german.id, "voices that need internet are skipped")
	check(Sound.pick_voice([german, austrian]) == austrian.id, "Austrian voice is preferred")
	check(Sound.pick_voice([english, online]) == "", "no offline German voice")
