class_name MapScreen
extends Control
## The map of Austria. Real borders, drawn in code.

const MAP_RECT := Rect2(150, 135, 1640, 845)
const WIEN_TOUCH := 80.0  ## Wien is tiny on the map, so it gets a larger touch circle.
const COLORS := {
	"burgenland": "e8a33d", "kaernten": "6fa8c9", "niederoesterreich": "e6c84f",
	"oberoesterreich": "b98bb8", "salzburg": "e08a7a", "steiermark": "7fb069",
	"tirol": "8fb8a8", "vorarlberg": "c9a27a", "wien": "c8392f",
}

var main: Node
var _bubble := Bubble.new(1240)
var _polys := {}  ## land -> Array[PackedVector2Array] in screen coordinates
var _pins := {}
var _pulse := 0.0
var _travelling := false
var _wheel: Texture2D = load(ArtView.path_for("riesenrad"))


func _init() -> void:
	var k := MAP_RECT.size.x / 1000.0
	for land: String in Content.map.laender:
		var info: Dictionary = Content.map.laender[land]
		_polys[land] = []
		for ring: Array in info.rings:
			var pts := PackedVector2Array()
			for p: Array in ring:
				pts.append(MAP_RECT.position + Vector2(p[0], p[1]) * k)
			_polys[land].append(pts)
		_pins[land] = MAP_RECT.position + Vector2(info.capital[0], info.capital[1]) * k


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(ArtView.path_for("map_background")):
		var bg := UI.place(self, ArtView.new("map_background"), Rect2(0, 0, 1920, 1200)) as ArtView
		bg.show_behind_parent = true
	UI.place(self, UI.label("Bellas Österreich-Reise", 72, UI.RED), Rect2(360, 20, 1200, 120))
	UI.place(self, _bubble, Rect2(30, 850, 1240, 330))
	UI.place(self, IconButton.new("book", main.show_story, UI.GREEN), Rect2(30, 24, 144, 144))
	UI.place(self, IconButton.new("gear", main.show_settings, Color("8a7a6a")), Rect2(1746, 24, 144, 144))
	UI.place(self, IconButton.new("passport", main.show_passport, Color("2f6f9f")), Rect2(1690, 990, 180, 180))
	_bubble.pose("wave")
	# The system voice needs a moment after the app starts.
	await get_tree().create_timer(0.8).timeout
	var line := "first_stamp" if Save.data.stamps.is_empty() else "welcome_back"
	Sound.say(line, Content.line(line))


func _process(delta: float) -> void:
	_pulse += delta
	queue_redraw()


func land_at(pos: Vector2) -> String:
	if pos.distance_to(_pins.wien) <= WIEN_TOUCH:
		return "wien"
	for land: String in _polys:
		for ring: PackedVector2Array in _polys[land]:
			if Geometry2D.is_point_in_polygon(pos, ring):
				return land
	return ""


func pin(land: String) -> Vector2:
	return _pins[land]


func _gui_input(event: InputEvent) -> void:
	if _travelling:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var land := land_at(event.position)
		if land == "":
			return
		Sound.play("tap")
		if land in Content.common.playable:
			_travel_to(land)
		else:
			_bubble.pose("think")
			var land_name: String = Content.common.laender[land]
			Sound.say("soon_" + land, "%s! %s" % [land_name, Content.line("coming_soon")])


## Bella's train drives across the map, then the minigame starts.
func _travel_to(land: String) -> void:
	_travelling = true
	_bubble.pose("cheer")
	Sound.say("travel_" + land, Content.line("travel") % Content.common.laender[land])
	var train := ArtView.new("zug")
	UI.place(self, train, Rect2(-420, _pins[land].y - 20, 400, 160))
	var t := create_tween()
	t.tween_property(train, "position", _pins[land] - Vector2(400, 110), 3.6).set_trans(Tween.TRANS_SINE)
	t.tween_callback(main.play.bind(land))


func _draw() -> void:
	for land: String in _polys:
		var done: bool = land in Save.data.stamps
		var playable: bool = land in Content.common.playable
		var color := Color(COLORS[land])
		if not done:
			color = color.lerp(UI.PAPER, 0.25 if playable else 0.55)
		for ring: PackedVector2Array in _polys[land]:
			draw_colored_polygon(ring, color)
			var closed := ring.duplicate()
			closed.append(ring[0])
			draw_polyline(closed, Color.WHITE, 5, true)
	var font := get_theme_default_font()
	for land: String in _pins:
		var p: Vector2 = _pins[land]
		if land == "wien":
			var r := 62 + sin(_pulse * 3) * 7
			draw_circle(p, r, UI.CARD, true, -1, true)
			draw_circle(p, r, UI.RED, false, 8, true)
		else:
			draw_circle(p, 9, UI.INK, true, -1, true)
			draw_circle(p, 5, Color.WHITE, true, -1, true)
			if land == Save.data.home_land:
				_draw_house(p + Vector2(0, -34))
		if land != "wien" and Save.data.level >= 2:
			var text: String = Content.common.laender[land]
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			var center := p.x - 50 if land == "niederoesterreich" else p.x  # Leave room for Wien.
			var x := clampf(center - w / 2, 20, 1900 - w)
			draw_string_outline(font, Vector2(x, p.y + 42), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 10, Color(1, 1, 1, 0.85))
			draw_string(font, Vector2(x, p.y + 42), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UI.INK)
	var w: Vector2 = _pins.wien
	draw_texture_rect(_wheel, Rect2(w - Vector2(43, 45), Vector2(86, 90)), false)
	if "wien" in Save.data.stamps:
		draw_circle(w + Vector2(48, -48), 24, UI.GREEN, true, -1, true)
		draw_polyline(PackedVector2Array([w + Vector2(37, -48), w + Vector2(46, -39), w + Vector2(60, -58)]), Color.WHITE, 6, true)


func _draw_house(c: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(-22, 0), c + Vector2(0, -20), c + Vector2(22, 0)]), UI.RED)
	draw_rect(Rect2(c + Vector2(-15, 0), Vector2(30, 20)), UI.CARD)
	draw_rect(Rect2(c + Vector2(-15, 0), Vector2(30, 20)), UI.INK, false, 2)
