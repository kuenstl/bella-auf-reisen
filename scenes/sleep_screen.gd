class_name SleepScreen
extends Control
## A natural stopping point after about twelve minutes. Never forced.

var main: Node


func _ready() -> void:
	var night := ColorRect.new()
	night.color = Color("27385c")
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, night, Rect2(0, 0, 1920, 1200))
	for i in 40:
		var star := ColorRect.new()
		star.color = Color(1, 1, 0.85, 0.7)
		UI.place(self, star, Rect2((i * 487) % 1900, (i * 263) % 560, 6, 6))
	UI.place(self, ArtView.new("bella_sleep"), Rect2(610, 230, 700, 560))
	UI.place(self, UI.label(Content.line("sleep"), 56, Color.WHITE), Rect2(260, 810, 1400, 120))
	if OS.has_feature("web"):  # A web page cannot close itself.
		UI.place(self, UI.button("Weiterspielen", main.show_map, Color("5d6f9c")), Rect2(710, 970, 500, 150))
	else:
		UI.place(self, UI.button("Pause machen", func(): get_tree().quit(), UI.GREEN), Rect2(420, 970, 500, 150))
		UI.place(self, UI.button("Weiterspielen", main.show_map, Color("5d6f9c")), Rect2(1000, 970, 500, 150))
	Sound.say("sleep", Content.line("sleep"))
