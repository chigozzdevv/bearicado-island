extends SceneTree
## Verify imported resources on disk, never substitute clips in the tests.
const Soundscape := preload("res://outpost/soundscape.gd")
var failures := 0

func check(ok: bool, text: String) -> void:
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ")+text)

func _initialize() -> void:
	var clips := {}
	for cue: String in Soundscape.TAKES:
		var previous: AudioStream
		var valid := true
		var count: int = Soundscape.TAKES[cue].size()
		for take: String in Soundscape.TAKES[cue]:
			var clip := Soundscape._load_clip(take) as AudioStreamWAV
			valid = valid and clip != null and clip.mix_rate == 44100 and clip.get_length() > 0.15
			if clip: clips[take] = clip
		for i in 32:
			var selected := Soundscape.select(cue)
			valid = valid and selected != null and (count == 1 or previous != selected)
			previous = selected
		check(valid, "%s has %d imported takes and never immediately repeats a variant" % [cue, count])
	for name in ["swish","empty","bell","aurora"]:
		check(Soundscape.select(name) != null,"Loaded " + name)
	var wind := Soundscape.select("wind") as AudioStreamWAV
	check(wind != null and wind.stereo and wind.get_length() >= 21.9, "The island has a stereo wind bed")
	var close := Soundscape.select("rifle") as AudioStreamWAV
	check(close != null and close.stereo and close.get_length() > 1.4, "Stereo valley reflections")
	if DisplayServer.get_name()=="headless":
		Soundscape.play(root,"snow_step",Vector3.ZERO,-17)
		check(root.get_child_count() == 0, "Silent simulation creates no voices")
	quit(1 if failures else 0)
