extends Node3D
## Watch duties are advanced by the raid, so a map or pause stops the delivery and bell.

signal bell_struck
signal delivery_arrived

const Crew := preload("res://characters/visuals/crew.gd")
const Watch := preload("res://outpost/watch_crew.gd")
const Bell := preload("res://outpost/watch_bell.gd")
const STORE := Vector3(4.08, 0.0, -1.03)
const RUNNER_START := Vector3(1.26, 0.0, 1.80)
const HANDOFF := Vector3(2.70, 0.0, 5.35)
const LOOKOUT_POST := Vector3(4.46, 0.0, 4.67)
const BELL_POST := Vector3(5.79, 0.0, 4.42)
const STORE_BELL := Vector3(7.08, 0.0, 4.42)

enum Duty { SORT, FETCH, DELIVER, OFFER, RETURN, HOME }

var runner: Node3D
var scout: Node3D
var duty := Duty.SORT
var _clock := 0.0
var _strikes := 0
var _bell_delay := 0.0
var _swing := 0.0
var _bell: Node3D
var _spare: Node3D
var _watch_target := Vector3.ZERO
var defense: Watch


func bell_position() -> Vector3:
	return _bell.global_position


func begin_defense(night: Node3D) -> void:
	# The expedition has its own rescued actors, and a visit has no active defense.
	if night.visiting or night.round.hunting or night.round._crew_members.is_empty():
		return
	defense = Watch.new()
	defense.name = "WatchCrew"
	night.add_child(defense)
	defense.begin(night)


func advance_defense(delta: float) -> void:
	if is_instance_valid(defense):
		defense.advance(delta)


func brace(post: String) -> void:
	if is_instance_valid(defense):
		defense.brace(post)


func _ready() -> void:
	runner = _person("SupplyRunner", "runner", RUNNER_START)
	scout = _person("Lookout", "traps", LOOKOUT_POST)
	_bell = Bell.new()
	add_child(_bell)
	_bell.position = BELL_POST
	_spare = Bell.supply_tin()
	runner.carry_tin(_spare)
	reset()


func _person(label: String, role: String, at: Vector3) -> Node3D:
	var person := Crew.new()
	person.name = label
	person.role = role
	# Mara is still on the ice and Tova is on patrol when the watch begins.
	person.identity = "Edda" if role == "runner" else "Liv"
	add_child(person)
	person.position = at
	return person


func reset() -> void:
	defense = null
	var night = get_parent().get("_night")
	var has_store := is_instance_valid(night) and is_instance_valid(night.storehouse)
	_bell.position = STORE_BELL if has_store else BELL_POST
	duty = Duty.SORT
	_clock = 0.0
	_swing = 0.0
	_strikes = 0
	_bell_delay = 0.0
	_watch_target = Vector3.ZERO
	runner.position = RUNNER_START
	runner.rotation.y = PI + 0.37
	runner.set_motion(0.0)
	runner.set_pose("idle")
	scout.position = STORE_BELL + Vector3(-1.26, 0, 0.12) if has_store else LOOKOUT_POST
	scout.rotation.y = -2.2
	scout.set_motion(0.0)
	scout.set_pose("idle")
	_spare.hide()
	_bell.set_swing(0.0)


func begin_watch() -> void:
	duty = Duty.FETCH


func spot(post: String, threat: Vector3) -> void:
	_watch_target = threat
	_strikes = 1 if post == "gate" else 2
	_bell_delay = 0.0


func can_hand_over() -> bool:
	return duty == Duty.OFFER


func handed_over() -> void:
	duty = Duty.RETURN
	_spare.hide()


func advance(delta: float, prep: bool, supply_ready: bool, player_position: Vector3) -> void:
	_clock += delta
	_bell_delay -= delta
	if _strikes > 0 and _bell_delay <= 0.0:
		_strikes -= 1
		_bell_delay = 0.44
		_swing = 1.0
		bell_struck.emit()
	_swing = maxf(0.0, _swing - delta * 0.78)
	_bell.set_swing(sin((1.0 - _swing) * 11.5) * _swing * 0.44)
	scout.set_pose("alarm" if _swing > 0.15 else "idle", _swing)
	var watch := _watch_target
	if _swing > 0.15:
		watch = _bell.position
	if watch.is_zero_approx():
		watch = player_position if prep and scout.position.distance_to(player_position) < 4.0 else Vector3(6.0 + 9.0 * sin(_clock * 0.32), 0, 20)
	_face(scout, watch, delta)
	match duty:
		Duty.SORT:
			_face(runner, player_position, delta)
		Duty.FETCH:
			if _walk(runner, STORE, 2.05, delta):
				_spare.show()
				duty = Duty.DELIVER if supply_ready else Duty.HOME
		Duty.HOME:
			var greeting := prep and runner.position.distance_squared_to(player_position) < 7.0
			_face(runner, player_position if greeting else RUNNER_START, delta)
			runner.set_pose("offer" if greeting else "idle")
			if supply_ready:
				duty = Duty.DELIVER
		Duty.DELIVER:
			if _walk(runner, HANDOFF, 3.5, delta):
				duty = Duty.OFFER
				delivery_arrived.emit()
		Duty.OFFER:
			runner.set_pose("offer")
			_face(runner, player_position, delta)
		Duty.RETURN:
			if _walk(runner, STORE, 2.0, delta):
				duty = Duty.HOME


func _walk(person: Node3D, destination: Vector3, speed: float, delta: float) -> bool:
	_face(person, destination, delta)
	var to := destination-person.position
	var stride := smoothstep(-0.22,0.82,-person.basis.z.dot(to.normalized()))
	var speed_now: float = move_toward(person._speed, minf(speed,sqrt(10.8*to.length()))*stride,delta*6.6)
	person.position = person.position.move_toward(destination,speed_now*delta)
	var arrived := person.position.distance_squared_to(destination)<0.0001
	person.set_motion(0.0 if arrived else speed_now)
	person.set_pose("idle" if arrived else "walk")
	return arrived


func _face(person: Node3D, at: Vector3, delta: float) -> void:
	var offset := at - person.position
	if offset.length_squared() > 0.005:
		person.rotation.y = lerp_angle(person.rotation.y, atan2(-offset.x, -offset.z), 1.0 - exp(-6.8 * delta))
