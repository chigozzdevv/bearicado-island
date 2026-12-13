extends RefCounted
const Profile := preload("res://outpost/profile.gd")
var lines := PackedStringArray()
var _voices := PackedStringArray()

func deliver(speaker: String, words: String) -> void:
	var entry := speaker.capitalize()+"  ·  "+words
	if lines.is_empty() or lines[-1] != entry: lines.append(entry)
	if lines.size() > 14: lines.remove_at(0)
	if DisplayServer.get_name() == "headless" or OS.get_environment("BEARRICADE_NO_SAVE") == "1": return
	if not bool(Profile.data().get_value("audio","dialogue",true)) or Profile.volume() < 0.01: return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH): return
	if _voices.is_empty(): _voices = DisplayServer.tts_get_voices_for_language("en")
	if _voices.is_empty(): return
	var voice := posmod(speaker.hash(),_voices.size())
	DisplayServer.tts_speak(words,_voices[voice],roundi(Profile.volume()*83),0.97,1.0,0,true)

func stop() -> void:
	if DisplayServer.get_name() != "headless" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()
