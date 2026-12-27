class_name Tasks
extends RefCounted
## Chooses the tasks of one round. Things missed earlier come first.

const FIND_COUNT := {1: 3, 2: 3, 3: 3}
const QUESTION_COUNT := {1: 0, 2: 1, 3: 2}


static func build(land: Dictionary, level: int, missed: Array, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var tasks: Array[Dictionary] = []
	for o in _choose(land.objects, level, missed, FIND_COUNT[level], rng):
		tasks.append({"type": "find", "id": o.id, "object": o, "prompt": o.prompt})
	for o in _choose(land.small_objects, level, missed, 1, rng):
		tasks.append({"type": "find", "id": o.id, "object": o, "prompt": o.prompt})
	if level == 3:
		var odd: Array = _shuffled(land.odd_objects, rng)
		tasks.append({"type": "odd", "id": odd[0].id, "object": odd[0], "prompt": land.odd_prompt})
	for q in _choose(land.questions, level, missed, QUESTION_COUNT[level], rng):
		tasks.append({"type": "choice", "id": q.id, "question": q, "prompt": q.prompt})
	return tasks


static func _choose(items: Array, level: int, missed: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var allowed := _shuffled(items.filter(func(i): return i.level_min <= level), rng)
	var first := allowed.filter(func(i): return i.id in missed)
	var rest := allowed.filter(func(i): return i.id not in missed)
	return (first + rest).slice(0, count)


static func _shuffled(items: Array, rng: RandomNumberGenerator) -> Array:
	var out := items.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = out[i]
		out[i] = out[j]
		out[j] = t
	return out
