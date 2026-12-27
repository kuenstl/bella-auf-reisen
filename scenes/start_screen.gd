class_name StartScreen
extends Control
## Only in the browser: the first tap allows the page to speak and play sounds.

var main: Node


func _ready() -> void:
	UI.place(self, ArtView.new("map_background"), Rect2(0, 0, 1920, 1200))
	UI.place(self, UI.label("Bellas Österreich-Reise", 90, UI.RED), Rect2(260, 60, 1400, 160))
	UI.place(self, ArtView.new("bella_wave"), Rect2(420, 300, 560, 700))
	UI.place(self, IconButton.new("play", main.show_map, UI.GREEN), Rect2(1080, 480, 340, 340))
