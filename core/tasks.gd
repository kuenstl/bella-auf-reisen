class_name Tasks
extends RefCounted
## Chooses the tasks of one round. New things come first, then the ones not asked for longest.
## At most one place or question missed earlier comes back per round, so no round is a repeat.

const FIND_COUNT := {1: 3, 2: 3, 3: 3}
const QUESTION_COUNT := {1: 0, 2: 1, 3: 2}


## `seen` holds the ids of all tasks asked so far, the latest at the end.
static func build(land: Dictionary, level: int, missed: Array, seen: Array, rng: RandomNumberGenerator) -> Array[Dictionary]:
	if land.game == "concert":
		return _concert(land, level, missed, seen, rng)
	var tasks: Array[Dictionary] = []
	var facts := {}  # No fact is told twice in one round.
	for o in _choose(land.objects, level, missed, seen, FIND_COUNT[level], facts, rng):
		tasks.append({"type": "find", "id": o.id, "object": o, "prompt": o.prompt})
	for o in _choose(land.small_objects, level, [], seen, 1, facts, rng):
		tasks.append({"type": "find", "id": o.id, "object": o, "prompt": o.prompt})
	if level == 3:
		for o in _choose(land.odd_objects, level, [], seen, 1, facts, rng):
			tasks.append({"type": "odd", "id": o.id, "object": o, "prompt": land.odd_prompt})
	for q in _choose(land.questions, level, missed, seen, QUESTION_COUNT[level], facts, rng):
		tasks.append({"type": "choice", "id": q.id, "question": q, "prompt": q.prompt})
	return tasks


## Three searches, each followed by a piece of one melody. The questions come before the last search.
static func _concert(land: Dictionary, level: int, missed: Array, seen: Array, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var facts := {}
	var finds := _choose(land.objects, level, missed, seen, 2, facts, rng) + _choose(land.small_objects, level, [], seen, 1, facts, rng)
	finds = _shuffled(finds, rng)
	var melody: Dictionary = _choose(land.melodies, level, [], seen, 1, facts, rng)[0]
	var tasks: Array[Dictionary] = []
	for i in finds.size():
		if i == finds.size() - 1:
			for q in _choose(land.questions, level, missed, seen, QUESTION_COUNT[level], facts, rng):
				tasks.append({"type": "choice", "id": q.id, "question": q, "prompt": q.prompt})
		tasks.append({"type": "find", "id": finds[i].id, "object": finds[i], "prompt": finds[i].prompt})
		var tune: Dictionary = land.tunes[i]
		var notes: Array = melody.parts[i].slice(0, ConcertGame.NOTES[level][i])
		tasks.append({"type": "tune", "id": "tune_%d" % (i + 1), "melody": melody, "notes": notes, "prompt": tune.prompt, "text": tune.text})
	return tasks


static func _choose(items: Array, level: int, missed: Array, seen: Array, count: int, facts: Dictionary, rng: RandomNumberGenerator) -> Array:
	var allowed := _shuffled(items.filter(func(i): return i.get("level_min", 1) <= level), rng)
	var order := allowed.filter(func(i): return i.id not in seen)
	for id in seen:
		order += allowed.filter(func(i): return i.id == id)
	var again := order.filter(func(i): return i.id in missed).slice(0, 1)
	var out := []
	for item in again + order:
		if out.size() == count:
			break
		if item in out or facts.has(item.get("fact", "")):
			continue
		out.append(item)
		if item.has("fact"):
			facts[item.fact] = true
	return out


static func _shuffled(items: Array, rng: RandomNumberGenerator) -> Array:
	var out := items.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = out[i]
		out[i] = out[j]
		out[j] = t
	return out
