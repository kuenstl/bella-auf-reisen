class_name Bubble
extends Control
## Bella with a speech bubble and a repeat button. Follows whatever is being spoken.

var bella := ArtView.new("bella_idle")
var _panel := UI.panel()
var _text := UI.label("", 44)


func _init(width := 1190.0) -> void:
	size = Vector2(width, 330)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, bella, Rect2(0, 0, 290, 330))
	UI.place(self, _panel, Rect2(280, 140, width - 280, 180))
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(_panel, _text, Rect2(36, 10, width - 280 - 220, 160))
	UI.place(_panel, IconButton.new("ear", func(): Sound.repeat_last(), UI.GREEN), Rect2(width - 280 - 164, 18, 144, 144))


func _ready() -> void:
	Sound.spoken.connect(_show_text)


func _show_text(text: String) -> void:
	_text.text = text if Save.data.subtitles else ""
	UI.fit_text(_text, 44)


func pose(id: String) -> void:
	bella.set_art("bella_" + id)
	UI.pop_in(bella)
