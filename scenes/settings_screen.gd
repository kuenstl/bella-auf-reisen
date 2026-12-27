class_name SettingsScreen
extends Control
## Level, sound and starting again. Nothing here is lost by tapping around: only the new start asks first.

var main: Node
var _page: Control


func _ready() -> void:
	UI.place(self, IconButton.new("home", main.show_map), Rect2(30, 24, 144, 144))
	_show_settings()


func _new_page(title: String) -> void:
	if _page:
		_page.queue_free()
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, _page, Rect2(0, 0, 1920, 1200))
	UI.place(_page, UI.label(title, 60, UI.RED), Rect2(300, 20, 1320, 120))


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
	UI.place(_page, UI.button("Von vorne beginnen", _confirm_reset, UI.RED, 36), Rect2(990, 1010, 440, 150))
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
	_new_page("Von vorne beginnen?")
	UI.place(_page, UI.label("Alle Stempel und Sticker verschwinden. Bella erzählt ihre Geschichte noch einmal vom Anfang.", 44), Rect2(360, 230, 1200, 180))
	var reset := func():
		Save.reset_progress()
		main.show_story()
	UI.place(_page, UI.button("Nein, weiterspielen", _show_settings, UI.GREEN), Rect2(380, 520, 560, 180))
	UI.place(_page, UI.button("Ja, von vorne", reset, Color("8a7a6a")), Rect2(980, 520, 560, 180))


func _show_credits() -> void:
	_new_page("Über das Spiel")
	var text := "Bilder: mit KI erstellt (Google Gemini). Vorbild für Bella ist eine echte Katze.\n\nKarte: Flooh Perlot, nach Daten von Statistik Austria (data.statistik.gv.at), CC BY 4.0, vereinfacht. Bahnlinien: Natural Earth.\n\nSchrift: Andika, SIL Open Font License 1.1.\n\nErstellt mit der Godot Engine, MIT-Lizenz (godotengine.org/license).\n\nDieses Spiel braucht kein Internet und sammelt keine Daten."
	UI.place(_page, UI.label(text, 36), Rect2(260, 160, 1400, 760))
	UI.place(_page, UI.button("Zurück", _show_settings), Rect2(810, 980, 300, 150))
