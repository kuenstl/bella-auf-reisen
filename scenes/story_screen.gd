class_name StoryScreen
extends Control
## The picture-book opening: who Bella is, Oma's Reisepass, and how to get the stamps.
## The child turns the pages. Shown once, and again with the book button on the map.

const PICTURE := Rect2(850, 60, 960, 760)

var main: Node
var page := -1
var _stage: Control
var _bubble := Bubble.new(1690)
var _back: IconButton
var _next: IconButton


func _ready() -> void:
	Save.data.story = true
	Save.save_game()
	UI.place(self, ArtView.new("map_background"), Rect2(0, 0, 1920, 1200))
	# Bella is large on the page, so the small one beside the bubble stays outside.
	_bubble.bella.hide()
	UI.place(self, _bubble, Rect2(-240, 850, 1690, 330))
	UI.place(self, IconButton.new("home", main.show_map), Rect2(24, 24, 144, 144))
	_back = UI.place(self, IconButton.new("left", turn.bind(-1), Color("2f6f9f")), Rect2(1480, 1000, 160, 160)) as IconButton
	_next = UI.place(self, IconButton.new("right", turn.bind(1), UI.GREEN), Rect2(1690, 980, 200, 200)) as IconButton
	# The system voice needs a moment after the app starts.
	await get_tree().create_timer(0.8).timeout
	if page < 0:
		turn(1)


func turn(step: int) -> void:
	if page + step >= Content.common.story.size():
		main.show_map()
		return
	page = maxi(page + step, 0)
	var info: Dictionary = Content.common.story[page]
	if _stage:
		_stage.queue_free()
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, _stage, Rect2(0, 0, 1920, 850))
	var picture := _picture(info.id)
	var bella := ArtView.new("bella_" + info.bella)
	UI.place(_stage, bella, Rect2(180, 170, 600, 650) if picture else Rect2(620, 170, 680, 650))
	if picture:
		UI.place(_stage, picture, PICTURE)
		UI.pop_in(picture)
	else:
		UI.place(_stage, UI.label("Bellas Österreich-Reise", 72, UI.RED), Rect2(360, 20, 1200, 120))
	_back.visible = page > 0
	_next.icon_name = "play" if page == Content.common.story.size() - 1 else "right"
	_next.glow = false
	Sound.say("story_" + info.id, info.text)
	var spoken := page
	await get_tree().create_timer(Sound.duration(info.text)).timeout
	if page == spoken:
		_next.glow = true


## What Bella talks about on this page. Null on the first page, where she shows only herself.
func _picture(id: String) -> Control:
	var out := Control.new()
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match id:
		"oma":
			var cover := UI.place(out, UI.panel(Color("7c2d2a"), 40), Rect2(220, 40, 500, 680))
			cover.rotation = 0.06
			UI.place(cover, UI.label("Omas\nReisepass", 68, UI.GOLD), Rect2(20, 40, 460, 230))
			var paw := StampView.new("", true, UI.GOLD)
			paw.scale = Vector2(2, 2)
			UI.place(cover, paw, Rect2(35, 270, 215, 200))
		"felder":
			UI.place(out, UI.panel(Color("7c2d2a"), 40), Rect2(80, 0, 800, 760))
			UI.place(out, UI.panel(UI.CARD, 24), Rect2(110, 25, 740, 710))
			PassportScreen.add_stamps(out, Vector2(142, 60), [])
		"fotos":
			var photo := UI.place(out, UI.panel(Color.WHITE, 14), Rect2(40, 90, 860, 590))
			photo.rotation = -0.04
			UI.place(photo, ArtView.new("scene_prater"), Rect2(30, 30, 800, 500))
			var stamp := StampView.new("", true)
			stamp.scale = Vector2(1.5, 1.5)
			UI.place(out, stamp, Rect2(590, 440, 215, 200))
		"los":
			UI.place(out, ArtView.new("riesenrad"), Rect2(420, 0, 520, 560))
			UI.place(out, ArtView.new("zug"), Rect2(0, 400, 900, 360))
		_:
			out.free()
			return null
	return out
