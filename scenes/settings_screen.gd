class_name SettingsScreen
extends Control
## For adults, behind a sum that young children cannot solve by tapping around.

var main: Node
var _a := randi_range(6, 9)
var _b := randi_range(6, 9)
var _typed := ""
var _page: Control


func _ready() -> void:
	UI.place(self, IconButton.new("home", main.show_map), Rect2(30, 24, 144, 144))
	_show_gate()


func _new_page(title: String) -> void:
	if _page:
		_page.queue_free()
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, _page, Rect2(0, 0, 1920, 1200))
	UI.place(_page, UI.label(title, 60, UI.RED), Rect2(300, 20, 1320, 120))


func _show_gate() -> void:
	_new_page("Für Erwachsene")
	UI.place(_page, UI.label("Wie viel ist %d × %d?" % [_a, _b], 60), Rect2(300, 140, 1320, 110))
	var answer := UI.label("_", 70)
	UI.place(_page, answer, Rect2(300, 245, 1320, 125))
	for i in 10:
		var digit := (i + 1) % 10
		var pos := Vector2(592 + (i % 3) * 250, 380 + (i / 3) * 175)
		if digit == 0:
			pos.x += 250
		UI.place(_page, UI.button(str(digit), func(): _type(str(digit), answer), Color("2f6f9f"), 60), Rect2(pos, Vector2(235, 160)))


func _type(digit: String, answer: Label) -> void:
	_typed += digit
	answer.text = _typed
	if _typed.length() < 2:
		return
	if int(_typed) == _a * _b:
		_show_settings()
	else:
		_typed = ""
		answer.text = "_"
		Sound.play("try_again")


func _show_settings() -> void:
	_new_page("Einstellungen")
	_row("Stufe", 170, Content.common.levels, func(): return Save.data.level - 1, func(i): Save.data.level = i + 1)
	_row("Stufe automatisch anpassen", 330, ["Ja", "Nein"], func(): return 0 if Save.data.auto_level else 1, func(i): Save.data.auto_level = i == 0)
	_row("Text anzeigen", 490, ["Ja", "Nein"], func(): return 0 if Save.data.subtitles else 1, func(i): Save.data.subtitles = i == 0)
	var volumes := [0.0, 0.4, 0.7, 1.0]
	var names := ["Aus", "Leise", "Mittel", "Laut"]
	_row("Stimme", 650, names, func(): return volumes.find(Save.data.voice_volume), func(i): Save.data.voice_volume = volumes[i])
	_row("Töne", 810, names, func(): return volumes.find(Save.data.sound_volume), func(i): Save.data.sound_volume = volumes[i])
	UI.place(_page, UI.button("Mein Bundesland", _show_home_land, Color("2f6f9f"), 36), Rect2(90, 1010, 420, 150))
	UI.place(_page, UI.button("Über das Spiel", _show_credits, Color("2f6f9f"), 36), Rect2(540, 1010, 420, 150))
	UI.place(_page, UI.button("Fortschritt löschen", _confirm_reset, Color("8a7a6a"), 36), Rect2(990, 1010, 440, 150))
	if Sound.tts_voice() == "":
		UI.place(_page, UI.label("Keine deutsche Stimme gefunden. Bitte in den Android-Einstellungen unter „Text-in-Sprache“ Deutsch installieren.", 26, UI.RED), Rect2(1450, 990, 440, 190))


func _row(title: String, y: float, options: Array, get_index_: Callable, set_index: Callable) -> void:
	var l := UI.label(title, 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(_page, l, Rect2(90, y, 560, 144))
	var width := 1170.0 / options.size() - 15
	var buttons: Array[Button] = []
	var refresh := func():
		for i in buttons.size():
			UI.set_selected(buttons[i], i == get_index_.call())
	for i in options.size():
		var b := UI.button(options[i], func():
			set_index.call(i)
			Save.save_game()
			refresh.call(), UI.GREEN, 36)
		buttons.append(b)
		UI.place(_page, b, Rect2(660 + i * (width + 15), y, width, 144))
	refresh.call()


func _show_home_land() -> void:
	_new_page("Mein Bundesland")
	var i := 0
	for land: String in Content.common.laender:
		var choose := func():
			Save.data.home_land = land
			Save.save_game()
			_show_settings()
		var color := UI.GREEN if land == Save.data.home_land else Color("2f6f9f")
		UI.place(_page, UI.button(Content.common.laender[land], choose, color, 40), Rect2(210 + (i % 3) * 510, 220 + (i / 3) * 210, 480, 180))
		i += 1


func _confirm_reset() -> void:
	_new_page("Alle Stempel und Sticker löschen?")
	var reset := func():
		Save.reset_progress()
		_show_settings()
	UI.place(_page, UI.button("Nein, behalten", _show_settings, UI.GREEN), Rect2(420, 480, 500, 180))
	UI.place(_page, UI.button("Ja, löschen", reset, Color("8a7a6a")), Rect2(1000, 480, 500, 180))


func _show_credits() -> void:
	_new_page("Über das Spiel")
	var text := "Bilder: mit KI erstellt (Google Gemini). Vorbild für Bella ist eine echte Katze.\n\nKarte: Flooh Perlot, nach Daten von Statistik Austria (data.statistik.gv.at), CC BY 4.0, vereinfacht.\n\nSchrift: Andika, SIL Open Font License 1.1.\n\nErstellt mit der Godot Engine, MIT-Lizenz (godotengine.org/license).\n\nDieses Spiel braucht kein Internet und sammelt keine Daten."
	UI.place(_page, UI.label(text, 36), Rect2(260, 160, 1400, 760))
	UI.place(_page, UI.button("Zurück", _show_settings), Rect2(810, 980, 300, 150))
