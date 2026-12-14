extends Node3D
## Articulated, meter-scale frontier villagers. Feet sit on the origin and
## -Z is the direction of travel. The game sets motion and costume role.

const Cast := preload("res://characters/visuals/cast.gd")
const Sculpture = preload("res://characters/visuals/mesh.gd")
const Workwear := preload("res://characters/visuals/workwear.gd")
const Wear := preload("res://characters/visuals/winter_wear.gd")
const FACES := {
	"defender": preload("res://characters/faces/defender.glb"),
	"wall": preload("res://characters/faces/keeper.glb"),
	"traps": preload("res://characters/faces/scout.glb"),
	"runner": preload("res://characters/faces/runner.glb"),
}
const Stride = preload("res://characters/visuals/stride.gd")
const BOOT_SHADOW = preload("res://characters/visuals/contact.gdshader")
const THIGH := 0.426
const SHIN := 0.424
const SOLE_HEIGHT := 0.050
const WRIST := Vector3(0,-.254,-.01)
const WORK_DURATION := 0.61
const SOOT := Color("222b34")
const LEATHER := Color("483628")
const EDGE := Color("866145")
const IRON := Color("4e5a60")
const BRASS := Color("b58b4e")
const LINEN := Color("c0b097")

@export var role := "defender"
@export var identity := ""
const Duties := preload("res://characters/visuals/duties.gd")
var _duty := Duties.new()
const Recovery := preload("res://characters/visuals/recovery.gd")
var recovery: Recovery
const Patrol := preload("res://characters/visuals/patrol.gd")
var patrol: Patrol
var patient: Node3D
var rail_weight := 1.
var rail_load: Node3D
var rail_grips := PackedVector3Array()
var _helping := 0.0
const Motion := preload("res://characters/visuals/motion.gd")
var _motion := Motion.new()
var passing := preload("res://characters/visuals/passing.gd").new()
var alarm := preload("res://characters/visuals/alarm.gd").new()

func watch_pack(at:Vector3, close:bool) -> void:
	alarm.where=at
	alarm.close=close

var _look: Array = []
const Distance := preload("res://characters/visuals/distance.gd")
var _distance: Distance
var _face_key := ""
var _portrait: Array = []
var _tempo := 2.2
var _strain := 0.0
var _focus := Vector2.ZERO
var _cornea: ShaderMaterial
var _eye_glance := Vector2.ZERO
var _notice := 0.0
var _eye_glance_timer := .0
var _eye_glance_number := 0
var _eyes: MeshInstance3D
var _backpack: Node3D
var _tin: Node3D
const Stocking := preload("res://characters/visuals/stocking.gd")
var stocking: Stocking
var _skin: ShaderMaterial

var _body: Node3D
var _head: Node3D
var _face: MeshInstance3D
var _blink_index := -1
var _blink_in := 1.4
var _blink_step := 0
var _gaze_phase := 0.0
var _watcher: Node3D
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _thigh_fabric: Array[ShaderMaterial] = []
var _coat_inverse := Transform3D.IDENTITY
var _body_fabric: ShaderMaterial
var _hem_drive := Vector2.ZERO
var _hair: ShaderMaterial
var _hang := Vector3.ZERO
var _hem_pitch := 0.0
var _knees: Array[Node3D] = []
var _boots: Array[Node3D] = []
var _stride_ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _stride_roll: Array[float] = [0.0, 0.0]
var _braking := 0.0
var _stop_weight := 0.0
var _recover_foot := 0
var _last_speed := 0.0
var _gait_speed := 0.0
var _stop_ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _stop_roll := Vector2.ZERO
var _footfalls: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _scarf: Array[Node3D] = []
var _lantern: Node3D
var _contacts: MultiMesh
var _speed := 0.0
var _pace := 0.0
var _cycle := 0.10
var _support := Stride.new()
var _grade: Stride.Grade
var _work_left := 0.0
var _previous_heading := 0.0
var _turn := 0.0
var _clock := 0.0
var _pose := "idle"
var _weight := 0.0
var _effort := 0.0
const FacialMotion := preload("res://characters/visuals/expression.gd")
var _mist: CPUParticles3D
var _exhale := 0.0
var _talking := 0.0
var _since_breath := 2.
var _parted := 0.
var _kneel := 0.0
var _offer := 0.
var _assisted := false
var _load := 0.0
var _limp := 0.0
var _brows: Node3D

func _ready() -> void:
	if role in ["trap", "river"]:
		role = "traps"
	elif role == "gate":
		role = "wall"
	var sculpt := Sculpture.new(true, role + "/" + identity)
	var coat := Color("975340")
	var patch := Color("633323")
	var cloth := Color("c29243")
	match role:
		"line_tender":
			coat = Color("805247")
			patch = Color("493c39")
			cloth = Color("777651")
		"wall":
			coat = Color("374c5f")
			patch = Color("304156")
			cloth = Color("b85334")
		"runner":
			coat = Color("315957")
			patch = Color("1a3136")
			cloth = Color("d7a955")
		"traps":
			coat = Color("777c4e")
			patch = Color("3d4e3f")
			cloth = Color("bf6a45")
	_look = Duties.IDENTITIES.get(identity,[])
	_portrait = Cast.PEOPLE.get(identity,[])
	if not _portrait.is_empty(): _tempo = _portrait[7]
	_face_key = role
	if not _look.is_empty():
		_face_key = _look[0]
		coat = Color(_look[1])
		patch = Color(_look[2])
		cloth = Color(_look[3])
		scale *= float(_look[4])
	_body = Sculpture.joint(self, Vector3(0.0, 0.934, 0.0), "Chest")
	_coat_meshes(sculpt, coat, patch, cloth)
	if role in ["runner","wall","traps"]:
		Wear.parka(sculpt,_body,role,coat,patch,cloth,Workwear.pattern(identity,role))
		if role!="wall": _body.scale = Vector3(0.91,0.976,0.975)
	if not _look.is_empty():
		_body.scale.x *= float(_look[5])
	_duty.attach(_body)
	_head_meshes(sculpt, cloth)
	for side: float in [-1.0, 1.0]:
		_arm_meshes(sculpt, side, coat, patch)
		_leg_meshes(sculpt, side)
	match role:
		"defender":
			_make_scarf(sculpt, cloth)
			_make_lantern(sculpt)
		"line_tender":
			_make_scarf(sculpt, cloth)
			# The keeper's weathered life vest and stitched service patch.
			for side: float in [-1,1]:
				sculpt.oval(_body,Vector3(side*0.105,0.36,-0.135),Vector3(0.084,0.23,0.048),Color("#9d694a"),Vector3(0,0,side*0.14),Sculpture.Surface.WOOL)
				sculpt.box(_body,Vector3(side*0.113,0.365,-0.166),Vector3(0.030,0.052,0.007),Color("#c6b98a"))
			sculpt.box(_body,Vector3(0.10,0.24,-0.174),Vector3(0.063,0.032,0.007),Color("#483f32"))
		"wall":
			_make_carpenter_tools(sculpt)
		"runner":
			_make_pack(sculpt)
		"traps":
			_make_field_glasses(sculpt)
	sculpt.bake(self)
	var overcoat: ShaderMaterial = _body.get_node("Mesh").get_active_material(0)
	overcoat.set_shader_parameter("winter_finish", true)
	var plaits := _head.get_node_or_null("Plaits/Mesh") as MeshInstance3D
	if plaits:
		_hair = overcoat.duplicate()
		_hair.set_shader_parameter("plaits",true)
		plaits.material_override = _hair
	_body_fabric = overcoat.duplicate()
	_body_fabric.set_shader_parameter("loose_hem",true)
	_body.get_node("Mesh").material_override = _body_fabric
	for leg in _legs:
		var cover: ShaderMaterial = overcoat.duplicate()
		cover.set_shader_parameter("inside_coat", true)
		cover.set_shader_parameter("knee_y", -THIGH)
		cover.set_shader_parameter("knee_angle", 0.0)
		# The cuff swings outside the rest mesh when the knee folds.
		leg.get_node("Mesh").extra_cull_margin = 0.32
		cover.set_shader_parameter("coat_scale_squared", _body.scale * _body.scale)
		cover.set_shader_parameter("hem_height", -0.177 if role == "wall" else -0.235)
		cover.set_shader_parameter("thigh_to_coat", _body.transform.affine_inverse() * leg.transform)
		leg.get_node("Mesh").material_override = cover
		_thigh_fabric.append(cover)
	_make_boot_contact()
	_previous_heading = global_rotation.y
	if OS.has_feature("mobile") and role in ["runner","wall","traps"]:
		var style: String = _look[8] if not _look.is_empty() else {"wall":"beard","runner":"hood","traps":"plaits"}[role]
		var skin := Color(Cast.REFERENCE[_face_key])
		if not _portrait.is_empty(): skin *= Color(_portrait[1])
		_distance = Distance.new()
		_distance.dress(self,coat,patch,cloth,skin,style)
	if _skin:
		if DisplayServer.get_name() != "headless": _mist = FacialMotion.breath(_head)
		_exhale = 0.55 + _gaze_phase * 0.24
		_brows = _head.find_child("Brows",true,false) as Node3D

func balance_on_raft(list_angle: float, pull: float, hold: Vector3) -> void:
	_duty.anchor = hold
	_duty.list = list_angle
	_duty.stamp = pull

func cargo_socket() -> Node3D:
	return _duty.cargo

func offer_wrist(needed: bool) -> void:
	# Solve the offered arm before the keeper's glove is placed this frame.
	process_priority = -1
	_assisted = needed

func follow_ground(enabled: bool) -> void:
	if enabled and not _grade: _grade = Stride.Grade.new()
	elif not enabled: _grade = null

func set_motion(speed: float) -> void:
	_speed = maxf(0.0, speed)

func set_pose(pose: String, weight: float = 1.0) -> void:
	_pose = pose
	_weight = clampf(weight, 0.0, 1.0)
	if role == "defender" and pose in ["work", "brace", "interact", "trap"]:
		_work_left = WORK_DURATION

# Land the airborne foot first, then take a shorter balancing step. The
# navigation root can stop in one tick, but neither shoe should snap to idle.
func _brake(delta: float) -> void:
	if _speed < .04 and _last_speed >= .04 and _pace > .08:
		_recover_foot = int(_stride_ankles[1].y > _stride_ankles[0].y)
		_braking = .34
		_stop_weight = smoothstep(.18,2.4,_gait_speed)
		for i in 2:
			_stop_ankles[i] = _stride_ankles[i]
			_stop_roll[i] = _stride_roll[i]
			if _grade:
				_stop_ankles[i].y -= _grade.height[i]
				_stop_roll[i] -= _grade.angle[i]
	_last_speed = _speed
	_gait_speed = move_toward(_gait_speed, _speed, delta * (24.0 if _speed > _gait_speed else 14.0))
	if _braking > 0.0:
		_braking = maxf(0.0, _braking - delta * (3.0 if _speed >= .04 else 1.0))

# Solve both contacts before moving the pelvis. A boot in front or behind
# the body limits the hip height without stretching the other leg.
func _ground_stride(hip: float, sway: float, stride: float, stance: float, run: float, delta: float) -> float:
	if _grade: hip += (_grade.height[0]+_grade.height[1])*.5
	var pace := _pace * (1.0 - _kneel)
	var sprint := smoothstep(3.40, 6.65, _gait_speed)
	for i in 2:
		var phase := fposmod(_cycle + i * .5, 1.0)
		var side := -1.0 if i == 0 else 1.0
		var foot := Vector3.ZERO
		if pace > .001 and run < 1.0:
			foot.x = Stride.foot(phase, stance, stride * stance * .5, 0.0).x
			foot.y = .056 * _motion.boot(phase, stance, _duty.grip)
			var release := smoothstep(stance*.74, stance, phase) * (1.0 - smoothstep(stance, stance+.19, phase))
			var strike := 1.0 - smoothstep(0, .10, minf(phase, 1.0-phase))
			foot.z = -.215*release + .108*strike
		if run > 0.0:
			foot = foot.lerp(Stride.running_foot(phase, stance, stride, sprint), run)
		var forward := foot.x * pace
		var lift := foot.y * pace * (1.0 - .24*_duty.grip)
		if i == 1:
			lift *= 1.0 - .68 * _limp
		var lead := (.08 if i == 0 else -.09) * _effort
		lead += (.35 if i == 0 else -.34) * _kneel
		var roll := foot.z * pace
		# The injured villager rests on one knee with the rear toe on
		# the ground. Pitching the boot already lifts the heel.
		if i == 1: roll -= 1.09 * _kneel
		# Land closer to the centre line, clearing the support leg on recovery.
		var width := .105 + run * (.046 * smoothstep(.0, .105, lift) - .027)
		var aim := Vector3(side*width, 0.0, .009-forward-lead)
		var ankle := _support.ankle(self, i, aim, phase, stance, pace)
		# An accelerating body can pass a planted boot ahead of the clip.
		# Peel the heel off as the hip passes it, keeping the toe fixed.
		if run > 0.0 and run < 1.0:
			var transition := 4.0 * run * (1.0 - run)
			var peel := -.59 * smoothstep(.175, .475, ankle.z)
			roll = lerpf(roll, minf(roll, peel), transition)
		var pivot := -.203 if roll < 0.0 else .096
		ankle.y = SOLE_HEIGHT * cos(roll) + pivot * sin(roll) + lift
		ankle.z += (pivot * (1.0 - cos(roll)) + SOLE_HEIGHT * sin(roll)) * (1.0 - _kneel)
		if _braking > 0.0:
			var first := i == _recover_foot
			var settle := smoothstep(.34 if first else .17, .14 if first else .0, _braking)
			var goal := ankle
			if _speed < .04 and _kneel < .001:
				goal = Vector3(side*.105, SOLE_HEIGHT, .009-lead)
				roll = 0.0
			roll = lerpf(_stop_roll[i],roll,settle)
			ankle = _stop_ankles[i].lerp(goal,settle)
			var clearance := minf(.035,absf(_stop_ankles[i].z-goal.z)*.18)
			ankle.y += clearance * 4.0*settle*(1.0-settle)
		if _grade:
			_grade.adapt(self,i,ankle,delta)
			ankle.y += _grade.height[i]
			roll += _grade.angle[i]
		_stride_ankles[i] = ankle
		_stride_roll[i] = roll
		_legs[i].position = Vector3(side*.099+sway, 0, .009-.077*forward)
		var d := ankle - _legs[i].position
		var reach := THIGH+SHIN-.006
		var limit := ankle.y + sqrt(maxf(0.,reach*reach-d.x*d.x-d.z*d.z))
		var margin := maxf(0.,.012 - absf(limit-hip))
		hip = minf(limit,hip) - margin*margin/.048
	return hip

var _pose_time := 0.0

func _process(delta: float) -> void:
	if role != "defender":
		if not is_visible_in_tree(): return
		var mode: int = get_viewport().get_meta(&"graphics_mode",2)
		var camera := get_viewport().get_camera_3d()
		if mode >= 2 and _distance: _distance.select(0,mode)
		if camera and mode < 2:
			_pose_time += delta
			var distance := camera.global_position.distance_squared_to(global_position)
			var far := distance > 144.0
			var visible_here := camera.is_position_in_frustum(global_position + Vector3.UP)
			var period := 0.125 if not visible_here else (0.065 if far and not rail_load else 0.0)
			if _pose_time < period: return
			delta = _pose_time
			_pose_time = 0.0
			if _distance: _distance.select(0. if rail_load else distance,mode)
	_clock += delta
	alarm.step(self,delta)
	_duty.advance(_pose,_weight,delta)
	if recovery: recovery.advance(delta, maxf(alarm.bend,alarm.flinch))
	if patrol: patrol.advance(self,delta,maxf(alarm.bend,alarm.flinch))
	if stocking: stocking.advance(delta)
	_work_left = maxf(0.0, _work_left - delta)
	var blend := 1.0 - exp(-delta * 12.0)
	_motion.lower(_pose in ["injured","stranded","tend"],delta)
	_helping = move_toward(_helping, float(_pose=="tend"), delta*1.35)
	_kneel = _motion.kneel
	_offer = move_toward(_offer,float(_assisted),delta*3.4)
	_limp = lerpf(_limp, float(_pose=="limp"), blend)
	_talking = lerpf(_talking, float(_pose=="brief"), blend)
	_brake(delta)
	_pace = lerpf(_pace, smoothstep(0.04, 0.42, _speed), blend)
	_update_breath(delta)
	# Both legs share a cycle. Let a faster runner cover more ground with
	# each push, keeping step frequency within a human range.
	var drive := 1.0 if _pace > .999 and _limp < .001 else _pace * (1.0 - _limp)
	var run := smoothstep(2.05, 3.36, _gait_speed) * drive
	var walk := lerpf(.56, 1.21, smoothstep(.18, 1.64, _gait_speed))
	var cadence := clampf(147.0 + 10.5*_gait_speed, 172.0, 222.0)
	var running_stride := 120.0*_gait_speed/cadence
	# The feet lengthen their step before the upper body settles into a run.
	var cycle_length := lerpf(walk, running_stride, smoothstep(2.05, 2.85, _gait_speed) * drive)
	var ground_travel := lerpf(.76, .815, smoothstep(3.1, 6.65, _gait_speed))
	var stance := lerpf(walk*.57, ground_travel, run) / cycle_length
	var stride_length := cycle_length * (1.0-.11*_limp-.08*_duty.grip)
	var travel := _support.travelled(self,_speed*delta)
	_cycle = fposmod(_cycle + travel / stride_length, 1.0)

	var heading := global_rotation.y
	var turn_rate := wrapf(heading - _previous_heading, -PI, PI) / maxf(delta, 0.001)
	_previous_heading = heading
	_turn = lerpf(_turn, clampf(turn_rate / 7.0, -1.0, 1.0), blend)
	var target_effort := _weight if _pose in ["work", "brace", "interact", "trap"] else 0.0
	if role == "defender":
		var elapsed := WORK_DURATION - _work_left
		target_effort *= smoothstep(0.0, 0.13, elapsed) * smoothstep(0.0, 0.31, _work_left)
	target_effort *= 1.0 - _pace * 0.8
	_effort = lerpf(_effort, target_effort, 1.0 - exp(-delta * 19.0))

	if _pace > .001: _motion.step(_cycle,_gait_speed*(1.0-_limp),_duty.grip)
	var wave := sin(_cycle * TAU + 0.10)
	var breathing := 0.006 * sin(_clock * _tempo + _gaze_phase) * (1.0 - _pace)
	var mass_shift := _motion.transfer.x * _pace
	var relaxed := (1.0-_pace)*(1.0-_effort)*(1.0-_kneel)
	mass_shift += 0.013*relaxed*sin(_clock*0.91+_gaze_phase)
	var rise := _motion.transfer.y * _pace
	var hip_height := lerpf(.888, lerpf(.869, .834, run), _pace) + rise - .032*_effort
	# Sink slightly when switching from double support to flight.
	hip_height -= .11*run*(1.0-run)
	hip_height -= .008*_duty.grip + .028*_duty.blow*_duty.labour
	hip_height -= .037*_limp*maxf(0.0,wave)
	if _braking > 0.0:
		_motion.settle(1.0-_braking/.34,_recover_foot,_stop_weight*(1.0-_kneel))
		hip_height += _motion.brake_offset.y
		mass_shift += _motion.brake_offset.x
	mass_shift += 0.028*_limp + 0.012*sin(_clock*1.16)*_talking
	hip_height-=0.119*alarm.bend*(1.0-_kneel)
	if recovery: hip_height -= .114*recovery.breath
	mass_shift+=0.046*alarm._side*alarm.bend
	# A toe release can lift the reach limit several centimetres at once.
	if run > .001:
		hip_height = minf(hip_height, _legs[0].position.y + 1.04*delta)
	hip_height = _ground_stride(lerpf(hip_height,.500,_kneel), mass_shift, stride_length, stance, run, delta)
	_body.position = Vector3(mass_shift, hip_height + 0.06 + breathing, 0.015 - 0.045 * _effort)
	var torso := Vector3.ZERO
	torso.x = _motion.rotation.x*_pace - 0.23*_effort - _motion.catch.y
	torso.x -= 0.29*_kneel + 0.15*_limp + .08*run*smoothstep(3.4, 6.6, _gait_speed)
	torso.x += 0.067*_duty.grip*(1.0-_pace) - (0.094 - .045*run)*_duty.escape
	torso.x += _duty.labour*(0.12 + 0.099*_duty.raised - 0.032*_duty.blow)
	torso.x -= _duty.list + 0.094*_duty.stamp
	torso.y = _motion.rotation.y*_pace + 0.11 * _turn
	torso.z = _motion.rotation.z*_pace - 0.4*mass_shift + 0.105*_turn*_pace
	torso.y += _duty.labour*(0.12*_duty.blow - 0.16*_duty.raised)
	torso.y += 0.093*sin(_clock*1.75+_gaze_phase)*_talking
	# Attention reaches the ribcage after the neck. Keep hands anchored on duty.
	var still := relaxed*(1.-_duty.grip)*(1.-_duty.labour)*(1.-_duty.escape)
	torso.y += .23*_head.rotation.y*_notice*still
	if rail_load: torso.x -= .081+.023*cos(_cycle*TAU*2.)*_pace
	torso.x -= 0.24*alarm.flinch
	torso.x -= _helping*(.04+.03*sin(_clock*4.2))
	torso.y += alarm.turn*alarm.focus*0.29
	torso.z -= alarm._side*alarm.bend*0.14
	torso.z -= 0.098*_limp + 0.09*_kneel
	if _braking > 0.0: torso += _motion.brake_angle
	if recovery: torso += recovery.torso()
	if patrol: torso += patrol.torso()
	if stocking: torso += stocking.torso()
	_body.rotation = torso
	_drape(delta)
	_update_face(delta, run, stocking.glance() if stocking else Vector2.ZERO)
	if _pose == "stranded":
		_duty.rail = _coat_inverse*_duty.anchor
	if _backpack:
		_backpack.rotation.x = -0.018 - 0.058 * _pace * absf(wave)
		_backpack.position.y = 0.354+0.009*_pace*absf(wave)
	for i in range(_legs.size()):
		_legs[i].position.y = hip_height
		var offset := _stride_ankles[i] - _legs[i].position
		var down := Vector2(offset.x,offset.y).length()
		var angles := Stride.joint_angles(-offset.z,down,THIGH,SHIN)
		_legs[i].basis = Basis(Vector3.BACK,atan2(offset.x,-offset.y))*Basis(Vector3.RIGHT,angles.x)
		_knees[i].rotation.x = angles.y
		_fit_trousers(i)
		_boots[i].basis = (_legs[i].basis*_knees[i].basis).inverse()*Basis(Vector3.RIGHT,_stride_roll[i])
		var swing := _motion.arm(i) if _pace > .001 else Vector4.ZERO
		var upper := Vector3.ZERO
		var forearm := Vector3.ZERO
		upper.x = swing.x*_pace + _motion.catch.z*(0.76 if i == 0 else 0.24) + _effort * (1.24 if i == 0 else 1.09)
		var side := -1.0 if i == 0 else 1.0
		upper.z = lerpf(side*.076,swing.z,_pace) - side*.19*_effort
		upper.y = swing.y*_pace
		forearm.x = lerpf(0.13,swing.w,_pace) + _effort * 0.24 - 0.17*_motion.catch.z
		if _braking > 0.0: forearm.x += _motion.brake_elbows[i]
		var bias := sin(_clock*1.13+_gaze_phase+i*1.27)
		if not _portrait.is_empty():
			var ease := still*smoothstep(.28,.91,sin(_clock*.84+_gaze_phase+i*PI))
			forearm.x += ease*.49
			upper.x -= ease*.08
			upper.y += ease*(.19 if i==1 else -.19)
		forearm.x += relaxed*(0.181+0.076*bias)
		upper.x -= relaxed*(0.08+0.047*bias)
		if i == 0:
			var wave_hand := _kneel * (0.53 + 0.47*sin(_clock*3.6)) if _pose == "stranded" else 0.0
			upper.x += 0.7*_kneel + _limp*0.52 + wave_hand*1.48 + _talking*(0.21+0.15*sin(_clock*3.6))
			upper.z -= wave_hand*0.37
			forearm.x += 0.55*_kneel+0.75*_limp+0.59*_talking
		else:
			upper.x += 0.39*_kneel + 0.21*_limp
			forearm.x += 0.63*_kneel + _talking*(0.29+0.21*cos(_clock*3.1))
		_arms[i].rotation = upper
		_elbows[i].rotation = forearm
		_duty.place(_arms[i],_elbows[i],i,_kneel,_pose=="stranded",_clock)
		if _helping>0.0 and is_instance_valid(patient):
			_tend(i)
		if recovery: recovery.place(_arms[i],_elbows[i],i)
		if patrol: patrol.place(self,i)
		if _offer>0. and i==0:
			var offered := Vector3(-.136,.334+.142*_kneel,-.488)
			Duties.reach(_arms[i],_elbows[i],offered,-1.,_offer)
		alarm.shield(_arms[i],_elbows[i],i,patrol.shield if patrol and i==1 else 1.)
		if rail_load:
			var grip := _body.to_local(rail_load.to_global(rail_grips[i]))
			Duties.reach(_arms[i],_elbows[i],grip,-1. if i==0 else 1.,rail_weight)
		_update_boot_contact(i,_grade.height[i] if _grade else 0.)
	if patrol: patrol.hang(self,delta)
	if _tin and _tin.visible:
		_steady_tin(run)
		if stocking: stocking.place(self,_tin)
	_clear_knees(run)
	if _distance: _distance.follow(self)
	if _lantern:
		_lantern.rotation.x = -0.18 * sin(_cycle * TAU - 0.46) * _pace - 0.23 * run + 0.038 * sin(_clock * 3.2)
		_lantern.rotation.z = -0.16 * _turn + mass_shift * 3.0
	for i in range(_scarf.size()):
		var wind := sin(_clock * (3.0 + run) - float(i) * 0.92)
		_scarf[i].rotation.x = -0.13 - (0.39 + 0.10 * float(i)) * _pace - 0.35 * run + wind * (0.10 + 0.10 * run)
		_scarf[i].rotation.z = 0.15 * wind + 0.32 * _turn

# Steady the shoulder while checking the injured arm.
func _tend(i: int) -> void:
	var nearest := 1 if patient.to_local(global_position).x > 0 else 0
	var high := i == nearest
	var bone: Node3D = patient._arms[nearest] if high else patient._elbows[nearest]
	var side := 1.0 if nearest == 1 else -1.0
	var grip := Vector3(side*.07,.04,-.03) if high else Vector3(side*.053,-.12+.05*sin(_clock*3.1),-.02)
	var goal := bone.to_global(grip)
	Duties.reach(_arms[i],_elbows[i],_body.to_local(goal),-1.0 if i==0 else 1.0,_helping)

func _fit_trousers(i: int) -> void:
	var cloth := _thigh_fabric[i]
	cloth.set_shader_parameter("thigh_to_coat", _coat_inverse * _legs[i].transform)
	cloth.set_shader_parameter("knee_angle", _knees[i].rotation.x)

# Both sides of the coat follow the actual thigh angles. Move the hem
# out of the way before fitting the lining, even on a short turning step.
func _clear_knees(run: float) -> void:
	var loading := maxf(run,_kneel)
	if loading <= .001 and _hem_drive == Vector2.ZERO:
		return
	var drive := Vector2.ZERO
	for i in 2:
		var axis := _legs[i].basis.y
		var lift := atan2(axis.z,axis.y)
		drive[i] = .56*smoothstep(.19,1.12,lift)*loading + .36*smoothstep(1.,1.49,lift)*_kneel
	_hem_drive = drive if loading > .001 else Vector2.ZERO
	_body_fabric.set_shader_parameter("hem_drive", _hem_drive)
	for fabric in _thigh_fabric:
		fabric.set_shader_parameter("hem_drive", _hem_drive)

# The belt follows the chest. The heavier hem follows gravity with a delay.
func _drape(delta: float) -> void:
	_coat_inverse = _body.transform.affine_inverse()
	var bend := clampf(-0.77*_body.rotation.x+0.052*_pace+0.13*_kneel,-0.04,0.43)
	_hem_pitch = lerpf(_hem_pitch,bend,1.0-exp(-delta*11.0))
	_body_fabric.set_shader_parameter("hem_pitch",_hem_pitch)
	for fabric in _thigh_fabric:
		fabric.set_shader_parameter("hem_pitch",_hem_pitch)

func _update_breath(delta: float) -> void:
	if _skin and not (_distance and _distance.active):
		_since_breath += delta
		_exhale -= delta
		if _exhale <= 0.0:
			_since_breath = 0.
			if _mist: _mist.restart()
			_exhale = 3.4 + 0.34*sin(_clock + _gaze_phase) - 1.28*_pace - 0.62*_talking

func _make_boot_contact() -> void:
	var decal := PlaneMesh.new()
	decal.size = Vector2(.44, .54)
	var soft := ShaderMaterial.new()
	soft.shader = BOOT_SHADOW
	decal.material = soft
	_contacts = MultiMesh.new()
	_contacts.transform_format = MultiMesh.TRANSFORM_3D
	_contacts.use_colors = true
	_contacts.mesh = decal
	_contacts.instance_count = _boots.size()+2
	_contacts.visible_instance_count = _boots.size()
	var shadows := MultiMeshInstance3D.new()
	shadows.name = "BootContact"
	shadows.multimesh = _contacts
	shadows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadows)


func _update_boot_contact(index: int, surface := 0.0) -> void:
	var shin := _legs[index].transform*_knees[index].transform
	var boot := shin*_boots[index].transform
	var centre := boot*Vector3(0.,-SOLE_HEIGHT,-.049)
	var toe := boot*Vector3(0.,-SOLE_HEIGHT,-.203)
	var heel := boot*Vector3(0.,-SOLE_HEIGHT,.096)
	var edge := toe if toe.y<heel.y else heel
	var sole := centre.lerp(edge,smoothstep(.01,.114,absf(heel.y-toe.y)))
	var alpha := 1.0 - smoothstep(0.015, 0.157, sole.y - surface)
	var actor := get_parent() as CharacterBody3D
	if actor != null and not actor.is_on_floor():
		alpha = 0.0
	_footfalls[index] = Vector3(sole.x, surface, sole.z)
	var ground := _footfalls[index] + Vector3.UP * 0.011
	var forward := boot.basis.z
	_contacts.set_instance_transform(index, Transform3D(Basis(Vector3.UP, atan2(forward.x,forward.z)), ground))
	_contacts.set_instance_color(index, Color(1.0, 1.0, 1.0, alpha))
	if index==1:
		var under := Vector3(_body.position.x,surface+.008,_body.position.z+.10)
		_contacts.set_instance_transform(2,Transform3D(Basis.IDENTITY.scaled(Vector3(2.84,1.,2.81)),under))
		_contacts.set_instance_color(2,Color(1.,1.,1.,.34+.20*_kneel if actor==null or actor.is_on_floor() else 0.))
		if _kneel<.65:
			_contacts.visible_instance_count = 3
			return
		var knee := shin.origin
		var pressure := 1.-smoothstep(.088,.201,knee.y-surface)
		_contacts.visible_instance_count = 4 if pressure>0. else 3
		if pressure>0.:
			knee.y = surface+.012
			_contacts.set_instance_transform(3,Transform3D(Basis.IDENTITY.scaled(Vector3(.89,1.,.79)),knee))
			_contacts.set_instance_color(3,Color(1.,1.,1.,pressure))


func footfall(index: int) -> Vector3:
	return to_global(_footfalls[index])


func _coat_meshes(s: Sculpture, coat: Color, patch: Color, cloth: Color) -> void:
	# Close the lining at the neck and hem so folded cloth remains solid even
	# when seen from below, or when the coat swings away from the legs.
	# The gate crew wears a shorter hem to clear the knees while climbing.
	var hem_shift := 0.058 if role == "wall" else 0.0
	var fitted: Array[Vector4] = [
		Vector4(-0.235 + hem_shift, 0.233, 0.209, 0.000), Vector4(-0.216 + hem_shift, 0.247, 0.210, 0.002),
		Vector4(-0.168 + hem_shift * 0.6, 0.246, 0.203, 0.005), Vector4(-0.080, 0.234, 0.190, 0.012),
		Vector4(0.017, 0.215, 0.176, 0.012), Vector4(0.124, 0.198, 0.159, 0.011),
		Vector4(0.215, 0.192, 0.153, 0.006), Vector4(0.322, 0.213, 0.151, 0.009),
		Vector4(0.419, 0.228, 0.159, 0.015), Vector4(0.505, 0.251, 0.150, 0.015),
		Vector4(0.551, 0.248, 0.137, 0.014), Vector4(0.577, 0.219, 0.125, 0.012),
		Vector4(0.604, 0.152, 0.111, 0.006), Vector4(0.623, 0.098, 0.089, 0.002),
	]
	var parka := role in ["runner","wall","traps"]
	if not parka:
		s.tailored(_body, Vector3.ZERO, fitted, coat, Sculpture.Surface.WOOL, 0.037, 0.87, 30)
	s.tailored(_body,Vector3.ZERO,[
		Vector4(-0.231+hem_shift,0.001,0.001,0),Vector4(-0.233+hem_shift,0.228,0.209,0.001),
		Vector4(-0.213+hem_shift,0.233,0.207,0.002)
	],patch.darkened(0.38),Sculpture.Surface.WOOL,0.044,0.87,30)
	s.tailored(_body, Vector3.ZERO, [
		Vector4(-0.228 + hem_shift, 0.238, 0.211, 0.002), Vector4(-0.215 + hem_shift, 0.249, 0.213, 0.003),
		Vector4(-0.19 + hem_shift * 0.88, 0.253, 0.214, 0.004),
		Vector4(-0.184 + hem_shift * 0.88, 0.249, 0.211, 0.004),
		Vector4(-0.183 + hem_shift * 0.88, 0.228, 0.192, 0.004),
	], patch, Sculpture.Surface.WOOL, 0.018, 0.87, 40)
	s.tailored(_body, Vector3.ZERO, [
		Vector4(0.130, 0.205, 0.165, 0.010), Vector4(0.143, 0.205, 0.166, 0.010),
		Vector4(0.184, 0.200, 0.160, 0.008), Vector4(0.191, 0.200, 0.158, 0.007),
	], LEATHER, Sculpture.Surface.LEATHER, 0.024, 0.89, 26)
	_dark_buckle(s, Vector3(0.012, 0.163, -0.161))
	if role in ["runner","wall","traps"]:
		# The folded zip guard rides on the loft of the quilt. Both runs
		# end underneath the belt so they never cross the buckle.
		s.tailored(_body,Vector3.ZERO,[
			Vector4(-0.218+hem_shift,0.018,0.012,-0.204),
			Vector4(-0.164+hem_shift*0.5,0.020,0.014,-0.208),
			Vector4(-0.083,0.020,0.014,-0.199),
			Vector4(-0.009,0.020,0.014,-0.178),
			Vector4(0.062,0.020,0.014,-0.166),
			Vector4(0.126,0.019,0.011,-0.151),
			Vector4(0.145,0.018,0.007,-0.142)
		],patch.darkened(0.18),Sculpture.Surface.WOOL,0.03,0.53,14)
		s.tailored(_body,Vector3.ZERO,[
			Vector4(0.162,0.017,0.010,-0.141),
			Vector4(0.218,0.019,0.012,-0.153),
			Vector4(0.326,0.020,0.013,-0.151),
			Vector4(0.416,0.020,0.013,-0.158),
			Vector4(0.522,0.019,0.013,-0.162),
			Vector4(0.566,0.017,0.011,-0.145)
		],patch.darkened(0.18),Sculpture.Surface.WOOL,0.03,0.53,14)
	else:
		s.strand(_body, [Vector3(0.014, -0.215 + hem_shift, -0.211), Vector3(0.014, -0.09, -0.181),
			Vector3(0.011, 0.11, -0.152), Vector3(0.012, 0.266, -0.150),
			Vector3(0.008, 0.439, -0.152), Vector3(0.008, 0.589, -0.117)], 0.013, patch)
	s.strand(_body, [Vector3(-0.011, -0.21 + hem_shift, 0.215), Vector3(-0.010, -0.075, 0.202),
		Vector3(-0.004, 0.09, 0.175), Vector3(-0.007, 0.294, 0.164),
		Vector3(-0.007, 0.47, 0.165), Vector3(-0.004, 0.544, 0.150)], 0.006, coat.darkened(0.29))
	if parka:
		Workwear.front(s,_body,Workwear.pattern(identity,role),coat,patch)
	else:
		for index in 4:
			var y := 0.254 + float(index) * 0.062
			var z := -0.156
			s.strand(_body, [Vector3(-0.044, y - 0.008, z + 0.009),
				Vector3(-0.033, y, z - 0.009), Vector3(0.029, y, z - 0.007)], 0.008, EDGE)
			s.taper(_body, Vector3(0.024, y, z + 0.002), Vector3(0.024, y, z - 0.014),
				0.013, 0.010, BRASS, 8)
		for side: float in [-1.0, 1.0]:
			var pocket := Vector3(side * 0.131, -0.075, -0.174)
			s.tailored(_body, pocket, [
				Vector4(-0.067, 0.046, 0.016, 0.004), Vector4(-0.058, 0.056, 0.032, 0.002),
				Vector4(-0.034, 0.063, 0.039, 0.003),
				Vector4(0.035, 0.062, 0.045, 0.006), Vector4(0.057, 0.058, 0.038, 0.005),
			], coat.darkened(0.17), Sculpture.Surface.WOOL, 0.045, 0.62)
			s.box(_body, pocket + Vector3(0, 0.046, -0.032), Vector3(0.129, 0.034, 0.023),
				patch, Vector3(0, -side * 0.28, side * 0.12), Sculpture.Surface.WOOL)
			s.taper(_body, pocket + Vector3(0, 0.035, -0.038), pocket + Vector3(0, 0.035, -0.048),
				0.010, 0.008, BRASS, 7)
			s.strand(_body, [Vector3(side * 0.215, -0.184 + hem_shift, 0.058), Vector3(side * 0.212, -0.080, 0.068),
				Vector3(side * 0.194, 0.105, 0.070), Vector3(side * 0.195, 0.285, 0.082),
				Vector3(side * 0.233, 0.470, 0.075)], 0.005, patch)
			s.strand(_body, [Vector3(side * 0.204, 0.530, 0.107), Vector3(side * 0.148, 0.491, 0.140),
				Vector3(side * 0.072, 0.447, 0.165), Vector3(0, 0.442, 0.169)], 0.008, patch)
	s.tailored(_body, Vector3.ZERO, [
		Vector4(0.596, 0.134, 0.099, 0.005), Vector4(0.624, 0.147, 0.122, 0.001),
		Vector4(0.653, 0.127, 0.118, 0.000), Vector4(0.671, 0.100, 0.093, -0.007),
	], cloth.darkened(0.16), Sculpture.Surface.KNIT, 0.10, 0.89, 24)


func _dark_buckle(s: Sculpture, center: Vector3) -> void:
	for x: float in [-0.031, 0.031]:
		s.box(_body, center + Vector3(x, 0, 0), Vector3(0.006, 0.049, 0.015),
			Color("836344"), Vector3.ZERO, Sculpture.Surface.METAL)
	for y: float in [-0.022, 0.022]:
		s.box(_body, center + Vector3(0, y, 0), Vector3(0.069, 0.006, 0.015),
			Color("836344"), Vector3.ZERO, Sculpture.Surface.METAL)
	s.box(_body, center + Vector3(0.004, 0.002, -0.008), Vector3(0.043, 0.007, 0.006),
		Color("836344"), Vector3.ZERO, Sculpture.Surface.METAL)


func _head_meshes(s: Sculpture, cloth: Color) -> void:
	_head = Sculpture.joint(_body, Vector3(0.0, 0.682 if role in ["runner","wall","traps"] else 0.668, -0.014), "Head")
	if _face_key in ["runner","traps"]:
		_head.scale = Vector3(1.125,1.06,1.03)
	if not _look.is_empty():
		_head.scale *= Vector3(_look[6],_look[7],1.0)
	var scene: PackedScene = FACES.get(_face_key, FACES.defender) if _portrait.is_empty() else _portrait[0]
	var head_shape := scene.instantiate()
	_head.add_child(head_shape)
	_face = head_shape.find_child("Face", true, false) as MeshInstance3D
	if _face:
		_blink_index = _face.find_blend_shape_by_name("Blink")
		# Snow bounces a little diffuse light back under hoods and hat brims.
		var base := _face.get_active_material(0) as StandardMaterial3D
		if base and role in ["runner","wall","traps"]:
			_skin = ShaderMaterial.new()
			_skin.shader = preload("res://characters/visuals/visage.gdshader")
			_skin.set_shader_parameter("skin",base.albedo_texture)
			_skin.set_shader_parameter("reflection",0.147 if _face_key=="runner" else 0.095)
			Cast.apply_skin(_skin,_portrait,identity,_face_key)
			_face.set_surface_override_material(0,_skin)
			_eyes = _head.find_child("Eyes",true,false) as MeshInstance3D
			if _eyes:
				Cast.eyes(_eyes,_portrait)
				_cornea = _eyes.get_active_material(0)
		elif base:
			var skin := base.duplicate() as StandardMaterial3D
			skin.emission_enabled = true
			skin.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			skin.emission = Color(1.0,0.97,0.94)
			skin.emission_texture = skin.albedo_texture
			skin.emission_energy_multiplier = 0.16
			_face.set_surface_override_material(0,skin)
	_gaze_phase = {"defender": 0.35, "wall": 1.86, "runner": 3.22, "traps": 5.1}.get(role, 0.0)
	if identity != "":
		_gaze_phase += float(identity.hash()%130)*0.041
	_blink_in += _gaze_phase * 0.77
	var choice: String = _look[8] if not _look.is_empty() else {"runner":"hood", "wall":"beard", "traps":"plaits"}.get(role,"")
	if choice == "hood":
		Wear.hood(s,_head,Color(_look[2]) if not _look.is_empty() else Color("#244342"),identity)
	elif choice in ["beard","plaits","cap"]:
		Wear.watch_cap(s,_head,choice=="plaits",choice=="beard",Color(_look[2]) if not _look.is_empty() and identity not in ["Mara","Iven","Tova"] else Color.TRANSPARENT,identity)
	else:
		_hat(s, cloth)
	if role == "defender" and get_parent() is CharacterBody3D:
		get_parent().add_to_group("island_defenders")


func _update_face(delta: float, run: float, glance := Vector2.ZERO) -> void:
	var rest := 1.0 - _pace
	# The eyes pick up a point first, then the neck and finally the shoulders.
	_eye_glance_timer -= delta
	if _eye_glance_timer <= 0.0:
		_eye_glance_number += 1
		var moment := _gaze_phase+float(_eye_glance_number)*1.79
		_eye_glance_timer = 1.6 + .78*cos(moment*1.41)
		_eye_glance = Vector2(sin(moment*3.24)*.213,cos(moment*.87)*.062)
	var yaw := -0.16 * _turn + _eye_glance.x * rest - .65 * _motion.rotation.y * run
	var pitch := 0.028 - .74 * _body.rotation.x * run + 0.13 * _effort - _motion.catch.y * 0.45
	var noticed := false
	var meet := Vector3.ZERO
	var free := rest>.65 and _effort<.28 and _duty.grip<.1 and _duty.labour<.1
	if role != "defender" and (_assisted or free) and _pose not in ["brief","listen","tend"]:
		if not is_instance_valid(_watcher):
			_watcher = get_tree().get_first_node_in_group("island_defenders") as Node3D
		if _watcher:
			var relative := to_local(_watcher.global_position)
			if relative.length_squared()<10.9 and relative.z < -.22:
				var camera := get_viewport().get_camera_3d()
				meet = camera.global_position if camera and _watcher.is_ancestor_of(camera) else _watcher.global_position + Vector3.UP*1.60
				var target := _body.to_local(meet) - _head.position - Vector3.UP*.104
				yaw = clampf(atan2(-target.x,-target.z),-.88,.88)
				pitch = clampf(atan2(target.y,Vector2(target.x,target.z).length()),-.39,.36+.22*_kneel)
				noticed = true
	_notice = lerpf(_notice,float(noticed),1.-exp(-delta*4.7))
	pitch += _eye_glance.y*rest*(1.-_notice)
	pitch -= _duty.labour * (0.39+0.10*_duty.blow)
	pitch -= 0.12*_duty.grip
	pitch -= _helping*(.21+.11*sin(_clock*1.56))
	yaw += _duty.escape * 0.70 * smoothstep(0.58,0.97,sin(2.5*_clock+_gaze_phase))
	if recovery:
		yaw = lerpf(yaw,recovery.turn,recovery.glance)
		pitch += .18*recovery.breath - .14*recovery.warmth
	if patrol:
		yaw = lerpf(yaw,patrol.turn-_body.rotation.y,patrol.glance*(1.-_notice))
		pitch += (.153*patrol.glance - .085*patrol.lift)*(1.-_notice)
	pitch += 0.19*_load + (.15*_kneel - .15*_limp)*(1.-_notice)
	if not noticed:
		yaw = clampf(yaw + glance.x,-1.23,1.23)
		pitch += glance.y
	yaw=lerpf(yaw,clampf(alarm.turn-_body.rotation.y,-0.96,0.96),alarm.focus)
	pitch=lerpf(pitch,clampf(-.18-_body.rotation.x-.12*alarm.flinch,-.36,.33),alarm.focus)
	var speaking := 0.
	if _pose in ["listen","brief"]:
		var syllable := maxf(0.0, sin(17.3*_clock) + 0.48*sin(23.2*_clock)) * (0.50 + 0.34*sin(4.1*_clock))
		speaking = clampf(syllable*_talking,0.,1.)
		yaw += (0.16 + 0.09*sin(_clock*1.5)) * (1.0 if rotation.y < 0 else -1.0)
		pitch += _talking * (0.074*sin(_clock*3.7)+0.025*syllable) + 0.052*sin(_clock*1.37)
		if _brows: _brows.position.y = _talking*(0.0015+0.0015*sin(_clock*4.6))
	var near := not (_distance and _distance.active)
	if _skin and near:
		var effort := maxf(_load,maxf(_duty.escape,maxf(_kneel,_limp)))
		effort = maxf(effort, maxf(_duty.warn,.73*run))
		effort = maxf(effort,alarm.flinch)
		effort = maxf(effort,0.62*_duty.grip+0.74*_duty.blow*_duty.labour)
		_strain = lerpf(_strain,effort,1.0-exp(-9.0*delta))
		_skin.set_shader_parameter("tension",_strain)
		_skin.set_shader_parameter("notice",_notice*(1.-_strain))
		var release := 1.-smoothstep(.07,.68,minf(_since_breath,_exhale*3.))
		var breath := .16*release + _strain*(.12+.32*release)
		var surprise := maxf(alarm.flinch,_duty.warn)
		var open := maxf(maxf(.85*surprise,speaking),breath)
		_parted = lerpf(_parted,open,1.-exp(-delta*(21. if open>_parted else 11.)))
		_skin.set_shader_parameter("air",_parted)
		_skin.set_shader_parameter("alarm",surprise)
		if _brows and _pose not in ["listen","brief"]:
			var greeting := sin(_notice*PI)*.0022 + _notice*.00071
			_brows.position.y = greeting*(1.-_strain)+.0036*alarm.flinch-.0024*_strain+.00055*sin(2.7*_clock+_gaze_phase)
		if _eyes:
			# The iris atlas runs towards +X. A positive neck turn looks towards -X.
			var focus := Vector2(_head.rotation.y-yaw,pitch-_head.rotation.x)
			var vergence := 0.
			if noticed:
				var target := _head.to_local(meet) - Vector3(0,.104,-.069)
				var direct := Vector2(atan2(target.x,-target.z),atan2(target.y,-target.z))
				var priority := (1.-alarm.focus)*(1.-_duty.escape)
				if recovery: priority *= 1.-recovery.glance
				focus = focus.lerp(direct,priority)
				vergence = clampf(.032/maxf(target.length(),.46),0.,.07)*priority
			var tick := floorf((_clock+_gaze_phase)*.87)
			focus += Vector2(sin(tick*13.1),cos(tick*4.21))*(.042-.028*_notice)
			focus = focus.clamp(Vector2(-.37,-.24),Vector2(.37,.26))
			_focus = _focus.lerp(focus,1.-exp(-30.*delta))
			if _cornea:
				_cornea.set_shader_parameter("focus",_focus)
				_cornea.set_shader_parameter("vergence",vergence)
				_cornea.set_shader_parameter("alertness",_strain)
	var look := _head.rotation
	look.x = lerpf(look.x, pitch, 1.0 - exp(-5.4 * delta))
	look.y = lerp_angle(look.y, yaw, 1.0 - exp(-4.8 * delta))
	look.z = -.72*_body.rotation.z + .048*rest*sin(_clock*.79+_gaze_phase)*(1.-_strain)
	_head.rotation = look
	if _hair:
		# Roots follow the skull. Loose ends fall over the collar and lag a turn.
		var twist := _head.basis.orthonormalized().transposed()
		var down := _body.global_basis.orthonormalized().transposed()*Vector3.DOWN
		var sway := .014*_pace*sin(TAU*_cycle-.58) + .022*_turn
		var lean := minf(0.,down.z*.115) - _pace*.008
		var pull := Vector3(.094*down.x+sway, (1.+down.y)*.105, lean)
		_hang = _hang.lerp(pull,1.-exp(-delta*9.))
		_hair.set_shader_parameter("drape",twist)
		_hair.set_shader_parameter("plait_pull",twist*_hang)
	if _blink_index >= 0 and near:
		_blink_in -= delta
		var closed := 0.0
		if _blink_in < 0.0:
			var age := -_blink_in * (.84+.12*_tempo+.06*sin(_gaze_phase))
			closed = smoothstep(0.0, 0.070, age) * (1.0 - smoothstep(0.076, 0.203, age))
			if age > 0.21:
				_blink_step += 1
				_blink_in = 2.45 + fposmod(_gaze_phase + _blink_step * 1.73, 3.4)
		var squint := .22*alarm.flinch+.34*_motion.catch.z + .16*_strain + .045*maxf(0.,sin(_clock*_tempo+_gaze_phase))
		squint += maxf(-_focus.y,0.)*.27 + .24*_kneel*(1.-_notice)
		_face.set_blend_shape_value(_blink_index,maxf(closed,squint))


func _hat(s: Sculpture, cloth: Color) -> void:
	var hat := Color("423f38") if role == "defender" else cloth.darkened(0.27)
	var knitted := Sculpture.Surface.KNIT
	var cap := Sculpture.joint(_head, Vector3(0, 0.008, -0.012), "WatchCap")
	cap.scale = Vector3(1.018, 0.967, 1.14)
	s.tailored(cap, Vector3(0, 0, 0.010), [
		Vector4(0.146, 0.092, 0.099, 0.002), Vector4(0.156, 0.101, 0.104, 0.002),
		Vector4(0.183, 0.099, 0.101, 0.002), Vector4(0.210, 0.086, 0.089, 0.006),
		Vector4(0.235, 0.063, 0.067, 0.010), Vector4(0.251, 0.027, 0.043, 0.017),
		Vector4(0.255, 0.001, 0.001, 0.017),
	], hat, knitted, 0.055, 0.86, 26)
	s.tailored(cap, Vector3(0, 0, 0.009), [
		Vector4(0.129, 0.091, 0.089, 0.006), Vector4(0.136, 0.100, 0.099, 0.006),
		Vector4(0.159, 0.105, 0.105, 0.004), Vector4(0.175, 0.100, 0.104, 0.004),
	], hat.darkened(0.10), knitted, 0.035, 0.91, 26)
	if role == "defender":
		s.box(cap, Vector3(0.025, 0.154, -0.097), Vector3(0.032, 0.018, 0.005),
			EDGE, Vector3(0.0, -0.19, -0.08), Sculpture.Surface.LEATHER)


func _arm_meshes(s: Sculpture, side: float, coat: Color, patch: Color) -> void:
	var scarf_tone := Color(_look[3]) if not _look.is_empty() else patch
	var arm := Sculpture.joint(_body, Vector3(side * 0.216, 0.518, 0.008), "ArmL" if side < 0.0 else "ArmR")
	var elbow := Sculpture.joint(arm, Vector3(side * 0.014, -0.288, -0.006), "Elbow")
	_arms.append(arm)
	_elbows.append(elbow)
	if role not in ["runner","wall","traps"]:
		s.tailored(arm, Vector3.ZERO, [
			Vector4(-0.321, 0.055, 0.062, -0.005), Vector4(-0.289, 0.069, 0.074, -0.010),
			Vector4(-0.249, 0.072, 0.083, -0.002), Vector4(-0.220, 0.078, 0.075, 0.000),
			Vector4(-0.197, 0.078, 0.081, 0.000), Vector4(-0.140, 0.090, 0.090, 0.006),
			Vector4(-0.082, 0.091, 0.092, 0.005), Vector4(-0.026, 0.090, 0.085, 0.009),
			Vector4(0.028, 0.075, 0.072, 0.013), Vector4(0.056, 0.040, 0.043, 0.014),
			Vector4(0.063, 0.001, 0.001, 0.014),
		], coat, Sculpture.Surface.WOOL, 0.073, 0.92)
		s.strand(arm, [Vector3(side * 0.080, -0.147, -0.007), Vector3(side * 0.077, -0.163, -0.003),
			Vector3(side * 0.070, -0.251, -0.011)], 0.004, patch)
		s.tailored(elbow, Vector3.ZERO, [
			Vector4(-0.249, 0.049, 0.053, 0.007), Vector4(-0.224, 0.056, 0.059, 0.001),
			Vector4(-0.202, 0.054, 0.059, 0.004), Vector4(-0.181, 0.061, 0.064, 0.000),
			Vector4(-0.153, 0.056, 0.069, 0.003), Vector4(-0.082, 0.066, 0.075, 0.010),
			Vector4(-0.032, 0.077, 0.079, 0.007), Vector4(0.023, 0.070, 0.071, 0.008),
			Vector4(0.041, 0.037, 0.050, 0.006),
		], coat, Sculpture.Surface.WOOL, 0.086, 0.88)
	s.tailored(elbow, Vector3.ZERO, [
		Vector4(-0.267,0.014,0.017,0.006), Vector4(-0.270, 0.052, 0.056, 0.006), Vector4(-0.259, 0.059, 0.059, 0.006),
		Vector4(-0.232, 0.058, 0.060, 0), Vector4(-0.225, 0.056, 0.056, 0),
	], patch, Sculpture.Surface.KNIT, 0.05, 0.89)
	if role in ["runner","wall","traps"]:
		Wear.sleeve(s,arm,elbow,coat,patch,side,Workwear.pattern(identity,role),scarf_tone)
	else:
		s.oval(elbow,Vector3(0,-0.006,0.003),Vector3(0.146,0.151,0.152),coat,Vector3.ZERO,Sculpture.Surface.WOOL)
	var mitten := Vector3(side * -0.005, -0.25, -0.007)
	s.tailored(elbow, mitten, [
		Vector4(-0.137,0.001,0.001,-0.01), Vector4(-0.134,0.014,0.009,-0.01),
		Vector4(-0.130, 0.023, 0.016, -0.010), Vector4(-0.116, 0.037, 0.026, -0.010),
		Vector4(-0.092, 0.044, 0.035, -0.001), Vector4(-0.064, 0.040, 0.037, -0.003),
		Vector4(-0.044, 0.036, 0.032, 0.002), Vector4(-0.014, 0.045, 0.044, 0.008),
		Vector4(0.012, 0.043, 0.038, 0.008),
	], LEATHER, Sculpture.Surface.LEATHER, 0.071, 0.78)
	s.oval(elbow, mitten + Vector3(side * -0.038, -0.059, -0.019), Vector3(0.032, 0.075, 0.041),
		LEATHER.lightened(0.08), Vector3(-0.33, 0, side * -0.34), Sculpture.Surface.LEATHER)
	s.strand(elbow, [mitten + Vector3(side * 0.030, -0.030, 0.035), mitten + Vector3(side * 0.036, -0.077, 0.031),
		mitten + Vector3(side * 0.024, -0.107, 0.018)], 0.003, EDGE)


func _leg_meshes(s: Sculpture, side: float) -> void:
	var leg := Sculpture.joint(self, Vector3(side * 0.112, 0.89, 0.007), "LegL" if side < 0.0 else "LegR")
	var knee := Sculpture.joint(leg, Vector3(0.0, -THIGH, 0.0), "Knee")
	var boot := Sculpture.joint(knee, Vector3(0.0, -SHIN, 0.0), "Boot")
	_legs.append(leg)
	_knees.append(knee)
	_boots.append(boot)
	var pants := SOOT if role != "runner" else SOOT.lerp(Color("464638"), 0.47)
	match identity:
		"Iven","Liv": pants = Color("29313c")
		"Tova","Kari": pants = Color("403827")
		"Mara","Signe": pants = Color("2f332d")
		"Edda": pants = Color("3b3334")
	Wear.trousers(s, leg, pants, THIGH)
	s.oval(knee,Vector3(0,-0.401,0.004),Vector3(0.13,0.147,0.136),LEATHER,Vector3.ZERO,Sculpture.Surface.LEATHER)
	s.tailored(knee, Vector3.ZERO, [
		Vector4(-0.424, 0.062, 0.066, 0.006), Vector4(-0.389, 0.068, 0.068, 0.005),
		Vector4(-0.343, 0.063, 0.069, 0.002), Vector4(-0.312, 0.060, 0.066, 0.004),
		Vector4(-0.276, 0.064, 0.072, -0.009), Vector4(-0.227, 0.072, 0.077, -0.001),
		Vector4(-0.210, 0.070, 0.077, -0.003),Vector4(-0.206,0.042,0.045,0.0),
	], LEATHER.darkened(0.09), Sculpture.Surface.LEATHER, 0.098)
	s.tailored(knee, Vector3.ZERO, [
		Vector4(-0.239, 0.071, 0.075, -0.004), Vector4(-0.230, 0.074, 0.081, -0.003),
		Vector4(-0.208, 0.075, 0.081, -0.004),
	], EDGE.darkened(0.15), Sculpture.Surface.LEATHER, 0.026)
	# A low toe box, raised instep and a separate welt above the rubber sole.
	s.tailored(boot, Vector3.ZERO, [
		Vector4(-.029,.080,.147,-.053), Vector4(-.009,.082,.150,-.054),
		Vector4(.014,.081,.146,-.053), Vector4(.028,.079,.135,-.047),
		Vector4(.040,.074,.107,-.026), Vector4(.063,.071,.089,-.009),
		Vector4(.086,.067,.078,-.003), Vector4(.103,.064,.068,.004),
		Vector4(.119,.054,.055,.006), Vector4(.122,.001,.001,.004)
	], LEATHER, Sculpture.Surface.LEATHER, .026, .76, 24)
	s.tailored(boot, Vector3.ZERO, [
		Vector4(-.030,.085,.153,-.053), Vector4(-.022,.086,.155,-.053),
		Vector4(-.017,.084,.154,-.053), Vector4(-.015,.081,.148,-.053)
	], EDGE.darkened(.25), Sculpture.Surface.LEATHER, .012, .68, 24)
	s.tailored(boot, Vector3.ZERO, [
		Vector4(-SOLE_HEIGHT,.001,.001,-.053),
		Vector4(-SOLE_HEIGHT,.078,.149,-.053), Vector4(-.044,.084,.153,-.053),
		Vector4(-.029,.085,.154,-.053), Vector4(-.026,.086,.154,-.053)
	], SOOT.darkened(.26), Sculpture.Surface.LEATHER, .014, .68, 24)
	Wear.laces(s, knee, EDGE)

func _make_scarf(s: Sculpture, cloth: Color) -> void:
	var wrap := Sculpture.joint(_body, Vector3(0.0, 0.663, -0.005), "ScarfWrap")
	wrap.rotation = Vector3(-0.075, -0.03, 0.083)
	var knit := Sculpture.Surface.KNIT
	s.tailored(wrap, Vector3.ZERO, [
		Vector4(-0.047, 0.121, 0.103, 0.000), Vector4(-0.035, 0.147, 0.116, 0.003),
		Vector4(-0.014, 0.144, 0.119, 0.004), Vector4(0.005, 0.133, 0.112, 0.003),
		Vector4(0.015, 0.117, 0.110, 0.001),
	], cloth.darkened(0.16), knit, 0.088, 0.95, 26)
	s.tailored(wrap, Vector3(0, 0.012, -0.003), [
		Vector4(-0.018, 0.134, 0.116, 0.001), Vector4(-0.012, 0.143, 0.119, 0.000),
		Vector4(0.008, 0.141, 0.123, 0.000), Vector4(0.023, 0.133, 0.116, 0.003),
		Vector4(0.033, 0.110, 0.101, 0.007),
	], cloth, knit, 0.09, 0.88, 26)
	var upper := Sculpture.joint(wrap, Vector3(0.087, 0.003, 0.112), "ScarfTop")
	var end := Sculpture.joint(upper, Vector3(0.0, -0.227, 0.010), "ScarfEnd")
	_scarf.assign([upper, end])
	s.tailored(upper, Vector3.ZERO, [
		Vector4(-0.244, 0.052, 0.007, 0.010), Vector4(-0.209, 0.055, 0.010, 0.011),
		Vector4(-0.160, 0.051, 0.009, 0.017), Vector4(-0.100, 0.048, 0.011, 0.026),
		Vector4(-0.032, 0.044, 0.016, 0.019), Vector4(0.021, 0.047, 0.021, 0.000),
	], cloth, knit, 0.067, 0.71, 16)
	s.tailored(end, Vector3.ZERO, [
		Vector4(-0.276, 0.055, 0.003, -0.012), Vector4(-0.254, 0.060, 0.005, -0.012),
		Vector4(-0.190, 0.053, 0.009, -0.007), Vector4(-0.118, 0.048, 0.009, 0.002),
		Vector4(-0.047, 0.050, 0.008, 0.001), Vector4(0.010, 0.052, 0.009, -0.001),
	], cloth.darkened(0.07), knit, 0.067, 0.72, 16)
	for y: float in [-0.218, -0.238, -0.251]:
		s.box(end, Vector3(0.0, y, -0.003), Vector3(0.110, 0.008, 0.004),
			cloth.lightened(0.27), Vector3(0.0, 0.0, 0.055), knit)
	for i in range(10):
		var x := -0.052 + float(i) * 0.0112
		var tufts := Vector3(x + sin(float(i) * 3.0) * 0.007, -0.309 + 0.009 * cos(float(i) * 2.3), -0.010)
		s.strand(end, [Vector3(x, -0.270, -0.012), Vector3(x, -0.290, -0.006), tufts],
			0.0024, cloth.lightened(0.17))


func _make_lantern(s: Sculpture) -> void:
	_lantern = Sculpture.joint(_body, Vector3(-0.256, 0.206, 0.084), "Lantern")
	s.strand(_lantern, [Vector3(-0.034, -0.052, 0.0), Vector3(-0.030, -0.018, 0.0), Vector3(0.025, -0.014, 0.0), Vector3(0.039, -0.052, 0.0)], 0.008, IRON)
	s.box(_lantern, Vector3(0.0, -0.179, 0.0), Vector3(0.105, 0.021, 0.092), IRON)
	s.box(_lantern, Vector3(0.0, -0.061, 0.0), Vector3(0.097, 0.024, 0.085), BRASS)
	s.glow(_lantern, Vector3(0.0, -0.121, 0.0), Vector3(0.067, 0.090, 0.058), Color("e88e32"))
	for x: float in [-0.044, 0.044]:
		for z: float in [-0.034, 0.034]:
			s.box(_lantern, Vector3(x, -0.12, z), Vector3(0.012, 0.124, 0.011), IRON)

func _make_carpenter_tools(s: Sculpture) -> void:
	# The joiner's hammer hangs head-up in a stitched belt loop. The handle
	# stays against the hip as the keeper walks out to brace the gate.
	var loop := Sculpture.joint(_body, Vector3(0.205, 0.162, -0.065), "HammerLoop")
	loop.rotation = Vector3(0.14, 0.20, 0.22)
	s.strand(loop, [Vector3(-0.025, 0.036, 0.012), Vector3(0.035, 0.031, 0.008),
		Vector3(0.044, -0.014, -0.018), Vector3(0.020, -0.028, -0.034), Vector3(-0.012, -0.010, -0.026)], 0.011, EDGE)
	_duty.peg = loop
	_duty.hammer = Sculpture.joint(loop,Vector3.ZERO,"Mallet")
	_duty.home = _duty.hammer.transform
	loop = _duty.hammer
	s.taper(loop, Vector3(0.022, -0.263, -0.021), Vector3(0.018, 0.067, -0.026), 0.020, 0.014, Color("7d5539"), 12)
	s.taper(loop, Vector3(0.021, -0.268, -0.021), Vector3(0.021, -0.152, -0.024), 0.021, 0.019, Color("614032"), 12)
	s.box(loop, Vector3(0.019, 0.059, -0.025), Vector3(0.044, 0.048, 0.120), IRON, Vector3.ZERO, Sculpture.Surface.METAL)
	s.taper(loop, Vector3(0.019, 0.059, -0.076), Vector3(0.019, 0.059, -0.103), 0.018, 0.026, Color("59615f"), 12)
	s.box(loop, Vector3(0.019, 0.042, 0.055), Vector3(0.038, 0.022, 0.064), IRON, Vector3(0.54, 0, 0), Sculpture.Surface.METAL)
	# Reinforced elbows protect the wool while working on timber.
	for side: float in [-1.0, 1.0]:
		s.oval(_elbows[0 if side < 0 else 1], Vector3(side * 0.042, -0.055, 0.067),
			Vector3(0.097, 0.128, 0.045), Color("634d40"), Vector3(0, side * 0.60, 0), Sculpture.Surface.LEATHER)


func _make_pack(s: Sculpture) -> void:
	var pack := Sculpture.joint(_body, Vector3(0.0, 0.354, 0.209), "Pack")
	_backpack = pack
	s.tailored(pack, Vector3(0.0, 0.0, 0.014), [
		Vector4(-0.242, 0.131, 0.058, 0.001), Vector4(-0.217, 0.154, 0.091, 0.017),
		Vector4(-0.144, 0.162, 0.097, 0.013), Vector4(-0.031, 0.157, 0.106, 0.024),
		Vector4(0.088, 0.153, 0.092, 0.013), Vector4(0.131, 0.142, 0.068, 0.002),
		Vector4(0.154, 0.119, 0.024, 0.001),
	], Color("575444"), Sculpture.Surface.WOOL, 0.064, 0.63, 20)
	for x: float in [-0.151, 0.151]:
		s.box(pack, Vector3(x, -0.026, 0.064), Vector3(0.035, 0.383, 0.025), EDGE)
	# The rope and dressing case identify the couriers from behind.
	s.tailored(pack,Vector3(0,-0.072,0.119),[
		Vector4(-0.081,0.097,0.018,0),Vector4(-0.064,0.115,0.039,0),
		Vector4(0.051,0.115,0.047,0),Vector4(0.07,0.104,0.037,0)
	],Color("625339"),Sculpture.Surface.WOOL,0.022,0.51,24)
	s.box(pack,Vector3(0,-0.016,0.163),Vector3(0.218,0.034,0.014),LEATHER,Vector3.ZERO,Sculpture.Surface.LEATHER)
	if identity == "Mara":
		Workwear.tow_rope(s,pack)
	elif identity == "Edda":
		for angle: float in [-0.66,0.66]:
			s.box(pack,Vector3(0,-0.08,0.166),Vector3(0.087,0.021,0.005),
				LINEN,Vector3(0,0,angle),Sculpture.Surface.KNIT)
	for side: float in [-1,1]:
		s.strand(pack,[Vector3(side*0.12,0.131,0.088),Vector3(side*0.094,0.033,0.139),
			Vector3(side*0.085,-0.023,0.169),Vector3(side*0.084,-0.14,0.161),
			Vector3(side*0.093,-0.196,0.087)],0.012,EDGE)
		s.box(pack,Vector3(side*0.085,-0.032,0.179),Vector3(0.032,0.023,0.011),BRASS,Vector3.ZERO,Sculpture.Surface.METAL)
	# A canvas medical roll compresses under the two straps on the pack lid.
	s.taper(pack, Vector3(-0.19, 0.18, 0.042), Vector3(0.19, 0.18, 0.042), 0.077, 0.072, Color("8c8165"), 20)
	for x: float in [-0.117, 0.122]:
		s.taper(pack, Vector3(x - 0.012, 0.18, 0.042), Vector3(x + 0.012, 0.18, 0.042), 0.080, 0.079, LEATHER, 18)
		s.box(pack, Vector3(x, 0.183, 0.120), Vector3(0.029, 0.033, 0.009), BRASS, Vector3.ZERO, Sculpture.Surface.METAL)


func _make_field_glasses(s: Sculpture) -> void:
	var glasses := Sculpture.joint(_body, Vector3(0, 0.337, -0.202), "Binoculars")
	glasses.rotation = Vector3(-0.16, 0.0, -0.10)
	for side: float in [-1.0, 1.0]:
		s.strand(_body, [Vector3(side * 0.088, 0.570, 0.014), Vector3(side * 0.108, 0.525, -0.167),
			Vector3(side * 0.091, 0.436, -0.172), Vector3(side * 0.055, 0.360, -0.187)], 0.0075, LEATHER)
		var x := side * 0.049
		s.taper(glasses, Vector3(x, -0.073, -0.013), Vector3(x, 0.024, 0.005), 0.038, 0.032, Color("454841"), 18)
		s.taper(glasses, Vector3(x, -0.077, -0.014), Vector3(x, -0.057, -0.011), 0.040, 0.040, Color("252c2a"), 18)
		s.taper(glasses, Vector3(x, -0.079, -0.014), Vector3(x, -0.077, -0.014), 0.033, 0.034, Color("406272"), 18)
		s.taper(glasses, Vector3(x, 0.024, 0.004), Vector3(x, 0.058, 0.010), 0.031, 0.022, Color("555c50"), 16)
		s.taper(glasses, Vector3(x, 0.052, 0.010), Vector3(x, 0.068, 0.013), 0.024, 0.024, Color("2c322e"), 16)
	s.taper(glasses, Vector3(-0.040, 0.012, 0.005), Vector3(0.040, 0.012, 0.005), 0.009, 0.009, IRON, 12)
	s.oval(glasses, Vector3(0, 0.012, 0.008), Vector3(0.022, 0.022, 0.024), EDGE)

func carry_tin(tin: Node3D) -> void:
	_tin = tin
	left_mitten().add_child(tin)
	_steady_tin(0.0)

# The runner carries the tin by its handle. Keep the loaded hand clear
# of the raised knee and let the tin hang independently of the forearm.
func _steady_tin(run: float) -> void:
	var arm := _arms[0]
	var elbow := _elbows[0]
	var hold := run * (1.0 - _duty.pass_over)
	arm.rotation = arm.rotation.lerp(Vector3(arm.rotation.x*.41 + .14, -.05, -.26), hold)
	elbow.rotation = elbow.rotation.lerp(Vector3(.83, 0, 0), hold)
	var swing := .23 * sin(TAU*_cycle - 1.2) * _pace
	var hanging := Basis(Vector3.RIGHT, swing) * Basis(Vector3.UP, PI*.5)
	_tin.basis = (_body.basis * arm.basis * elbow.basis).inverse() * hanging
	_tin.position = Duties.PALM - _tin.basis * Vector3.UP * .117

func left_mitten() -> Node3D:
	return _elbows[0]
