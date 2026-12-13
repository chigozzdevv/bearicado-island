extends Node3D
## Kestrel is carrying medicine. The tide and the ferry advance on the same clock as play.
const Harbor := preload("res://story/harbor.gd")
const TIDE_SECONDS := 110.0

signal transmission(speaker: String, message: String)
signal sound_requested(cue: String)
signal carrying_changed(holding: bool)

var stage := "salvage"
var tide := TIDE_SECONDS
var cargo := 3
var expired := false
var _warned := false
var _bell_cooldown := 0.0
var _landing := 0.0
var harbor := Harbor.new()

func _ready() -> void:
	add_child(harbor)

func reset_mission() -> void:
	stage = "salvage"
	tide = TIDE_SECONDS
	cargo = 3
	expired = false
	_warned = false
	_bell_cooldown = 0.0
	_landing = 0.0
	harbor.reset_harbor()
	carrying_changed.emit(false)

func begin(outer_lights := false) -> void:
	var order := "Both marks in sight. We have the insulin. Light the pier so we can make our turn." if outer_lights else "Insulin's aboard, Mara. Where's your pier light?"
	transmission.emit("KESTREL",order)
	sound_requested.emit("ferry_horn")

func advance(delta: float, raid) -> void:
	harbor.advance(delta)
	if stage == "secured":
		_landing -= delta
		if _landing <= 0.0:
			raid.finish_ferry(true)
		return
	tide = maxf(0, tide - delta)
	_bell_cooldown = maxf(0, _bell_cooldown - delta)
	if tide <= 0:
		expired = true
		raid.finish_ferry(false)
		return
	if tide <= 25 and not _warned:
		_warned = true
		transmission.emit("KESTREL", "Last water under our keel. Twenty-five seconds!")
		sound_requested.emit("radio_key")
	if stage == "inbound" and harbor.ship_berthed() and raid.phase == "harbor":
		stage = "moor"
		harbor.set_stage(stage)
		sound_requested.emit("ferry_horn")
		transmission.emit("DECKHAND", "Catch our bow line!")

func destination(raid) -> Vector3:
	match stage:
		"salvage": return Harbor.SLED
		"carry": return Harbor.BEACON
		"inbound":
			if raid.target_post == "pier" and raid.phase not in ["fallen","retreat","harbor"]:
				return Harbor.BEACON
	return Harbor.MOOR

func objective(raid) -> String:
	match stage:
		"salvage": return "Recover the lens"
		"carry": return "Light the pier"
		"inbound":
			if raid.target_post == "pier" and raid.can_hit_bear():
				return "Guard the medicine"
			return "Meet the ferry"
		"moor": return "Catch the bow line"
	return "Ferry secured"

func approach_point(raid) -> Vector3:
	var target := destination(raid)
	if target == Harbor.SLED:
		return target + Vector3(1.6,0,0.35)
	if target == Harbor.BEACON:
		return target + Vector3(0.0,0,-1.6)
	# The bitt stands on the rail. Guide the defender to the deck alongside it.
	return target + Vector3(0.62,0,-0.34)

func action(at: Vector3, raid) -> String:
	if stage == "inbound" and raid.target_post == "pier" and raid.can_hit_bear() and _bell_cooldown <= 0.0 and at.distance_to(Harbor.BEACON) <= 2.65:
		return "RING BELL"
	if stage not in ["salvage", "carry", "moor"] or at.distance_to(destination(raid)) > 2.55:
		return ""
	return {"salvage":"TAKE LENS", "carry":"FIT LENS", "moor":"TIE LINE"}[stage]

func interact(at: Vector3, raid, committed_swipe: bool) -> bool:
	match action(at, raid):
		"TAKE LENS":
			stage = "carry"
			carrying_changed.emit(true)
			sound_requested.emit("lens_latch")
			transmission.emit("MARA", "Bears have the scent of that fish. I'll hold the gate. Go!")
		"FIT LENS":
			stage = "inbound"
			carrying_changed.emit(false)
			raid.light_pier()
			sound_requested.emit("ferry_horn")
			transmission.emit("KESTREL", "Got your light. Bringing her in.")
		"RING BELL":
			_bell_cooldown = 4.0
			harbor.ring_bell()
			sound_requested.emit("bell")
			if raid.turn_pier_charge(committed_swipe):
				transmission.emit("MARA", "It's turning! The cases are safe.")
			return true
		"TIE LINE":
			stage = "secured"
			_landing = 2.25
			sound_requested.emit("line_ashore")
			transmission.emit("DECKHAND", "Made fast. Get these cases to the clinic.")
		_: return false
	harbor.set_stage(stage)
	return true
