extends MultiMeshInstance3D
## One bounded batch follows the bear's pool lifetime. Each stamp is left at
## its own world transform, so a charging bear never drags its tracks along.
const FROST := preload("res://raids/night/pack/frost.gdshader")
const SNOW := preload("res://assets/textures/snow.jpg")
const NOSE := Vector3(0,1.137,-1.473)
const PRINT := 0.0
const POWDER := 1.0
const MIST := 2.0
var _mobile := OS.has_feature("mobile")
var _mist_socket: Transform3D
var _shade := ShaderMaterial.new()
var _count := 0
var _airborne := 0
var _last_swipe := 0.0
var _last_lung := 0.0
var _last_phase := 0.0
var _last_breath := -1.0
var _last_step := -1.0
var _close := false

func prepare(head_rest: Transform3D) -> void:
	name = "WinterTracks"
	top_level = true
	global_transform = Transform3D.IDENTITY
	_mist_socket = head_rest.affine_inverse() * Transform3D(Basis.IDENTITY,NOSE)
	_shade.shader = FROST
	_shade.set_shader_parameter("snow",SNOW)
	material_override = _shade
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 2.4
	var patch := PlaneMesh.new()
	patch.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.instance_count = 16 if _mobile else 44
	multimesh.mesh = patch
	clear()


func clear() -> void:
	_count = 0
	_airborne = 0
	_last_swipe = 0.0
	_last_lung = 0.0
	_last_phase = 0.0
	_last_breath = -1.0
	_last_step = -1.0
	_close = false
	multimesh.visible_instance_count = 0


func _emit(frame: Transform3D, kind: float, now: float, power: float, seed_value: float) -> void:
	var index := _count % multimesh.instance_count
	multimesh.set_instance_transform(index,frame)
	multimesh.set_instance_custom_data(index,Color(kind,now,power,seed_value))
	_count += 1
	multimesh.visible_instance_count = mini(_count,multimesh.instance_count)


func advance(actor: Node3D, on_screen: bool, distance_squared: float) -> void:
	if distance_squared > (64.0 if _mobile else 169.0):
		if _close: clear()
		return
	if not on_screen:
		# The bear may leave the frame while its tracks remain in view.
		if _close: _shade.set_shader_parameter("clock_time",actor._age)
		_airborne = 0
		_last_phase = actor._phase
		_last_swipe = actor._swipe
		return
	_close = true
	var now: float = actor._age
	_shade.set_shader_parameter("clock_time",now)
	if actor._pose == "defeat": return
	# Wait for the chest to crest, for a running stride, or for the swipe to
	# leave its windup. A blocked animal can't keep pumping out running breaths.
	var breath := sin(now*2.2+actor.breath_offset)
	var active: bool = actor._pace>0.5
	var exhale: bool = actor._swipe>0.28 and _last_swipe<=0.28
	var normal: bool = actor._phase<_last_phase if active else breath<_last_lung and _last_lung>0.97
	if distance_squared>1.6 and (exhale or (normal and now-_last_breath>(0.63 if active else 1.65))):
		var muzzle: Transform3D = actor._skeleton.global_transform * actor._skeleton.get_bone_global_pose(actor._head) * _mist_socket
		var speed: float = minf(6.5,actor._speed)
		_emit(muzzle,MIST,now,speed,1.0 if exhale else 0.0)
		_last_breath = now
	_last_swipe = actor._swipe
	_last_phase = actor._phase
	_last_lung = breath
	for i in 4:
		var load: float = actor._foot_load[i]
		var bit := 1<<i
		if load < 0.82: _airborne |= bit
		if load < 0.99 or (_airborne & bit)==0: continue
		_airborne &= ~bit
		if _mobile and i>=2: continue
		var heavy: bool = i==actor.striking_paw and actor._landing>0.01
		if not heavy and actor._speed<0.34: continue
		_touch(actor,i,now,heavy)


func _touch(actor: Node3D, index: int, now: float, heavy: bool) -> void:
	var ankle: Transform3D = actor._skeleton.global_transform * actor._skeleton.get_bone_global_pose(actor._legs[index].paw)
	var at := ankle * Vector3(0,0,-0.091)
	# Only project onto the snow shelf or the ice road. A timber bridge
	# absorbs a step without leaving a floating white imprint.
	var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.22,at-Vector3.UP*0.63,1|4)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<0.91: return
	var floor_body: Node3D = hit.collider
	var ice: bool = floor_body.get_meta("footing","")=="ice"
	if not ice and floor_body.name!="IslandCollision": return
	var up: Vector3 = hit.normal
	var right := actor.global_basis.x.slide(up).normalized()
	var turn := 0.085 if index%2==0 else -0.085
	var size: float = actor.scale.x
	var frame := Transform3D(Basis(right,up,right.cross(up)).rotated(up,turn).scaled(Vector3.ONE*size),
		hit.position+up*(0.035 if ice else 0.016))
	var force := 1.0 if heavy else clampf(0.31+float(actor._speed)*0.10,0.26,0.95)
	_emit(frame,PRINT,now,force,0.0 if index<2 else 1.0)
	if heavy or now-_last_step>(0.2 if _mobile else 0.087):
		_emit(frame,POWDER,now,force*(0.65 if ice else 1.0),-1.0 if index%2==0 else 1.0)
		_last_step = now
