extends Node3D
## An articulated grizzly. Contact feet travel backwards by the same distance the
## collision body moved forwards. Two-link IK keeps its weight on those feet.
const MODEL := preload("res://assets/wildlife/grizzly.glb")
const GUARD := preload("res://characters/visuals/grizzly.gdshader")
const HAIR := preload("res://assets/textures/bear/guard.png")
const COAT := preload("res://assets/wildlife/grizzly_diffuse.jpg")
const Stride := preload("res://characters/visuals/stride.gd")

const PAW_UNIFORMS: Array[StringName] = [&"paw_a",&"paw_b",&"paw_c",&"paw_d"]

var _skeleton: Skeleton3D
var _legs: Array[Dictionary] = []
var _contact := ShaderMaterial.new()
var _shadow := MeshInstance3D.new()
var _pelvis: int
var _spine: int
var _chest: int
var _neck: int
var _head: int
var _jaw: int
var _ears := Vector2i.ZERO
var _gape := 0.0
var fishing := false
var _feeding := 0.
var _ear_fold := 0.0
var _phase := 0.0
var stride_scale := 1.0
var head_lead := 0.0
var _look_ahead := 0.0
var _speed := 0.0
var terrain := preload("res://characters/visuals/paws.gd").new()
var water_offset := 0.
var wading := 0.
var _pace := 0.0
var weight_shift := 1.0
var _bank := 0.0
var _previous_yaw := 0.0
var _tracked := false
var _age := 0.0
var _pose := "idle"
var _weight := 0.0
var _coil := 0.0
var _swipe := 0.0
var _flinch := 0.0
var _collapse := 0.0
var _rush := 0.0
var _stagger := 0.0
var _recoil := 0.0
var _recoil_side := 1.0
var _high_hit := 0.0
var _favour := 0.0
var _wounded := 0.0
var _plant := 0.0
var _rise := 0.
var _call := 0.
var _lift_shadow := 0.
var breath_offset := 0.0
var _landing := 0.0
var _chest_lag := 0.0
var _head_lag := 0.0
var _hind_load := 0.0
var _foot_load := Vector4.ZERO
var fall_side := 1.0
var striking_paw := 0
var _brace := 0.0

func _ready() -> void:
	var model := MODEL.instantiate() as Node3D
	var surface := model.find_child("Grizzly",true,false) as MeshInstance3D
	var guard := model.find_child("GuardHair",true,false) as MeshInstance3D
	# The mobile pack uses a single coat. Keep the rig, skip the second skinned surface.
	if OS.has_feature("mobile"):
		guard.mesh = null
		surface.mesh = surface.get_meta("mobile_coat", surface.mesh)
	add_child(model)
	var undercoat := ShaderMaterial.new()
	undercoat.shader = preload("res://characters/visuals/mobile_fur.gdshader") if OS.has_feature("mobile") else preload("res://characters/visuals/grizzly-coat.gdshader")
	undercoat.set_shader_parameter("base",COAT)
	undercoat.set_shader_parameter("normal_coat",preload("res://assets/wildlife/grizzly_normal.jpg"))
	if not OS.has_feature("mobile"):
		undercoat.set_shader_parameter("orm",load("res://assets/wildlife/grizzly_orm.jpg"))
	undercoat.set_shader_parameter("strands",preload("res://assets/textures/bear/underfur.png"))
	surface.material_override = undercoat
	var fibers := ShaderMaterial.new()
	fibers.shader = GUARD
	fibers.set_shader_parameter("hair",HAIR)
	fibers.set_shader_parameter("coat",COAT)
	guard.material_override = fibers
	guard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skeleton = model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	_pelvis = _skeleton.find_bone("Pelvis")
	_spine = _skeleton.find_bone("Spine")
	_chest = _skeleton.find_bone("Chest")
	_neck = _skeleton.find_bone("Neck")
	_head = _skeleton.find_bone("Head")
	_jaw = _skeleton.find_bone("Jaw")
	_ears = Vector2i(_skeleton.find_bone("EarL"), _skeleton.find_bone("EarR"))
	for prefix: String in ["ForeL","ForeR","HindL","HindR"]:
		var hip := _skeleton.find_bone(prefix+"Upper")
		var knee := _skeleton.find_bone(prefix+"Lower")
		var paw := _skeleton.find_bone(prefix+"Paw")
		var thigh := _skeleton.get_bone_rest(knee).origin
		var shin := _skeleton.get_bone_rest(paw).origin
		var rest_upper := atan2(-thigh.z,-thigh.y)
		var rest_lower := atan2(-shin.z,-shin.y)
		_legs.append({"hip":hip, "knee":knee, "paw":paw, "thigh":Vector2(thigh.y,thigh.z).length(),
			"parent":_skeleton.get_bone_parent(hip), "origin":_skeleton.get_bone_rest(hip).origin,
			"shin":Vector2(shin.y,shin.z).length(), "rest_x":thigh.x+shin.x, "rest_upper":rest_upper, "rest_knee":rest_lower-rest_upper,
			"anchor":_skeleton.get_bone_global_rest(paw).origin})
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.45,3.65)
	_shadow.mesh = plane
	_contact.shader = preload("res://characters/visuals/contact.gdshader")
	_contact.set_shader_parameter("animal",true)
	_shadow.material_override = _contact
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)
	_shadow.position.y = .012
	_animate(0.0)

func reset_pose() -> void:
	_phase = 0.0
	striking_paw = 0
	_brace = 0.0
	head_lead = 0.0
	_look_ahead = 0.0
	_bank = 0.0
	_speed = 0.0
	_pace = 0.0
	_pose = "idle"
	_coil = 0.0
	_gape = 0.0
	fishing = false
	_feeding = 0.
	_ear_fold = 0.0
	_swipe = 0.0
	_flinch = 0.0
	_chest_lag = 0.0
	_head_lag = 0.0
	_hind_load = 0.0
	_collapse = 0.0
	_rush = 0.0
	_stagger = 0.0
	_recoil = 0.0
	_recoil_side = 1.0
	_high_hit = 0.0
	_wounded = 0.0
	_favour = 0.0
	_plant = 0.0
	_rise = 0.
	_call = 0.
	breath_offset = 0.0
	_landing = 0.0
	_age = 0.0
	_previous_yaw = atan2(global_basis.z.x, global_basis.z.z)
	_tracked = false
	if _skeleton:
		_animate(0.0)

func startle_from_light(side: float = 1.0) -> void:
	_flinch = 1.0
	_recoil_side = signf(side) if absf(side) > .05 else _recoil_side
	_high_hit = 0.0

func recoil_from(side: float, height: float, loss: float) -> void:
	startle_from_light(side)
	_high_hit = smoothstep(0.7,1.35,height)
	_wounded = clampf(loss,0.0,1.0) * _recoil_side

func set_motion(speed: float) -> void:
	_speed = maxf(speed,0.0)
	_tracked = false

func travel(distance: float, delta: float) -> void:
	_speed = maxf(distance,0.0)/maxf(delta,0.001)
	_phase = fposmod(_phase+distance/_stride_length(),1.0)
	_tracked = true

func set_pose(pose: String, weight: float = 1.0) -> void:
	_pose = pose
	_weight = clampf(weight,0.0,1.0)

func _stride_length() -> float:
	# Keep the paws inside their reach until the end of stance.
	return stride_scale * lerpf(1.78,2.85,smoothstep(2.2,5.6,_speed))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not _tracked:
		_phase = fposmod(_phase+_speed*delta/_stride_length(),1.0)
	_animate(delta)

func _rotate(bone: int, pitch: float, yaw: float = 0.0, roll: float = 0.0) -> void:
	_skeleton.set_bone_pose_rotation(bone,Quaternion.from_euler(Vector3(pitch,yaw,roll)))

func mouth() -> Transform3D:
	var held := Transform3D(Basis.IDENTITY, Vector3(0,1.006,-1.293))
	var joint := _skeleton.get_bone_global_pose(_head)
	return _skeleton.global_transform*joint*_skeleton.get_bone_global_rest(_head).affine_inverse()*held

func _expression(delta: float, recoil: float) -> void:
	var cycle := _age * (6.1 - weight_shift) + breath_offset
	var pant := (0.055+0.048*sin(cycle))*_pace + _rush*0.068
	var snarl := .58*_call + 0.19*_plant + 0.49*_coil + 0.38*_swipe + 0.22*_stagger + 0.25*recoil
	var opening := minf(0.57, pant + snarl) * (1.0-_collapse) + 0.078*_collapse
	if fishing: opening = .43+_feeding*.101*sin(_age*15.65)
	_gape = lerpf(_gape,opening,1.0-exp(-delta*(16.0 if opening>_gape else 9.0)))
	_rotate(_jaw,-_gape,(0.017*sin(cycle)+0.029*_recoil)*_gape)
	var flat := clampf(.73*_call+0.65*_coil+_swipe+recoil+_collapse+0.33*_rush,0.0,1.0)
	_ear_fold = lerpf(_ear_fold,flat,1.0-exp(-delta*14.0))
	for ear in 2:
		var side := 1.0 if ear == 0 else -1.0
		var twitch := smoothstep(.971,1.0,cos(cycle*.38+float(ear)*1.6))
		var turn := maxf(0.0, _look_ahead*side)
		_rotate(_ears[ear],_ear_fold*.69 + .23*twitch + .14*turn,
			side*(.42*turn+.24*twitch),side*(.35*_ear_fold + .06*turn))

func _animate(delta: float) -> void:
	_age += delta
	var ease := 1.0-exp(-delta*14)
	_feeding = lerpf(_feeding,float(_pose=="feed" and fishing),1.-exp(-delta*6.92))
	_pace = lerpf(_pace,smoothstep(0.02,0.70,_speed),ease)
	# Blend the running gait in over several frames. An obstruction can stop
	# translation in one frame but the bear still has to absorb its weight.
	var rushing := _pose in ["charge", "rush", "attack"]
	var drive := maxf(smoothstep(2.2, 5.6, _speed), .87 if rushing else 0.0)
	_rush = lerpf(_rush, drive, 1.0-exp(-delta*11.0))
	var sprint := _rush * _pace
	var stride := _stride_length()/maxf(.01,global_basis.get_scale().z)
	var stance := lerpf(.52,.32,sprint)
	var swing := sin(_phase*TAU)
	var forward := -global_basis.z
	var yaw := atan2(-forward.x,-forward.z)
	if _age <= delta: _previous_yaw = yaw
	var rate := wrapf(yaw - _previous_yaw, -PI, PI) / maxf(delta,0.001)
	_previous_yaw = yaw
	_bank = lerpf(_bank,clampf(rate*0.15,-1,1)*_pace,1-exp(-9.0*delta))
	var coil_target := smoothstep(.08,.8,_weight) if _pose == "windup" else 0.0
	var swipe_target := _weight if _pose == "attack" else 0.0
	# Don't drop the loaded paw back to neutral between wind-up and extension.
	if _pose == "attack":
		coil_target = _coil * (1.0 - smoothstep(.05,.62,swipe_target))
	# Sink onto the hocks, lift the shoulders, then catch the weight
	# on the forelegs. The planted hind paws stay in world space.
	var warning := _weight if _pose=="challenge" else 0.
	var up := smoothstep(.074,.41,warning)*(1.-smoothstep(.565,.88,warning))
	var load_up := smoothstep(.0,.11,warning)*(1.-smoothstep(.11,.24,warning))
	var catch := smoothstep(.81,.928,warning)
	_rise = lerpf(_rise,up,1.-exp(-delta*23.))
	_call = lerpf(_call,smoothstep(.22,.40,warning)*(1.-smoothstep(.51,.68,warning)),ease)
	_plant = lerpf(_plant,_weight if _pose=="plant" else .62*load_up+catch,ease)
	_coil = lerpf(_coil,coil_target,1.0-exp(-delta*(13.0 if swipe_target>0.0 else 9.0)))
	var recovering := _swipe > swipe_target
	_swipe = lerpf(_swipe,swipe_target,1.0-exp(-delta*(11.0 if recovering else 26.0)))
	_landing = maxf(_landing * exp(-delta*9.0), (_swipe-swipe_target) if recovering else 0.0)
	_stagger = lerpf(_stagger, _weight if _pose=="stagger" else 0.0, ease)
	_collapse = lerpf(_collapse,1.0 if _pose=="defeat" else 0.0,1.0-exp(-delta*6.8))
	_flinch = maxf(0.0,_flinch-delta*2.7)
	var breathing := (1.0-_collapse)*(1.0-_pace)*sin(_age*2.2+breath_offset)
	# A new hit keeps the existing recoil rather than resetting the neck to rest.
	_recoil = lerpf(_recoil, _flinch*_flinch*_recoil_side, 1.0-exp(-delta*25.0))
	var recoil := absf(_recoil)
	_favour = lerpf(_favour, _wounded * (1.0-_collapse), 1.0-exp(-delta*6.0))
	var limp := _favour * (0.62 + 0.38*swing*_pace)
	var load := pow(maxf(0.0,cos(2.0*TAU*_phase-0.73)),2.0)*_pace
	# The shoulders absorb the forepaw strike first. The neck trails the chest,
	# then the hindquarters take the load as the animal settles back on all fours.
	var impact := (_landing+.45*load+.57*_stagger)*(1.-_collapse)
	_chest_lag = lerpf(_chest_lag,impact,1.-exp(-delta*23.))
	_head_lag = lerpf(_head_lag,_chest_lag,1.-exp(-delta*10.))
	_hind_load = lerpf(_hind_load,_head_lag,1.-exp(-delta*7.))
	var hand := 1.0 if striking_paw==0 else -1.0
	# Push off the opposite shoulder. The weight stays forward a moment
	# after contact before the heavy front end rocks back onto four feet.
	_brace = lerpf(_brace,_swipe,1.0-exp(-delta*12.0/weight_shift))
	var lash := sin(PI*_swipe)*(0. if recovering else 1.)
	var twist := hand*(.18*_coil-.254*_swipe-.046*_brace+.087*_call)
	var dip := .058*_pace+.026*_coil+.12*_collapse+.055*_stagger+.052*_landing+.069*_hind_load
	dip += .14*_plant + .045*absf(limp) + .085*recoil*(1.0-_high_hit)
	var bound := -cos(TAU*_phase-0.63)*sprint
	var bounce := .045*bound + .021*sin(2.0*TAU*_phase)*_pace - .044*weight_shift*load
	var planting := terrain.active>0. and _pose!="defeat" and water_offset<=0.001
	if planting:
		terrain.support(self,stride_scale,delta)
	elif terrain.tracking():
		terrain.reset()
	var rest := _skeleton.get_bone_rest(_pelvis).origin
	_skeleton.set_bone_pose_position(_pelvis,rest + Vector3(.044*swing*_pace+hand*(.095*_coil-.052*_brace)+.11*_recoil+.065*limp,
		terrain.rise+.009*breathing-dip+bounce+.209*_rise,.245*_rise+.145*_coil-.16*_swipe-.061*_brace+.095*recoil+.18*_plant))
	_rotate(_pelvis,terrain.tilt+.945*_rise+.067*_coil+.037*lash+.017*swing*_pace, .033*swing*_pace, .049*swing*_pace-.09*hand*_coil)
	_rotate(_spine,.14*_rise+.058*bound-.033*_coil+.075*_swipe-.055*_collapse+.125*(_hind_load-_chest_lag), -.05*swing*_pace+.49*twist)
	_rotate(_chest,.12*_rise+.066*bound+.12*_coil-.052*_swipe-.052*load-.06*_landing-.098*_chest_lag+.08*recoil-.1*_plant-.191*_feeding,
		.77*twist+.12*_bank-.199*smoothstep(.76,1.,_collapse)*fall_side,.86*twist+.12*_bank+.065*swing*_pace*weight_shift-.2*_recoil-.1*limp)
	_look_ahead = lerpf(_look_ahead, head_lead*(1.0-_collapse), 1.0-exp(-delta*10.0))
	var tracking := .062*sin(_age*1.09+breath_offset)*(1.0-_pace)*(1.0-_collapse)+_look_ahead*0.54
	_rotate(_neck,-.55*_rise+.195*wading-.116*_head_lag+.026*breathing+.054*swing*_pace-.053*_coil+.081*_swipe-.14*_rush+.18*_stagger-.546*_feeding,
		tracking-.53*twist-.35*_recoil+.20*_bank-(.47+.28*smoothstep(.71,1.,_collapse))*_collapse*fall_side,.13*_recoil)
	_rotate(_head,-.73*_rise+.145*_call+.19*(_chest_lag-_head_lag)-.015*breathing-.028*swing*_pace+(.10+.26*_high_hit)*recoil+.10*_rush-.10*_collapse+.22*_coil-_feeding*(.21+.047*sin(_age*15.65)),
		tracking*.5-.32*twist-.074*_collapse*fall_side,hand*.07*_coil-.047*swing*_pace-.22*_collapse*fall_side)
	_expression(delta,recoil)
	var pressure := Vector4.ZERO
	# Both forelegs share the chest, both hind legs share the pelvis.
	var chest := _skeleton.get_bone_global_pose(_legs[0].parent).affine_inverse()
	var hips := _skeleton.get_bone_global_pose(_legs[2].parent).affine_inverse()
	# Aim each paw at the patch it will support halfway through the step.
	# Turning sweeps the shoulders and haunches in opposite directions.
	var falling := _pose=="defeat"
	var floor_axis := basis.transposed().y.normalized() if falling else Vector3.UP
	var ground_y := position.y/maxf(scale.y,.001)+water_offset if falling else 0.
	var arc_rate := clampf(_bank*global_basis.z.length() / (.15*maxf(1.0,_speed)), -.78, .78)
	for i in _legs.size():
		var fore := i < 2
		var side := 0.0 if i%2==0 else 1.0
		var delay := lerpf(side*.5,side*.14,sprint)
		if not fore:
			delay += lerpf(.19,.55,sprint)
		var cycle := fposmod(_phase+delay,1.0)
		var step_weight := _pace * (1.0 - _collapse)
		if i == striking_paw:
			# Keep the raised paw out of the walking cycle until the swipe is spent.
			step_weight *= 1.0 - smoothstep(0.0, .55, _coil+_swipe)
		var track := Stride.paw(cycle,stance,stride,sprint,fore)*step_weight
		var offset := Vector2(track.x,track.y)
		if fore: offset.y *= 1.+.74*wading
		var paw_roll := track.z
		var anchor: Vector3 = _legs[i].anchor
		# The rear paws pass inside the forelegs as the stride gathers.
		var gather := smoothstep(0.,.35,sprint)
		var track_width := (.089 if fore else -.072) * gather
		anchor.x += signf(anchor.x) * track_width * step_weight
		anchor.z += (-.055 if fore else .055) * step_weight
		var target := anchor + Vector3(-_bank*offset.y*0.32,offset.y,-offset.x)
		if absf(arc_rate) > .001:
			# Short arc from this pose to mid-stance, bounded below half a radian.
			var angle := arc_rate * offset.x
			var along := 1.0 - angle*angle/6.0
			var across := angle * along
			var inset := angle * angle * .5
			target.x += anchor.z*across - anchor.x*inset - offset.x*angle*.5
			target.z += offset.x*(1.0-along) - anchor.x*across - anchor.z*inset
		if i == striking_paw:
			# Recover low over the snow instead of retracing the raised swing.
			var arc := sin(_swipe*PI) * (0.12 if recovering else 1.0)
			var lift := .747*_coil*(1.0-_swipe)+.880*_swipe+.323*arc
			target += Vector3(hand*(-.239*_coil-.261*arc+.324*_swipe),lift,-.21*_coil-1.153*_swipe-.184*arc)
			paw_roll += .32*_coil-.13*_swipe+.28*arc
		elif fore:
			target.y = lerpf(target.y,anchor.y,smoothstep(.43,.88,_swipe))
		if fore and _rise>.001:
			var free := 1. if i==striking_paw else 0.
			target.x += signf(anchor.x)*(.097+.056*free)*_rise
			target.y += (1.238+.15*free*_call)*_rise
			target.z += (.395-.218*free*_call)*_rise
			paw_roll -= (.99-.24*free)*_rise
		if fore and _recoil * anchor.x < 0:
			# The struck side briefly unloads while the opposite shoulder braces.
			target.y += .18*recoil*(1.0-_swipe)
			target.z += .14*recoil
		if falling:
			var lower_side := (side-.5)*fall_side > 0
			target.y += (.072 if lower_side else .226)*_collapse
			target.z += ((-.24 if lower_side else .12) if fore else (-.11 if lower_side else -.32))*_collapse
			paw_roll += (.26 if fore else -.29)*_collapse
			if lower_side:
				# As the body rolls, local Y becomes horizontal. Aim the lower
				# paw at the resting plane in the new frame throughout the fall.
				var level := lerpf(.162,.132,absf(floor_axis.x)) if fore else lerpf(.185,.101,floor_axis.x*floor_axis.x)
				level += .016*sin(absf(floor_axis.x)*PI)
				target += floor_axis*(level-ground_y-target.dot(floor_axis))*smoothstep(.0,.37,_collapse)
			else:
				target.x += .474*fall_side*smoothstep(.68,1.,_collapse)
		var grade := 0.
		if planting:
			grade = terrain.offset(target,i)
			target.y+=grade
		_place_leg(_legs[i],target,paw_roll,-1.0 if fore else 1.0,chest if fore else hips)
		_contact.set_shader_parameter(PAW_UNIFORMS[i],Vector2(target.x,target.z-.10))
		pressure[i] = 1.0-smoothstep(.02,.25,target.y-grade-float(_legs[i].anchor.y))
	_foot_load = pressure
	_contact.set_shader_parameter("footfall",pressure)
	_contact.set_shader_parameter("collapse", _collapse)
	if absf(_rise-_lift_shadow)>.016 or (_rise<.001 and _lift_shadow>0.):
		_lift_shadow = _rise if _rise>=.001 else 0.
		_contact.set_shader_parameter("torso",Vector2(.06+.702*_lift_shadow,1./(1.6-.521*_lift_shadow)))
	if falling: _shadow.basis = basis.orthonormalized().transposed()
	elif _shadow.basis != Basis.IDENTITY: _shadow.basis = Basis.IDENTITY
	# Keep the soft contact patch horizontal and touching the snow during a roll.
	var projected := Vector3(.24*fall_side*absf(sin(rotation.z)), .012, 0.0) * scale
	_shadow.position = transform.affine_inverse() * projected

func _place_leg(leg: Dictionary, target: Vector3, roll: float, bend: float, inverse: Transform3D) -> void:
	var hip: int = leg.hip
	var offset: Vector3 = inverse * target - leg.origin
	# Rotate the entire hinge plane about the shoulder before solving in that plane.
	var span := Vector2(offset.x,offset.y).length_squared()
	var rest: float = leg.rest_x
	var down := sqrt(maxf(.001, span-rest*rest))
	var lateral := atan2(offset.x,-offset.y)-atan2(rest,down)
	var angles := Stride.joint_angles(-offset.z,down,leg.thigh,leg.shin,bend)
	var pitch := Quaternion(Vector3.RIGHT,angles.x-float(leg.rest_upper))
	_skeleton.set_bone_pose_rotation(hip, Quaternion(Vector3.BACK,lateral)*pitch)
	_rotate(leg.knee,angles.y-float(leg.rest_knee))
	var ankle_basis := _skeleton.get_bone_global_pose(leg.knee).basis
	_skeleton.set_bone_pose_rotation(leg.paw,ankle_basis.get_rotation_quaternion().inverse()*Quaternion(Vector3.RIGHT,roll))
