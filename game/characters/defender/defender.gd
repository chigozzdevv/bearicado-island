extends CharacterBody3D

signal footstep(position_on_ground: Vector3)

const Hands := preload("res://characters/defender/hands.gd")
const SWISH := preload("res://assets/audio/swish.wav")
const WALK_SPEED := 3.55
const RUN_SPEED := 6.65
const ACCELERATION := 22.0
const BRAKING := 43.0
const REVERSAL := 48.0
const TOUCH_DEADZONE := 0.13
const EYE_HEIGHT := 1.65

var active := true
var at_helm := false
var in_night := false
var last_ground := Vector3.INF
var _coast := preload("res://world/footing.gd").new()
var _impulse := Vector3.ZERO
var _side_down := 0
var _last_side := 0
var _tap_window := 0.0
var _sidestep_wait := 0.0
var _lean := 0.0
var aim_scale := 1.0
var focused := false
var _impact_left := 0.0
var _impact_strength := 0.0
var touch_input := Vector2.ZERO
var _yaw := PI
var _pitch := 0.0
var _turning := false
var look_revision := 0
var _yaw_goal := PI
var _pitch_goal := 0.0
var _sensitivity := 1.0
var _eye_height := 0.0
var _speed := 0.0
var water_offset := 0.
var wading := 0.0
var gait := preload("res://characters/defender/gait.gd").new()
var reach := preload("res://characters/defender/reach.gd").new()
var footing := "snow"
var _last_turn := 0.0
var _look_travel := 0.0
var _head := Node3D.new()
var _camera := Camera3D.new()
var _hands := Hands.new()
var _sound := AudioStreamPlayer.new()
var _swing_index := 0
@onready var _gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))


func _ready() -> void:
	add_to_group("island_defenders")
	collision_layer = 2
	collision_mask = 1 | 4 | 8 | _coast.STEP
	floor_snap_length = 0.30
	floor_stop_on_slope = true
	floor_constant_speed = true
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.79
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = capsule.height * 0.5
	add_child(collider)
	_head.name = "Head"
	add_child(_head)
	_camera.name = "DefenderCamera"
	_camera.fov = 58.0
	_camera.near = 0.045
	_camera.far = 170.0
	_camera.current = true
	_head.add_child(_camera)
	_hands.name = "FirstPersonHands"
	_hands.reach = reach
	_camera.add_child(_hands)
	_sound.stream = SWISH
	_sound.volume_db = -5.0
	add_child(_sound)
	set_view(_yaw, _pitch)


func set_at_helm(enabled: bool) -> void:
	at_helm = enabled
	velocity = Vector3.ZERO
	_speed = 0.0
	gait.reset()
	reach.reset()
	_hands.visible = not enabled
	_camera.far = 500.0 if enabled else 170.0

# A second distinct lateral press gives one planted push. Keyboard and stick
# share thresholds, so an analog stick at the edge cannot repeatedly dash.
func _sidestep(target: Vector3, delta: float) -> void:
	_sidestep_wait = maxf(0.0, _sidestep_wait - delta)
	_tap_window = maxf(0.0, _tap_window - delta)
	if not in_night or not active:
		_tap_window = 0.0
		_sidestep_wait = 0.0
		_side_down = 0
		_lean = 0.0
		return
	var right := Basis(Vector3.UP, _yaw).x
	var lateral := target.dot(right)
	if absf(lateral) < WALK_SPEED * 0.25:
		_side_down = 0
	if absf(lateral) < WALK_SPEED * 0.78 or absf(lateral) < target.length() * 0.84:
		return
	var side := int(signf(lateral))
	if _side_down == side: return
	_side_down = side
	if _sidestep_wait > 0.0 or not is_on_floor(): return
	if _tap_window > 0.0 and _last_side == side:
		_impulse = (_impulse + right * side * 5.8).limit_length(6.0)
		_sidestep_wait = 1.15
		_tap_window = 0.0
		_lean = -side * 0.035
	else:
		_last_side = side
		_tap_window = 0.28

# Follow the near side of a post or passer-by when a head-on slide
# stalls. Broad walls, barriers and opponents never steer the keeper.
func _pass_obstacle(target: Vector3) -> Vector3:
	if target.length_squared()<0.12: return target
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var body := collision.get_collider() as PhysicsBody3D
		if not body: continue
		# A rack is a destination until the load is in hand. After a
		# pickup the same stick input should take us around its edge.
		var carrying := body.has_meta(&"rack") and _hands.haul and _hands.haul.item
		var post := body.has_meta(&"upright") or carrying
		if not post and body.name!=&"VillagerBody": continue
		var normal := collision.get_normal()
		normal.y = 0
		normal = normal.normalized()
		if normal.dot(target.normalized()) > -0.68: continue
		var tangent := normal.cross(Vector3.UP)
		var side := tangent.dot(global_position-body.global_position)
		var heading := tangent.dot(target.normalized())
		if post and absf(heading)>.48: continue
		if carrying:
			# Choose the edge ahead of the keeper. Crossing a hard angle
			# threshold while sliding can reverse the chosen side every step.
			if side+heading*1.27<0.: tangent = -tangent
		elif post and absf(side)>.058 and absf(heading)<.14:
			if side<0.: tangent = -tangent
		elif heading<-.001: tangent = -tangent
		# Keep the check above uneven snow to avoid treating a gentle
		# uphill tangent as another obstruction.
		var probe := global_transform.translated(Vector3.UP*.039)
		if test_move(probe,tangent*.09):
			tangent = -tangent
			if test_move(probe,tangent*.09): return target
		return (target*0.4+tangent*target.length()*0.77).limit_length(target.length())
	return target

func _physics_process(delta: float) -> void:
	if at_helm: return
	var target := _pass_obstacle(reach.advance(self,_movement_target(),delta))
	var planar := Vector3(velocity.x, 0.0, velocity.z) - _impulse
	_sidestep(Vector3.ZERO if reach.weight>0 else target, delta)
	var rate := 47.0 if in_night else BRAKING
	if not target.is_zero_approx():
		rate = REVERSAL if planar.dot(target) < 0.0 else (37.0 if in_night else ACCELERATION)
	if footing == "ice":
		rate *= 0.52 if target.is_zero_approx() else 0.72
	planar = planar.move_toward(target, rate * delta) if active else Vector3.ZERO
	_impulse = _impulse.move_toward(Vector3.ZERO, 15.0 * delta) if active else Vector3.ZERO
	planar += _impulse
	if delta>0. and global_position.distance_squared_to(_coast.CENTER)>=_coast.INNER:
		planar = _coast.step(self,planar*delta)/delta
	velocity = Vector3(planar.x, 0.0 if is_on_floor() else velocity.y - _gravity * delta, planar.z)
	# A sharp corner can consume all six slides in floor recovery.
	# Keep the capsule solid but tighten the contact tolerance for one sweep.
	var margin := safe_margin
	if is_on_floor() and get_slide_collision_count()==max_slides and _speed<.08 and target.length_squared()>.45:
		safe_margin = margin*.15
	move_and_slide()
	if safe_margin != margin: safe_margin = margin
	footing = _surface_under_boot()
	if is_on_floor() and footing!="boards" and global_position.y>-.14 and global_position.y<.46:
		last_ground = global_position
	_speed = (get_real_velocity() * Vector3(1.0, 0.0, 1.0)).length()
	if not active:
		gait.reset()
		return
	var heading := Basis(Vector3.UP, _yaw)
	if gait.advance(delta,heading.inverse()*get_real_velocity(),is_on_floor(),footing,not target.is_zero_approx()):
		var plant := Vector3(0.108*gait.side,0,-0.064)
		footstep.emit(global_position + heading*plant)

func hold_point(point: Vector3, mode: String = "grip", focus := true) -> bool:
	return reach.request(self,point,mode,focus)

func _surface_under_boot() -> String:
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		if contact.get_normal().y > 0.65 and contact.get_collider() is Node:
			var surface: Node = contact.get_collider()
			if surface.has_meta("footing"): return str(surface.get_meta("footing"))
	var at := global_position
	# Floor snapping can hold the capsule to a deck without a new slide hit.
	if is_on_floor() and (absf(at.x)>10.0 or at.y>0.04):
		var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.09,at-Vector3.UP*0.2,1|4)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.collider.has_meta("footing"):
			return str(hit.collider.get_meta("footing"))
	if is_on_floor() and absf(at.z)<22.0 and absf(at.x-17.72-sin(at.z*0.2)*0.54)<3.35:
		return "ice"
	return "snow"


func _process(delta: float) -> void:
	_impact_left = maxf(0.0,_impact_left-delta)
	aim_scale = move_toward(aim_scale,.62 if focused else 1.,delta*5.7)
	var turn := wrapf(_yaw_goal - _yaw, -PI, PI)
	var ease := 1.0 - exp(-30.0 * delta)
	var swivel := turn * ease
	if _turning:
		swivel = clampf(swivel,-delta*5.4,delta*5.4)
		if absf(turn) < 0.03: _turning = false
	_yaw = wrapf(_yaw + swivel, -PI, PI)
	_pitch = lerpf(_pitch, _pitch_goal, ease)
	var rate := (swivel + _look_travel) / maxf(delta, 0.001)
	_look_travel = 0.0
	_last_turn = lerpf(_last_turn, clampf(rate,-6.0,6.0), 1.0 - exp(-17.0 * delta))
	_hands.set_motion(gait, _last_turn)
	var ground := global_position.y
	if absf(_eye_height - ground) > 0.38:
		_eye_height = ground
	else:
		_eye_height = lerpf(_eye_height, ground, 1.0 - exp(-18.0 * delta))
	_apply_view()


func _movement_target() -> Vector3:
	if not active:
		return Vector3.ZERO
	var stick := touch_input.limit_length()
	var speed := WALK_SPEED
	if not stick.is_zero_approx():
		var reach := stick.length()
		if reach <= TOUCH_DEADZONE:
			return Vector3.ZERO
		speed = inverse_lerp(TOUCH_DEADZONE, 1.0, reach) * lerpf(WALK_SPEED, RUN_SPEED, smoothstep(0.78, 1.0, reach))
		stick /= reach
	else:
		stick.x = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		stick.y = float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
		stick = stick.limit_length()
		speed = RUN_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED
	if not in_night and _hands.haul and _hands.haul.ready(): speed = minf(speed,3.54)
	return Basis(Vector3.UP, _yaw) * Vector3(stick.x, 0.0, stick.y) * speed * (1.-.49*wading)


func set_sensitivity(multiplier: float) -> void:
	_sensitivity = clampf(multiplier, 0.4, 2.0)


func look_delta(amount: Vector2, touch: bool = false) -> void:
	if not active:
		return
	var scale_by := (0.0046 * aim_scale if touch else 0.0025) * _sensitivity
	if _turning:
		_yaw_goal = _yaw
		_pitch_goal = _pitch
		_turning = false
	if amount.length_squared() > 0.25: look_revision += 1
	reach.look_input(amount*scale_by)
	_yaw_goal = wrapf(_yaw_goal - amount.x * scale_by, -PI, PI)
	_pitch_goal = clampf(_pitch_goal - amount.y * scale_by, -1.36, 1.31)
	# Input and a tap can arrive before the next rendered frame. Only the arms lag.
	_look_travel += angle_difference(_yaw, _yaw_goal)
	_yaw = _yaw_goal
	_pitch = _pitch_goal
	_apply_view()


func turn_toward(yaw_radians: float, pitch_radians: float) -> void:
	set_view(yaw_radians,pitch_radians,false)
	_turning = true


func set_view(yaw_radians: float, pitch_radians: float = 0.0, snap: bool = true) -> void:
	_turning = false
	_yaw_goal = wrapf(yaw_radians, -PI, PI)
	_pitch_goal = clampf(pitch_radians, -1.36, 1.31)
	if snap:
		_look_travel = 0.0
		_yaw = _yaw_goal
		_pitch = _pitch_goal
		_eye_height = global_position.y
		_apply_view()


func _apply_view() -> void:
	_head.position = Basis(Vector3.UP,_yaw)*gait.offset + reach.lean
	_head.position.y += EYE_HEIGHT - water_offset + clampf(_eye_height - global_position.y, -0.15, 0.15)
	_head.rotation.y = _yaw
	var envelope := _impact_left/.16
	_camera.rotation.x = _pitch - sin(envelope*PI)*_impact_strength*envelope
	var transfer := clampf((1.15 - _sidestep_wait) / 0.36, 0.0, 1.0)
	_camera.rotation.z = gait.roll + sin(envelope*TAU)*_impact_strength*.17*envelope + _lean * sin(PI * transfer)


func view_camera() -> Camera3D:
	return _camera


func shove(impulse: Vector3) -> void:
	if active and in_night:
		velocity -= _impulse
		_impulse = (_impulse + impulse).limit_length(6.0)
		velocity += _impulse


func night_weapon(enabled: bool, rifle: bool, animate_switch := false) -> void:
	if in_night != enabled:
		reach.reset()
		gait.reset()
	in_night = enabled
	if not enabled:
		_impulse = Vector3.ZERO
	aim_scale = 1.0
	focused = false
	_hands.night_weapon(enabled,rifle,animate_switch)

func impact(strength: float) -> void:
	_impact_left = .16
	_impact_strength = strength

func set_alert(value: bool) -> void:
	_hands.set_alert(value)


func set_finish(id: String) -> void:
	_hands.set_finish(id)


func set_powered(value: bool) -> void:
	_hands.set_powered(value)


func set_carrying_lens(value: bool) -> void:
	_hands.set_carrying_lens(value)

func set_field_kit(kind: String) -> void:
	_hands.set_field_kit(kind)


func confirm_sword_contact() -> void:
	_hands.confirm_contact()


func swing_sword(powered: bool = false) -> void:
	_hands.swing(powered)
	_sound.pitch_scale = [0.96, 1.04, 1.0][_swing_index % 3] + (0.09 if powered else 0.0)
	_swing_index += 1
	if DisplayServer.get_name() != "headless":
		_sound.play()


func react() -> void:
	_hands.react()
