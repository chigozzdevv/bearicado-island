extends RefCounted

const Profile := preload("res://outpost/profile.gd")

var record := {}
var _parcel := ""
var _leg := 0
var _network := false
var _sent := false

func begin(spec: Dictionary, registry) -> void:
	record = {}
	if not spec.get("island",false) or spec.has("sortie") or spec.get("replay",false): return
	_parcel = spec.get("territory","") if spec.has("journey") else spec.get("route","")
	if _parcel.is_empty(): return
	_leg = int(spec.get("leg",0))
	_sent = false
	_network = DisplayServer.get_name()!="headless" and OS.get_environment("BEARRICADE_NO_SAVE")!="1"
	var run := Crypto.new().generate_random_bytes(32).hex_encode()
	record = {"run":run,"kills":[],"steps":[]}
	if _network:
		_post(registry,"/island/watch",{"run":run,"parcel":_parcel,"leg":_leg,
			"pressure":int(spec.get("pressure",0)),"weather":spec.get("conditions","offline")})

func _post(registry, path: String, data: Dictionary) -> void:
	for attempt in 3:
		if record.get("run")!=data.run: return
		var result: Dictionary = await registry.request(path,data)
		if result.get("registered",false): return
		if not is_instance_valid(registry) or not registry.is_inside_tree(): return
		await registry.get_tree().create_timer(1.0+attempt).timeout

func sample(night, registry) -> void:
	if record.is_empty(): return
	var state = night.round
	var tick := roundi(state.elapsed*1000)
	while record.kills.size()<state.bears_stopped:
		record.kills.append(tick)
	var stage: int = state._work_step if state.crossing else (night.field.stage if night.field else 0)
	while record.steps.size()<mini(stage,32):
		record.steps.append(tick)
	if not _sent and not state._sizes.is_empty() and record.kills.size()>=state._sizes[0]:
		_sent = true
		if _network:
			_post(registry,"/island/checkpoint",{"run":record.run,"first":record.kills[state._sizes[0]-1]})

func finish(night, registry) -> void:
	if record.is_empty() or not night.round.held or not night.round.objective_done: return
	sample(night,registry)
	record.end = roundi(night.round.elapsed*1000)
	record.hp = night.round.player_health
	var parts := history(_parcel)
	parts.resize(_leg+1)
	parts[_leg] = record
	# Persist alongside the island checkpoint, before the next section starts.
	Profile.data().set_value("watches",_parcel,parts)

static func history(parcel: String) -> Array:
	return Profile.data().get_value("watches",parcel,[]).duplicate(true)
