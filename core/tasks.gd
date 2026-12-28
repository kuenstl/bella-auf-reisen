class_name Tasks
extends RefCounted
## Chooses the tasks of one round. New things come first, then the ones not asked for longest.
## At most one place or question missed earlier comes back per round, so no round is a repeat.

const FIND_COUNT := {1: 3, 2: 3, 3: 3}
const QUESTION_COUNT := {1: 0, 2: 1, 3: 2}
const PAIRS := {1: 3, 2: 4, 3: 6}
const OPTIONS := {1: 3, 2: 4, 3: 4}
const CLOCK_KINDS := {1: ["full", "full", "full"], 2: ["half", "half", "half"], 3: ["quarter", "riddle", "quarter", "riddle"]}
## Patterns for "What comes next?", and how many pictures are shown. More than one full pattern is always shown.
const ROWS := {1: ["AB"], 2: ["ABC", "AAB", "ABB"], 3: ["AABB", "ABAC", "ABCB"]}
const ROW_LENGTH := {1: [4, 5], 2: [5, 6], 3: [6, 7]}


## `seen` holds the ids of all tasks asked so far, the latest at the end.
static func build(land: Dictionary, level: int, missed: Array, seen: Array, rng: RandomNumberGenerator) -> Array[Dictionary]:
	if land.game == "concert":
		return _concert(land, level, missed, seen, rng)
	if land.game == "gates":
		return _gates(land, level, missed, seen, rng)
	if land.game == "clock":
		return _clock(land, level, missed, seen, rng)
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


## One of each puzzle about three different things, with the questions in between.
static func _gates(land: Dictionary, level: int, missed: Array, seen: Array, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var facts := {}
	var things := _choose(land.things, level, [], seen, 3, facts, rng)
	var questions := _choose(land.questions, level, missed, seen, QUESTION_COUNT[level], facts, rng)
	var kinds := _shuffled(["pairs", "shadow", "row"], rng)
	var tasks: Array[Dictionary] = []
	for i in 3:
		tasks.append(_puzzle(land, kinds[i], things[i], level, rng))
		if i < questions.size():
			var q: Dictionary = questions[i]
			tasks.append({"type": "choice", "id": q.id, "question": q, "prompt": q.prompt})
	return tasks


## Times to set on the clock: full hours, then half hours, then quarters and small sums. Questions in between.
static func _clock(land: Dictionary, level: int, missed: Array, seen: Array, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var facts := {}
	var kinds: Array = CLOCK_KINDS[level]
	var things := _choose(land.things, level, [], seen, kinds.size(), facts, rng)
	var questions := _choose(land.questions, level, missed, seen, QUESTION_COUNT[level], facts, rng)
	var tasks: Array[Dictionary] = []
	for i in kinds.size():
		var time: Dictionary = things[i][kinds[i]]
		var words := ClockFace.words(int(time.time[0]), int(time.time[1]))
		tasks.append({"type": "clock", "id": "%s_%s" % [things[i].id, kinds[i]], "thing": things[i], "time": time.time, "board": time.get("board", words), "prompt": time.prompt})
		if i > 0 and i <= questions.size():
			var q: Dictionary = questions[i - 1]
			tasks.append({"type": "choice", "id": q.id, "question": q, "prompt": q.prompt})
	return tasks


static func _puzzle(land: Dictionary, kind: String, thing: Dictionary, level: int, rng: RandomNumberGenerator) -> Dictionary:
	var task := {"type": "puzzle", "id": kind, "thing": thing, "prompt": land.puzzles[kind]}
	var others := _shuffled(land.things.filter(func(t): return t.id != thing.id), rng)
	if kind == "pairs":
		task.things = [thing] + others.slice(0, PAIRS[level] - 1)
		return task
	if kind == "shadow":
		if level == 3:  # Similar things first.
			others = others.filter(func(t): return t.kind == thing.kind) + others.filter(func(t): return t.kind != thing.kind)
		task.options = _shuffled([thing] + others.slice(0, OPTIONS[level] - 1), rng)
		return task
	var pattern: String = ROWS[level][rng.randi_range(0, ROWS[level].size() - 1)]
	var length := rng.randi_range(ROW_LENGTH[level][0], ROW_LENGTH[level][1])
	var letters := {pattern[length % pattern.length()]: thing}
	for letter in pattern:
		if letter not in letters:
			letters[letter] = others.pop_front()
	task.pattern = pattern
	task.row = range(length).map(func(i): return letters[pattern[i % pattern.length()]])
	var options: Array = letters.values()
	task.options = _shuffled(options + others.slice(0, OPTIONS[level] - options.size()), rng)
	return task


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
