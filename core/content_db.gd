extends Node
## Loads all facts, questions and spoken lines. Nothing here is hard-coded in scenes.

var common: Dictionary
var map: Dictionary
var rails: Dictionary  ## Real railway lines and the routes between the capitals, in map coordinates.
var laender: Dictionary = {}  ## id -> content of the playable Bundesländer


func _init() -> void:
	common = _read("res://content/common.json")
	map = _read("res://content/map.json")
	rails = _read("res://content/rails.json")
	for id: String in common.playable:
		laender[id] = _read("res://content/%s.json" % id)


func fact(land: String, id: String) -> Dictionary:
	for f: Dictionary in laender[land].facts:
		if f.id == id:
			return f
	push_error("Unknown fact %s/%s" % [land, id])
	return {}


## "nach Wien", "in die Steiermark".
func travel_line(land: String) -> String:
	return line("travel") % laender[land].get("travel", "nach " + laender[land].name)


func line(id: String) -> String:
	return common.lines[id]


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
