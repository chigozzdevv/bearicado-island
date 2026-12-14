extends "res://characters/visuals/bear.gd"
## The existing skinned grizzly and contact-foot rig, shared by the whole pack.
const Sculpt:=preload("res://characters/visuals/mesh.gd")
const Frost:=preload("res://raids/night/pack/frost.gd")
var _frost: Frost
var shape := preload("res://raids/night/pack/shape.gd").new()
const SCAR_CURVE:=[Vector2(.090,1.342),Vector2(.128,1.372),Vector2(.163,1.402),Vector2(.189,1.432),Vector2(.212,1.437)]
# Surface depths measured on the brow; the parallel knife-edge ridges stay on the skin as it deforms.
const BROW_DEPTHS:=[
	[-1.197,-1.181,-1.159,-1.142,-1.119],
	[-1.201,-1.177,-1.154,-1.126,-1.102],
	[-1.197,-1.172,-1.147,-1.110,-1.088],
	[-1.194,-1.165,-1.130,-1.099,-1.072],
	[-1.189,-1.156,-1.116,-1.085,-1.037]
]
var _tufts: MeshInstance3D
var _hide_mesh: MeshInstance3D
var _eyes: Node3D
var _marks: Node3D
var _eye_material:=ShaderMaterial.new()
var _elapsed:=0.0
var pose_slot := 0
var _kind:=""
var _scars:=0
var eyeshine := true
var _coat: ShaderMaterial
var _mark_joint := -1
var _mark := Vector3.ZERO
var _spread := 0.0
var _soaked := 0.
static var _eye_mesh:SphereMesh

func _ready() -> void:
	super._ready()
	shape.fit(_skeleton)
	set_process(false)
	_tufts=find_child("GuardHair",true,false) as MeshInstance3D
	_hide_mesh=find_child("Grizzly",true,false) as MeshInstance3D
	_coat = _hide_mesh.material_override
	_tufts.hide()
	_hide_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hide_mesh.lod_bias = 0.32 if OS.has_feature("mobile") else 1.25
	var attachment:=BoneAttachment3D.new()
	attachment.bone_name="Head"
	_skeleton.add_child(attachment)
	var face:=Node3D.new()
	attachment.add_child(face)
	face.transform=_skeleton.get_bone_global_rest(_head).affine_inverse()
	_eyes=Sculpt.joint(face,Vector3.ZERO,"Eyeshine")
	_eye_material.shader=preload("res://characters/visuals/grizzly-eye.gdshader")
	if _eye_mesh==null:
		_eye_mesh=SphereMesh.new()
		_eye_mesh.radius=.018
		_eye_mesh.height=.031
		_eye_mesh.radial_segments = 8 if OS.has_feature("mobile") else 16
		_eye_mesh.rings = 3 if OS.has_feature("mobile") else 7
	for side:float in [-1,1]:
		var pupil:=MeshInstance3D.new()
		pupil.mesh=_eye_mesh
		pupil.material_override=_eye_material
		pupil.position=Vector3(side*.111,1.325,-1.186)
		pupil.rotation.y = -side * .34
		pupil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_eyes.add_child(pupil)
	_marks=Sculpt.joint(face,Vector3.ZERO,"OldWounds")
	_frost = Frost.new()
	add_child(_frost)
	_frost.prepare(_skeleton.get_bone_global_rest(_head))
	_skin("cub",0)

func _skin(kind:String, scars:int) -> void:
	if _kind==kind and _scars==scars:return
	_kind=kind
	_scars=scars
	var tint := Color("#ffd3ad") if kind == "old_red" else (Color("#d5b79b") if kind == "cub" else Color.WHITE)
	_tufts.material_override.set_shader_parameter("tint", tint)
	_coat.set_shader_parameter("tint",tint)
	for child in _marks.get_children():
		_marks.remove_child(child)
		child.queue_free()
	if kind=="old_red":
		var brush:=Sculpt.new()
		for i in clampi(2+scars,2,5):
			var ridge:Array[Vector3]=[]
			for j in SCAR_CURVE.size():
				var shape:Vector2=SCAR_CURVE[j]
				ridge.append(Vector3(shape.x+i*.008,shape.y+i*.018,BROW_DEPTHS[i][j]))
			brush.strand(_marks,ridge,.010,Color("#c6a090"))
		brush.bake()

func exposure(weather:String) -> void:
	var snow:float={"storm":1.0,"red":.76,"frost":.44,"thaw":0.0}.get(weather,.2)
	_coat.set_shader_parameter("rime",snow)


func rumple(at: Vector3, amount: int) -> void:
	_mark_joint = shape.nearest_joint(at)
	_mark = _skeleton.get_bone_global_pose(_mark_joint).inverse()*at
	_spread = clampf(.13+amount*.0016,.14,.245)
	_follow_mark()


func _follow_mark() -> void:
	var spot := _skeleton.get_bone_global_pose(_mark_joint)*_mark
	_coat.set_shader_parameter("mark",Vector4(spot.x,spot.y,spot.z,_spread))


func enter_water(depth: float, raised := false) -> void:
	wading = depth
	water_offset = 0. if raised else .499*depth
	position.y = -water_offset*stride_scale
	if depth>.07 and depth>_soaked+.034:
		_soaked = depth
		_coat.set_shader_parameter("soaked",.16+.543*depth)

func dress(kind:String,scars:int) -> void:
	_soaked = 0.
	_coat.set_shader_parameter("soaked",0.)
	_elapsed=0.0
	_frost.clear()
	_mark_joint = -1
	_coat.set_shader_parameter("mark",Vector4.ZERO)
	_skin(kind,scars)
	weight_shift = 1.5 if kind == "old_red" else (0.62 if kind == "cub" else 1.0)
	reset_pose()
	shape.dirty=true

func fallen_shadow(_fallen: bool) -> void:
	_hide_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not OS.has_feature("mobile") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func tick_pose(delta:float, viewer:Vector3, visible_here:bool, nearby:bool) -> void:
	_elapsed+=delta
	var distance:=global_position.distance_squared_to(viewer)
	var detailed := visible_here and (nearby or distance < 92.0)
	var detail: int = get_viewport().get_meta(&"graphics_mode",2)
	var mobile := OS.has_feature("mobile")
	_tufts.visible = detailed and detail == 2 and not mobile
	if mobile and detail == 0:
		# Spread the leg solves over consecutive physics ticks. Each rig still
		# advances by the full time since its last pose.
		var period := (2 if detailed else 3) if visible_here else 10
		if (Engine.get_physics_frames()+pose_slot) % period != 0 and _elapsed < 0.16: return
	else:
		var frame := 1.0 / 60.0 if detailed and not mobile else (1.0 / 30.0 if visible_here else 0.16)
		if visible_here and not detailed and detail==0: frame = 0.05
		if _elapsed<frame: return
	_animate(_elapsed)
	shape.dirty=true
	if _mark_joint>=0: _follow_mark()
	_frost.advance(self,visible_here,distance)
	_elapsed=0.0
	var gaze:=viewer-global_position
	gaze.y=0
	var front:=(-global_basis.z).normalized().dot(gaze.normalized())
	_eyes.visible = visible_here and front > -.15 and distance < (90.0 if mobile and detail == 0 else 450.0)
	if not _eyes.visible: return
	var facing:=clampf((front-.37)*1.59,0,1)
	var blink := smoothstep(.956, 1., cos(_age*1.73+float(get_instance_id()%19)))
	var shut := maxf(_collapse, maxf(.65*absf(_recoil), blink*(1.0-_swipe)))
	_eyes.scale.y = 1.0 - .91*shut
	_eyes.position.y = 1.325 * (1.0-_eyes.scale.y)
	_eye_material.set_shader_parameter("glint", facing * smoothstep(3.0, 54.0, distance) if eyeshine else 0.0)
