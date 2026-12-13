extends RefCounted
## The valley is stereo. Keep nearby actions centered on the listener, and
## leave contacts, warnings and steps at the places where they happened.
const TAKES := {
	"rifle": ["rifle", "rifle_b", "rifle_c"],
	"reload": ["reload", "reload_b"],
	"bear": ["bear", "bear_b", "bear_c"],
	"gate": ["gate", "gate_b", "gate_c"],
	"break": ["collapse"],
	"ice": ["ice", "ice_b", "ice_c"],
	"blade_hit": ["blade_hit", "blade_hit_b", "blade_hit_c"],
	"hurt": ["hurt","hurt_b"],
	"thud": ["thud","thud_b"],
	"snow": ["snow","snow_b"],
	"snow_step": ["snow_step_a", "snow_step_b", "snow_step_c", "snow_step_d"],
	"board_step": ["board_step", "board_step_b", "board_step_c"],
	"ice_step": ["ice_step", "ice_step_b", "ice_step_c"],
}
const NEAR := ["rifle", "reload", "empty", "hurt", "swish"]
const LEVELS := {
	"rifle": 0.0, "blade_hit": 2.0, "thud": 1.0, "gate": 1.0, "break": 1.5,
	"bell": -2.0, "snow_step": 4.0, "board_step": 1.0, "ice_step": 3.0,
}
const STATE_KEY := &"bearicado_soundscape"

static func _state() -> Dictionary:
	# Own the samples for exactly one game session. A separate random stream
	# means hearing a sound never changes the next wave.
	var session := Engine.get_main_loop()
	if not session.has_meta(STATE_KEY):
		session.set_meta(STATE_KEY, {"clips":{}, "last":{}, "rng":RandomNumberGenerator.new()})
	return session.get_meta(STATE_KEY)

static func prepare() -> void:
	if DisplayServer.get_name() == "headless": return
	for takes: Array in TAKES.values():
		for key: String in takes: _load_clip(key)
	# Apply one safety ceiling to overlapping world sounds. The player still
	# controls the master bus volume, including mute, via settings.
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0,i) is AudioEffectHardLimiter: return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.35
	AudioServer.add_bus_effect(0, limiter)

static func _load_clip(key: String) -> AudioStream:
	var cache: Dictionary = _state().clips
	if not cache.has(key):
		var path := "res://assets/audio/%s.wav" % key
		if not ResourceLoader.exists(path): return null
		cache[key] = load(path)
	return cache[key]

static func select(cue: String) -> AudioStream:
	if not TAKES.has(cue): return _load_clip(cue)
	var takes: Array = TAKES[cue]
	if takes.size() == 1: return _load_clip(takes[0])
	var state := _state()
	var rng: RandomNumberGenerator = state.rng
	var prior: int = state.last.get(cue,-1)
	var choice := rng.randi_range(0, takes.size() - (1 if prior < 0 else 2))
	if prior >= 0 and choice >= prior: choice += 1
	state.last[cue] = choice
	return _load_clip(takes[choice])

static func play(host: Node, cue: String, at: Vector3, gain: float, pitch := 1.0, bus: StringName = &"Master") -> Node:
	if DisplayServer.get_name() == "headless": return null
	var clip := select(cue)
	if not clip: return null
	var rng: RandomNumberGenerator = _state().rng
	var volume: float = gain + float(LEVELS.get(cue,0)) + rng.randf_range(-0.75,0.0)
	var spread := 0.0 if cue == "bell" else (0.066 if cue.ends_with("_step") else 0.026)
	var speed := pitch * rng.randf_range(1.0-spread,1.0+spread)
	if cue in NEAR:
		var direct := AudioStreamPlayer.new()
		direct.stream = clip
		direct.bus = bus
		direct.volume_db = volume
		direct.pitch_scale = speed
		host.add_child(direct)
		direct.finished.connect(direct.queue_free)
		direct.play()
		return direct
	var source := AudioStreamPlayer3D.new()
	source.stream = clip
	source.bus = bus
	source.volume_db = volume
	source.pitch_scale = speed
	source.unit_size = 4.3 if cue.ends_with("_step") else (14.0 if cue=="bell" else 8.0)
	source.max_distance = 60.0
	source.max_db = minf(-4.0, volume + 1.0)
	source.panning_strength = 0.52 if cue.ends_with("_step") else 1.0
	host.add_child(source)
	source.global_position = at
	source.finished.connect(source.queue_free)
	source.play()
	return source
