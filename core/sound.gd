extends Node
## Speech and sound effects. A recorded file assets/audio/voice/<id>.ogg wins;
## without one, the tablet's own German voice reads the text (offline).

signal spoken(text: String)

const SFX := "res://assets/audio/sfx/%s.ogg"
const VOICE := "res://assets/audio/voice/%s.ogg"

var last_text := ""
var last_id := ""
var _voice := AudioStreamPlayer.new()
var _sfx := AudioStreamPlayer.new()
var _tts_voice := ""
var _bells: Array[AudioStreamPlayer] = []  ## Several, so that notes may overlap.


func _ready() -> void:
	add_child(_voice)
	add_child(_sfx)
	for i in 6:
		var player := AudioStreamPlayer.new()
		player.stream = load(SFX % "bell")
		_bells.append(player)
		add_child(player)


## The system reports its voices only some time after start, so look again until one is found.
func tts_voice() -> String:
	if _tts_voice == "" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		_tts_voice = pick_voice(DisplayServer.tts_get_voices())
	return _tts_voice


## Austrian German first, then any German voice. Voices that need internet are skipped.
static func pick_voice(voices: Array) -> String:
	var best := ""
	for v: Dictionary in voices:
		var lang := str(v.language).replace("_", "-").to_lower()
		if "network" in str(v.id).to_lower():
			continue
		if lang.begins_with("de-at"):
			return v.id
		if best == "" and (lang == "de" or lang.begins_with("de-")):
			best = v.id
	return best


func say(id: String, text: String) -> void:
	last_id = id
	last_text = text
	stop()
	spoken.emit(text)
	if ResourceLoader.exists(VOICE % id):
		_voice.stream = load(VOICE % id)
		_voice.volume_db = linear_to_db(Save.data.voice_volume)
		_voice.play()
	elif tts_voice() != "":
		DisplayServer.tts_speak(text, _tts_voice, int(Save.data.voice_volume * 100), 1.1, 0.9, 0, true)


func repeat_last() -> void:
	if last_text != "":
		say(last_id, last_text)


func stop() -> void:
	_voice.stop()
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()


## Seconds to wait so that a line can be heard and read before the next one.
func duration(text: String) -> float:
	var seconds := 1.0 + text.length() * 0.075
	if text == last_text and _voice.playing:
		seconds = maxf(seconds, _voice.stream.get_length() + 0.4)  # Never cut off a recording.
	return seconds


func play(id: String) -> void:
	_sfx.stream = load(SFX % id)
	_sfx.volume_db = linear_to_db(maxf(Save.data.sound_volume, 0.0001))
	_sfx.play()


## The recorded bell is a C5; other notes are the same sound, faster or slower.
func bell(pitch: float) -> void:
	var player: AudioStreamPlayer = _bells.pop_front()
	_bells.append(player)
	player.pitch_scale = pitch
	player.volume_db = linear_to_db(maxf(Save.data.sound_volume, 0.0001))
	player.play()
