class_name PassportScreen
extends Control
## Oma's Reisepass: nine stamp fields on the left, on the right one sticker page per Bundesland.

var main: Node
var _land: String  ## Where the round was played. Empty if opened from the map.
var _is_new: bool
var _new_sticker: String
var _bubble := Bubble.new(1240)
var _card: Panel
var _page: Panel  ## The sticker page.
var _page_land: String


func _init(land := "", is_new := false, new_sticker := "") -> void:
	_land = land
	_is_new = is_new
	_new_sticker = new_sticker


func _ready() -> void:
	UI.place(self, UI.panel(Color("7c2d2a"), 40), Rect2(210, 30, 1500, 800))
	UI.place(self, UI.panel(UI.CARD, 24), Rect2(240, 55, 725, 750))
	UI.place(self, UI.label("Omas Reisepass", 52, UI.RED), Rect2(240, 60, 725, 96))
	var fields := add_stamps(self, Vector2(265, 155), Save.data.stamps)
	if _is_new:
		_animate_stamp(fields[_land])
	var last: String = Save.data.stamps.back() if Save.data.stamps else Content.common.playable[0]
	_show_stickers(_land if _land else last)
	UI.place(self, IconButton.new("left", _turn.bind(-1), Color("2f6f9f")), Rect2(30, 350, 160, 160))
	UI.place(self, IconButton.new("right", _turn.bind(1), Color("2f6f9f")), Rect2(1730, 350, 160, 160))
	UI.place(self, _bubble, Rect2(30, 850, 1240, 330))
	UI.place(self, ArtView.new("oma"), Rect2(1310, 850, 330, 330))
	UI.place(self, IconButton.new("home", main.show_map), Rect2(1690, 990, 180, 180))
	if _land == "":
		_bubble.pose("idle")
		Sound.say("passport", Content.line("passport"))
		return
	_bubble.pose("cheer")
	var line := "stamp" if _is_new else "stamp_again"
	var text: String = Content.laender[_land].lines[line]
	Sound.say("%s_%s" % [line, _land], text)
	if _new_sticker != "":
		await get_tree().create_timer(Sound.duration(text)).timeout
		for sticker: Dictionary in Content.laender[_land].stickers:
			if sticker.id == _new_sticker:
				_show_card(sticker, true)


func _turn(step: int) -> void:
	var lands: Array = Content.common.playable
	_show_stickers(lands[posmod(lands.find(_page_land) + step, lands.size())])


func _show_stickers(land: String) -> void:
	_page_land = land
	if _page:
		_page.queue_free()
	_page = UI.panel(UI.CARD, 24)
	UI.place(self, _page, Rect2(955, 55, 725, 750))
	UI.place(_page, UI.label("Sticker aus " + Content.laender[land].get("from", Content.laender[land].name), 52, UI.RED), Rect2(0, 5, 725, 96))
	var i := 0
	for sticker: Dictionary in Content.laender[land].stickers:
		var field := UI.panel(Color("f3e8cc"), 30)
		UI.place(_page, field, Rect2(30 + (i % 2) * 340, 110 + (i / 2) * 310, 325, 290))
		if sticker.id in Save.data.stickers:
			UI.place(field, ArtView.new(sticker.get("art", sticker.id)), Rect2(40, 20, 245, 200))
			UI.place(field, UI.label(sticker.name, 30), Rect2(5, 225, 315, 60))
			var b := Button.new()
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(_show_card.bind(sticker))
			UI.place(field, b, Rect2(0, 0, 325, 290))
		else:
			UI.place(field, UI.label("?", 110, Color("cbb88f")), Rect2(0, 0, 325, 290))
		i += 1


## The nine stamp fields. Returns land -> StampView.
static func add_stamps(parent: Node, at: Vector2, stamps: Array) -> Dictionary:
	var out := {}
	for land: String in Content.common.laender:
		var i := out.size()
		out[land] = StampView.new(Content.common.laender[land], land in stamps)
		UI.place(parent, out[land], Rect2(at + Vector2((i % 3) * 228, (i / 3) * 212), Vector2(215, 200)))
	return out


func _animate_stamp(stamp: Control) -> void:
	stamp.pivot_offset = stamp.size / 2
	stamp.scale = Vector2(2.6, 2.6)
	stamp.modulate.a = 0
	stamp.z_index = 5
	var t := create_tween()
	t.tween_interval(0.5)
	t.tween_property(stamp, "modulate:a", 1.0, 0.1)
	t.parallel().tween_property(stamp, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func(): Sound.play("stamp"))


func _show_card(sticker: Dictionary, is_new := false) -> void:
	if _card:
		_card.queue_free()
	var fact := Content.fact(_page_land, sticker.fact)
	_card = UI.panel(UI.CARD, 60)
	_card.z_index = 10
	UI.place(self, _card, Rect2(560, 60, 800, 760))
	UI.place(_card, UI.label(sticker.name, 56, UI.RED), Rect2(40, 14, 720, 104))
	UI.place(_card, ArtView.new(sticker.get("art", sticker.id)), Rect2(200, 120, 400, 330))
	var text_label := UI.place(_card, UI.label(fact.text), Rect2(50, 455, 700, 140)) as Label
	UI.fit_text(text_label, 38)
	UI.place(_card, UI.button("Schön!", _close_card, UI.GREEN), Rect2(265, 600, 270, 144))
	UI.pop_in(_card)
	var text: String = fact.text
	if is_new:
		Sound.play("fanfare")
		text = "%s %s" % [Content.line("sticker"), text]
	Sound.say(("new_" if is_new else "card_") + sticker.fact, text)


func _close_card() -> void:
	_card.queue_free()
	_card = null
	Sound.stop()
