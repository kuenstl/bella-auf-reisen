class_name ClockFace
extends Control
## A big clock. The hands are turned with one finger and snap to the times this level uses.
## The short hand always stands where it belongs, e.g. half way between 11 and 12 at half past eleven.

signal turned

const HOUR_COLOR := Color("c8392f")
const MINUTE_COLOR := Color("2f6f9f")

var hour := 12  ## 1 to 12
var minute := 0
var step := 60  ## Minutes between two positions of the long hand. 60: it stays on the 12.
var enabled := true
var help := []:  ## [hour, minute] glows, or empty.
	set(value):
		help = value
		queue_redraw()
var swap := 0.0:  ## 1: long and short hand are exchanged, as on the real Uhrturm.
	set(value):
		swap = value
		queue_redraw()
var _held := ""
var _hour_angle := 0.0
var _minute_angle := 0.0


func _ready() -> void:
	_hour_angle = hour_angle(hour, minute)
	_minute_angle = minute_angle(minute)


## Angles in radians, clockwise from the 12.
static func hour_angle(h: int, m: int) -> float:
	return deg_to_rad((h % 12) * 30 + m * 0.5)


static func minute_angle(m: int) -> float:
	return deg_to_rad(m * 6)


## "8 Uhr", "Viertel nach 8", "halb 9", "Viertel vor 9". Keep in step with tools/make_voices.py.
static func words(h: int, m: int) -> String:
	var next := h % 12 + 1
	match m:
		15: return "Viertel nach %d" % h
		30: return "halb %d" % next
		45: return "Viertel vor %d" % next
	return "%d Uhr" % h


func set_time(h: int, m: int) -> void:
	hour = h
	minute = m


func shows(time: Array) -> bool:
	return hour == int(time[0]) and minute == int(time[1])


## Where a finger has to be to hold this hand. Used by the tests as well.
func tip(angle: float, long: bool) -> Vector2:
	return size / 2 + Vector2.UP.rotated(angle) * size.x / 2 * (0.55 if long else 0.33)


func _gui_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_held = _hand_at(event.position) if event.pressed else ""
		if _held:
			_turn(event.position)
	elif event is InputEventMouseMotion and _held:
		_turn(event.position)


## The hand closest to the finger. If both point the same way, the outer part belongs to the long one.
func _hand_at(pos: Vector2) -> String:
	var from_center := pos - size / 2
	if from_center.length() < size.x * 0.05:
		return ""
	if step >= 60:
		return "hour"
	var angle := Vector2.UP.angle_to(from_center)
	var to_hour := absf(angle_difference(angle, hour_angle(hour, minute)))
	var to_minute := absf(angle_difference(angle, minute_angle(minute)))
	if absf(to_hour - to_minute) < deg_to_rad(12):
		return "minute" if from_center.length() > size.x * 0.23 else "hour"
	return "hour" if to_hour < to_minute else "minute"


func _turn(pos: Vector2) -> void:
	var degrees := fposmod(rad_to_deg(Vector2.UP.angle_to(pos - size / 2)), 360)
	var before := [hour, minute]
	if _held == "hour":
		hour = hour_at(degrees, minute)
	else:
		minute = posmod(roundi(degrees / 6 / step) * step, 60)
	if before != [hour, minute]:
		Sound.play("tap")
		turned.emit()


## The hour whose place on the clock is closest to the finger. At quarter past and half past, a finger
## on a number means that number, although the short hand then stands a little further.
static func hour_at(degrees: float, m: int) -> int:
	var towards_number: float = {15: 5.0, 30: 8.0}.get(m, 0.0)
	return posmod(floori((degrees - m * 0.5 + 15 + towards_number) / 30) - 1, 12) + 1


func _process(delta: float) -> void:
	_hour_angle = lerp_angle(_hour_angle, hour_angle(hour, minute), minf(delta * 18, 1))
	_minute_angle = lerp_angle(_minute_angle, minute_angle(minute), minf(delta * 18, 1))
	queue_redraw()


func _draw() -> void:
	var c := size / 2
	var r := size.x / 2
	draw_circle(c + Vector2(0, 10), r, Color(0, 0, 0, 0.2), true, -1, true)
	draw_circle(c, r, Color("6b4a32"), true, -1, true)
	draw_circle(c, r * 0.965, UI.GOLD, true, -1, true)
	draw_circle(c, r * 0.94, UI.CARD, true, -1, true)
	var font := get_theme_default_font()
	var font_size := int(r * 0.2)
	for i in 60:
		var way := Vector2.UP.rotated(i * TAU / 60)
		var big := i % 5 == 0
		draw_line(c + way * r * (0.85 if big else 0.885), c + way * r * 0.915, UI.INK if big else Color("a8977f"), 8 if big else 3, true)
	if help:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		var glow := Color(UI.GOLD, 0.55 + 0.35 * pulse)
		draw_line(c, c + Vector2.UP.rotated(hour_angle(help[0], help[1])) * r * 0.42, glow, r * 0.17, true)
		draw_circle(c + Vector2.UP.rotated(hour_angle(help[0], help[1])) * r * 0.42, r * 0.085, glow, true, -1, true)
		if step < 60:
			draw_line(c, c + Vector2.UP.rotated(minute_angle(help[1])) * r * 0.63, glow, r * 0.12, true)
			draw_circle(c + Vector2.UP.rotated(minute_angle(help[1])) * r * 0.63, r * 0.06, glow, true, -1, true)
	for i in range(1, 13):
		var text := str(i)
		var box := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var at := c + Vector2.UP.rotated(i * TAU / 12) * r * 0.74
		draw_string(font, at + Vector2(-box.x / 2, font_size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UI.INK)
	_hand(c, _minute_angle, r * lerpf(0.63, 0.42, swap), r * lerpf(0.055, 0.085, swap), MINUTE_COLOR)
	_hand(c, _hour_angle, r * lerpf(0.42, 0.63, swap), r * lerpf(0.085, 0.055, swap), HOUR_COLOR)
	draw_circle(c, r * 0.075, UI.INK, true, -1, true)
	draw_circle(c, r * 0.035, UI.GOLD, true, -1, true)


func _hand(c: Vector2, angle: float, length: float, width: float, color: Color) -> void:
	var way := Vector2.UP.rotated(angle)
	var side := way.orthogonal() * width / 2
	draw_colored_polygon(PackedVector2Array([
		c - way * width * 1.6 + side, c - way * width * 1.6 - side,
		c + way * (length - width * 1.8) - side, c + way * (length - width * 1.8) - side * 2.4,
		c + way * length, c + way * (length - width * 1.8) + side * 2.4, c + way * (length - width * 1.8) + side]), color)
