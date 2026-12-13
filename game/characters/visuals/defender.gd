extends "res://characters/visuals/human.gd"

const SignalLantern := preload("res://characters/defender/lantern.gd")

var _signal_lamp: SignalLantern
var _alert := false
var _ready_weight := 0.0
var _signal_left := 0.0


func _make_lantern(_sculpt: Sculpture) -> void:
	_signal_lamp = SignalLantern.new()
	_signal_lamp.name = "SignalLantern"
	_elbows[1].add_child(_signal_lamp)
	_signal_lamp.position = Vector3(-0.006, -0.317, -0.019)


func set_alert(value: bool) -> void:
	_alert = value
	_signal_lamp.alert = value


func flash_signal() -> void:
	_signal_left = 0.69
	_signal_lamp.flash()


func _process(delta: float) -> void:
	_arms[0].rotation = Vector3.ZERO
	_elbows[0].rotation = Vector3.ZERO
	super(delta)
	_ready_weight = lerpf(_ready_weight, 1.0 if _alert else 0.0, 1.0 - exp(-delta * 7.5))
	_signal_left = maxf(0.0, _signal_left - delta)
	var signal_weight := smoothstep(0.0, 0.15, 0.69 - _signal_left) * smoothstep(0.0, 0.30, _signal_left)
	var hold := maxf(_ready_weight, signal_weight)
	var arm := _arms[1]
	var elbow := _elbows[1]
	arm.rotation.x = lerpf(arm.rotation.x, 0.29 + hold * 0.66, 0.73)
	arm.rotation.z = lerpf(arm.rotation.z, 0.18 - hold * 0.12, 0.84)
	arm.rotation.y = hold * 0.34
	elbow.rotation.x = lerpf(elbow.rotation.x, 0.82 + hold * 0.44, 0.79)
	# The wrist keeps the chamber upright as the upper arm changes elevation.
	var local_arm := _body.transform.basis * arm.transform.basis * elbow.transform.basis
	_signal_lamp.basis = local_arm.inverse() * Basis.from_euler(Vector3(
		-0.045 + sin(_cycle * TAU) * 0.060 * _pace, -0.33, 0.04 - _turn * 0.065))

	if hold > 0.001:
		_brace_lamp(hold)
	else:
		_arms[0].rotation.y = 0.0
		_elbows[0].rotation.y = 0.0
		_elbows[0].rotation.z = 0.0


func _brace_lamp(weight: float) -> void:
	var arm := _arms[0]
	var forearm := _elbows[0]
	var palm := Vector3(0.003, -0.313, -0.014)
	var support := _body.to_local(_signal_lamp.to_global(Vector3(-0.080, 0.010, -0.116)))
	var aim := (support - arm.position).normalized()
	var upper_length := forearm.position.length()
	var lower_length := palm.length()
	var reach := clampf(arm.position.distance_to(support), 0.06, upper_length + lower_length - 0.001)
	var along := (upper_length * upper_length - lower_length * lower_length + reach * reach) / (2.0 * reach)
	var bend := sqrt(maxf(0.0, upper_length * upper_length - along * along))
	var pole := Vector3(-0.64, -0.77, 0.05)
	var outward := (pole - aim * aim.dot(pole)).normalized()
	var elbow_offset := aim * along + outward * bend
	var upper_turn := Quaternion(forearm.position.normalized(), elbow_offset.normalized())
	var lower_aim := upper_turn.inverse() * (aim * reach - elbow_offset).normalized()
	arm.quaternion = arm.quaternion.slerp(upper_turn, weight)
	forearm.quaternion = forearm.quaternion.slerp(Quaternion(palm.normalized(), lower_aim), weight)
