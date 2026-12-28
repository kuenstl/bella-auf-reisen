extends Control
## Switches between screens. Every screen is a Control with a `main` variable.

const PLAY_MINUTES_BEFORE_BREAK := 12.0

var screen: Control
var _break_at := 0.0


func _ready() -> void:
	_reset_break()
	if OS.has_feature("web"):
		_go(StartScreen.new())  # Browsers stay silent until the first tap.
	else:
		show_map()


func _reset_break() -> void:
	_break_at = Time.get_ticks_msec() / 60000.0 + PLAY_MINUTES_BEFORE_BREAK


func _go(next: Control) -> void:
	Sound.stop()
	if screen:
		screen.queue_free()
	screen = next
	screen.set("main", self)
	screen.size = Vector2(1920, 1200)
	add_child(screen)


func show_map() -> void:
	if not Save.data.story:
		show_story()
	elif Time.get_ticks_msec() / 60000.0 >= _break_at:
		_reset_break()
		_go(SleepScreen.new())
	else:
		_go(MapScreen.new())


func show_story() -> void:
	_go(StoryScreen.new())


## After a round: `land` is where we were, `is_new` whether this is its first stamp.
func show_passport(land := "", is_new := false, new_sticker := "") -> void:
	_go(PassportScreen.new(land, is_new, new_sticker))


func show_settings() -> void:
	_go(SettingsScreen.new())


func play(land: String) -> void:
	match Content.laender[land].game:
		"safari": _go(FotoSafari.new(land))
		"concert": _go(ConcertGame.new(land))
		"gates": _go(GateGame.new(land))
		"clock": _go(ClockGame.new(land))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if screen is MapScreen:
			get_tree().quit()
		else:
			show_map()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		Sound.stop()
