class_name Adaptivity
extends RefCounted
## Transparent difficulty rules, no AI:
## - two errors in a row on a task: show a hint
## - three tasks in a row solved at the first try: one level up for the next round
## - two hints needed in one round: one level down for the next round

const ERRORS_FOR_HINT := 2
const SUCCESSES_FOR_LEVEL_UP := 3
const HINTS_FOR_LEVEL_DOWN := 2

var level: int
var errors := 0
var streak := 0
var best_streak := 0
var hints := 0


func _init(start_level: int) -> void:
	level = start_level


## Returns true exactly when the hint should appear.
func error() -> bool:
	errors += 1
	streak = 0
	if errors == ERRORS_FOR_HINT:
		hints += 1
		return true
	return false


## Returns true if the task was solved without any error.
func success() -> bool:
	var first_try := errors == 0
	errors = 0
	if first_try:
		streak += 1
		best_streak = maxi(best_streak, streak)
	return first_try


func next_level() -> int:
	if hints >= HINTS_FOR_LEVEL_DOWN:
		return maxi(level - 1, 1)
	if best_streak >= SUCCESSES_FOR_LEVEL_UP:
		return mini(level + 1, 3)
	return level
