class_name MapScreen
extends Control
## The map of Austria. Real borders and real railway lines, drawn in code.

const MAP_RECT := Rect2(150, 135, 1640, 845)
const PLACE_TOUCH := 80.0  ## Touch circle of a playable Bundesland. Wien itself is tiny on the map.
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
var _rails := Rails.new()
var _train := ArtView.new("zug")  ## Waits beside the place where Bella is now.
var _icons := {}  ## playable land -> Texture2D


## The coloured Bundesländer. Drawn once, unlike the pulsing pins above them.
class Borders extends Control:
	var polys: Dictionary

	func _draw() -> void:
		for land: String in polys:
			var done: bool = land in Save.data.stamps
			var playable: bool = land in Content.common.playable
			var color := Color(COLORS[land])
			if not done:
				color = color.lerp(UI.PAPER, 0.25 if playable else 0.55)
			for ring: PackedVector2Array in polys[land]:
				draw_colored_polygon(ring, color)
				var closed := ring.duplicate()
				closed.append(ring[0])
				draw_polyline(closed, Color.WHITE, 5, true)


## Only the line Bella is travelling on, and only while she travels: a dark track with light sleepers.
## The way behind her turns golden.
class Rails extends Control:
	var way := PackedVector2Array():
		set(value):
			way = value
			_sleepers.clear()
			var at := 6.0
			while at < MapScreen.length_of(way) - 6:
				_sleepers.append_array([MapScreen.point_at(way, at), MapScreen.point_at(way, at + 7)])
				at += 16
	var travelled := PackedVector2Array():
		set(value):
			travelled = value
			queue_redraw()
	var _sleepers := PackedVector2Array()

	func _draw() -> void:
		if way.size() < 2:
			return
		draw_polyline(way, Color("6b5a4a"), 8, true)
		draw_multiline(_sleepers, Color("f6ead0"), 3)
		if travelled.size() > 1:
			draw_polyline(travelled, UI.GOLD, 10, true)


func _init() -> void:
	for land: String in Content.common.playable:
		_icons[land] = load(ArtView.path_for(Content.laender[land].map_icon))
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
	var borders := Borders.new()
	borders.polys = _polys
	for layer: Control in [borders, _rails]:
		layer.show_behind_parent = true  # Below the pins and names.
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(self, layer, Rect2(0, 0, 1920, 1200))
	UI.place(self, UI.label("Bellas Österreich-Reise", 72, UI.RED), Rect2(360, 20, 1200, 120))
	UI.place(self, _train, Rect2(pin(here()) + Vector2(70, -34), Vector2(140, 58)))
	UI.place(self, _bubble, Rect2(30, 850, 1240, 330))
	UI.place(self, IconButton.new("book", main.show_story, UI.GREEN), Rect2(30, 24, 144, 144))
	UI.place(self, IconButton.new("gear", main.show_settings, Color("8a7a6a")), Rect2(1746, 24, 144, 144))
	UI.place(self, IconButton.new("passport", main.show_passport, Color("2f6f9f")), Rect2(1690, 990, 180, 180))
	_bubble.pose("wave")
	# The system voice needs a moment after the app starts.
	await get_tree().create_timer(0.8).timeout
	var line := greeting()
	Sound.say(line, Content.line(line))


## Bella always names the next stamp that is still missing. The order in common.json makes a round trip.
static func greeting() -> String:
	if Save.data.stamps.is_empty():
		return "first_stamp"
	for land: String in Content.common.playable:
		if land not in Save.data.stamps:
			return "next_" + land
	return "welcome_back"


func _process(delta: float) -> void:
	_pulse += delta
	queue_redraw()


func land_at(pos: Vector2) -> String:
	for land: String in Content.common.playable:
		if pos.distance_to(_pins[land]) <= PLACE_TOUCH:
			return land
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


## Points of railway pieces in screen coordinates. Pieces count from 1, negative means backwards.
static func rail_points(pieces: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var k := MAP_RECT.size.x / 1000.0
	for piece in pieces:
		var line: Array = Content.rails.lines[absi(int(piece)) - 1]
		for i in line.size():
			var p: Array = line[i if piece > 0 else line.size() - 1 - i]
			var point := MAP_RECT.position + Vector2(p[0], p[1]) * k
			if out.is_empty() or not out[-1].is_equal_approx(point):
				out.append(point)
	return out


## The real way by train from one capital to another.
static func route(from: String, to: String) -> PackedVector2Array:
	if Content.rails.routes.has("%s-%s" % [from, to]):
		return rail_points(Content.rails.routes["%s-%s" % [from, to]])
	var out := rail_points(Content.rails.routes["%s-%s" % [to, from]])
	out.reverse()
	return out


static func length_of(line: PackedVector2Array) -> float:
	var sum := 0.0
	for i in line.size() - 1:
		sum += line[i].distance_to(line[i + 1])
	return sum


static func point_at(line: PackedVector2Array, distance: float) -> Vector2:
	for i in line.size() - 1:
		var step := line[i].distance_to(line[i + 1])
		if distance <= step and step > 0:
			return line[i].lerp(line[i + 1], maxf(distance, 0) / step)
		distance -= step
	return line[-1]


## Where Bella is now: the last place she travelled to, at first the home Bundesland.
static func here() -> String:
	return Save.data.at if Save.data.at else Save.data.home_land


## Every trip goes on from there. If she is there already, she comes in from the nearest neighbour.
static func start_for(land: String) -> String:
	if here() != land:
		return here()
	var best := ""
	for other: String in Content.common.laender:
		if other != land and (best == "" or length_of(route(other, land)) < length_of(route(best, land))):
			best = other
	return best


## Bella's train follows the real railway line, then the minigame starts.
func _travel_to(land: String) -> void:
	_travelling = true
	_bubble.pose("cheer")
	Sound.say("travel_" + land, Content.line("travel") % Content.common.laender[land])
	var way := route(start_for(land), land)
	_rails.way = way
	Save.data.at = land
	Save.save_game()
	var train := _train
	train.size = Vector2(250, 104)
	train.pivot_offset = Vector2(125, 98)
	var length := length_of(way)
	var drive := func(at: float) -> void:
		var place := point_at(way, at)
		train.position = place - train.pivot_offset
		# Looks a little ahead, so that small bends do not turn the train around.
		var ahead := point_at(way, minf(at + 60, length)).x - point_at(way, maxf(at - 60, 0)).x
		if absf(ahead) > 12:
			train.scale.x = signf(ahead)
		var done := PackedVector2Array([way[0]])
		var sum := 0.0
		for i in way.size() - 1:
			sum += way[i].distance_to(way[i + 1])
			if sum >= at:
				break
			done.append(way[i + 1])
		done.append(place)
		_rails.travelled = done
	drive.call(0.0)
	var t := create_tween()
	t.tween_method(drive, 0.0, length, clampf(length / 210, 4.0, 7.0)).set_trans(Tween.TRANS_SINE)
	t.tween_interval(0.4)
	t.tween_callback(main.play.bind(land))


func _draw() -> void:
	var font := get_theme_default_font()
	for land: String in _pins:
		var p: Vector2 = _pins[land]
		var playable: bool = land in Content.common.playable
		if playable:
			_draw_place(land, p)
		else:
			draw_circle(p, 9, UI.INK, true, -1, true)
			draw_circle(p, 5, Color.WHITE, true, -1, true)
		if land == Save.data.home_land:
			_draw_house(p + (Vector2(-58, -44) if playable else Vector2(0, -34)))
		if land != "wien" and Save.data.level >= 2:
			var text: String = Content.common.laender[land]
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			var center := p.x - 50 if land == "niederoesterreich" else p.x  # Leave room for Wien.
			var x := clampf(center - w / 2, 20, 1900 - w)
			var y := p.y + (104 if playable else 42)
			if playable and p.y > 850:
				y = p.y - 84  # Below is Bella's bubble.
			draw_string_outline(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 10, Color(1, 1, 1, 0.85))
			draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UI.INK)


## A round picture. It pulses until the stamp is earned, then it gets a green tick.
func _draw_place(land: String, p: Vector2) -> void:
	var done: bool = land in Save.data.stamps
	var r := 62.0 if done else 62 + sin(_pulse * 3) * 7
	draw_circle(p, r, UI.CARD, true, -1, true)
	draw_circle(p, r, UI.RED, false, 8, true)
	var icon: Texture2D = _icons[land]
	var s := icon.get_size() * (90 / icon.get_size().y)
	draw_texture_rect(icon, Rect2(p - s / 2, s), false)
	if done:
		draw_circle(p + Vector2(48, -48), 24, UI.GREEN, true, -1, true)
		draw_polyline(PackedVector2Array([p + Vector2(37, -48), p + Vector2(46, -39), p + Vector2(60, -58)]), Color.WHITE, 6, true)


func _draw_house(c: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(-22, 0), c + Vector2(0, -20), c + Vector2(22, 0)]), UI.RED)
	draw_rect(Rect2(c + Vector2(-15, 0), Vector2(30, 20)), UI.CARD)
	draw_rect(Rect2(c + Vector2(-15, 0), Vector2(30, 20)), UI.INK, false, 2)
