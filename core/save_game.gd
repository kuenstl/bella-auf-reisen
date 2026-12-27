extends Node
## Progress and settings, stored only on this device.

const DEFAULTS := {
	"level": 1, "auto_level": true, "home_land": "wien", "story": false, "at": "",
	"stamps": [], "stickers": [], "missed": [], "seen": [], "gates": 0,
	"voice_volume": 1.0, "sound_volume": 0.7, "subtitles": true,
}

var path := "user://save.json"
var data: Dictionary = DEFAULTS.duplicate(true)


func _ready() -> void:
	load_game()


func load_game() -> void:
	data = DEFAULTS.duplicate(true)
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_warning("Save file unreadable, starting fresh")
		return
	for key: String in DEFAULTS:
		if json.data.has(key):
			data[key] = type_convert(json.data[key], typeof(DEFAULTS[key]))
	data.level = clampi(data.level, 1, 3)


func save_game() -> void:
	# Write to a second file first, so a crash cannot destroy the old progress.
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write save file")
		return
	file.store_string(JSON.stringify(data))
	file.close()
	DirAccess.rename_absolute(tmp, path)


func reset_progress() -> void:
	for key: String in ["level", "story", "at", "stamps", "stickers", "missed", "seen", "gates"]:
		data[key] = DEFAULTS[key].duplicate() if DEFAULTS[key] is Array else DEFAULTS[key]
	save_game()


## Remember that a task was asked. The latest is always at the end.
func mark_seen(id: String) -> void:
	data.seen.erase(id)
	data.seen.append(id)


func add_unique(key: String, value: String) -> bool:
	if value in data[key]:
		return false
	data[key].append(value)
	return true
