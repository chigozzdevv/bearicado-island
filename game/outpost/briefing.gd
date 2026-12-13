extends Camera3D
## Prep has its own framing. Movement always hands the view back immediately.

@export var look_point := Vector3(-1.5, 1.4, -3.4)

var _follow: Camera3D
var _overview: Transform3D
var _wide_fov: float
var _handoff: Tween


func _ready() -> void:
	look_at(look_point)
	_overview = global_transform
	_wide_fov = fov


func show_village(follow: Camera3D) -> void:
	_cancel_blend()
	_follow = follow
	if not is_instance_valid(_follow):
		return
	global_transform = _overview
	fov = _wide_fov
	make_current()


func give_control(smooth: bool) -> void:
	if not is_current() or not is_instance_valid(_follow):
		return
	_cancel_blend()
	if not smooth:
		_follow.make_current()
		return
	var start := global_transform
	var lens := fov
	_handoff = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_handoff.tween_method(
		func(weight: float) -> void:
			if is_instance_valid(_follow):
				global_transform = start.interpolate_with(_follow.global_transform, weight)
				fov = lerpf(lens, _follow.fov, weight),
		0.0, 1.0, 0.62,
	)
	_handoff.tween_callback(func() -> void:
		if is_instance_valid(_follow):
			_follow.make_current()
	)


func _cancel_blend() -> void:
	if _handoff != null:
		_handoff.kill()
		_handoff = null
