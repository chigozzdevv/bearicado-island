extends "res://characters/visuals/bear.gd"
## The existing skinned grizzly and contact-foot rig, shared by the whole pack.
const Sculpt:=preload("res://characters/visuals/mesh.gd")
const Frost:=preload("res://raids/night/pack/frost.gd")
var _frost: Frost
var shape := preload("res://raids/night/pack/shape.gd").new()
var _tufts: MeshInstance3D
var _hide_mesh: MeshInstance3D
var _eyes: Node3D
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
static var _eye_mesh:ArrayMesh

static func _sockets() -> ArrayMesh:
	# Two lids, tapered at the tear ducts, share one surface on the head.
	var points := PackedVector3Array()
	var coords := PackedVector2Array()
	var faces := PackedInt32Array()
	const ROW := 13
	for side: float in [-1.,1.]:
		for j in 7:
			var v := j/3.-1.
			for i in ROW:
				var u := i/6.-1.
				var curve := sqrt(maxf(.003,1.0-u*u))
				var x := .111+u*.021
				var y := 1.324+u*.0035+v*curve*(.012 if v<0. else .0108)
				var seam := 1.168-.005*u+.006*maxf(0.,v)+.004*maxf(0.,-u)
				var depth := seam+.011*(1.-v*v)*curve
				points.append(Vector3(side*x,y,-depth))
				coords.append(Vector2(u*side,v))
				if i>0 and j>0:
					var k := points.size()-1
					faces.append_array(PackedInt32Array([k-ROW-1,k-ROW,k,k-ROW-1,k,k-1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = faces
	var eyes := ArrayMesh.new()
	eyes.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return eyes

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
	if _eye_mesh==null: _eye_mesh = _sockets()
	var pupils := MeshInstance3D.new()
	pupils.mesh = _eye_mesh
	pupils.material_override = _eye_material
	pupils.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eyes.add_child(pupils)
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
	_coat.set_shader_parameter("scars",float(clampi(2+scars,2,5)) if kind=="old_red" else 0.)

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
	_eyes.position.y = 1.324 * (1.0-_eyes.scale.y)
	var toward := _eyes.global_basis.orthonormalized().transposed()*(viewer-_eyes.to_global(Vector3(0,1.324,-1.16)))
	var eye_dir := toward.normalized()
	var glint := facing * smoothstep(3.,54.,distance) if eyeshine else 0.
	_eye_material.set_shader_parameter("focus",Vector4(eye_dir.x,eye_dir.y,glint,1.-shut))
