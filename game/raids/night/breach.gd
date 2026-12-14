extends RefCounted
## Reuse the board contacts and pile contours baked in art/tools/collapse.gd.
const TIMBER := preload("res://raids/night/timber.res")
const Footing := preload("res://world/footing.gd")
const RATE := 30.
var _keys: Array
var _pieces: Array[Node3D]
var _from: Array[Transform3D]
var _support: AnimatableBody3D
var _anchor: Transform3D
var _motion: Tween
var _tint: MultiMeshInstance3D
var _boxes: Array[AABB] = []
var _footprints := PackedInt32Array()


static func rest(post: String,pieces: Array[Node3D]) -> void:
	var keys: Array = TIMBER.get_meta(post)
	for i in pieces.size():
		pieces[i].transform = keys[keys.size()-pieces.size()+i]


func break_open(host: Node3D, post: String, pieces: Array[Node3D], starts: Array[Transform3D]) -> void:
	_keys = TIMBER.get_meta(post)
	_pieces = pieces
	_from = starts
	var base: Node3D = pieces[0].get_parent()
	_anchor = host.global_transform.affine_inverse() * base.global_transform
	_support = AnimatableBody3D.new()
	_support.name = "FallenTimber"
	_support.collision_layer = Footing.STEP
	_support.collision_mask = 0
	_support.set_meta("footing","boards")
	var surface := CollisionShape3D.new()
	surface.shape = TIMBER.get_meta(post+"_floor")
	_support.add_child(surface)
	_support.transform = _anchor.translated(Vector3.DOWN*.55)
	host.add_child(_support)
	_contacts(host)
	var length := float(_keys.size()/pieces.size()-1)/RATE
	if starts.is_empty():
		_drop(length)
		return
	_drop(0.)
	_motion = host.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.tween_method(_drop,0.,length,length)


func _drop(t: float) -> void:
	var count := _pieces.size()
	var k := t*RATE
	var frame := mini(floori(k),_keys.size()/count-2)
	var fraction := k - float(frame)
	for i in count:
		var j := frame*count+i
		var pose: Transform3D = _keys[j].interpolate_with(_keys[j+count],fraction)
		# Enter from the actual bend just before the joint gave way.
		if t < .26:
			var start: Transform3D = _from[i] * _keys[i].affine_inverse() * pose
			pose = start.interpolate_with(pose,smoothstep(.0,.26,t))
		_pieces[i].transform = pose
		if _footprints[i] >= 0: _shade(_footprints[i],pose)
	if t<=.86 or _from.is_empty():
		var height := .55*(1.-smoothstep(.24,.75,t))
		_support.transform = _anchor.translated(Vector3.DOWN*height)


func _contacts(host: Node3D) -> void:
	var decal := PlaneMesh.new()
	decal.size = Vector2.ONE
	var soft := ShaderMaterial.new()
	soft.shader = preload("res://characters/visuals/contact.gdshader")
	decal.material = soft
	var shadows := MultiMesh.new()
	shadows.transform_format = MultiMesh.TRANSFORM_3D
	shadows.use_colors = true
	shadows.mesh = decal
	for part in _pieces:
		var mesh: MeshInstance3D = part if part is MeshInstance3D else part.get_node("Mesh")
		var box := mesh.get_aabb()
		if (part.transform * box).get_longest_axis_size() < .15:
			_footprints.append(-1)
		else:
			_footprints.append(_boxes.size())
			_boxes.append(box)
	shadows.instance_count = _boxes.size()
	_tint = MultiMeshInstance3D.new()
	_tint.multimesh = shadows
	_tint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tint.transform = _anchor
	host.add_child(_tint)


func _shade(index: int, pose: Transform3D) -> void:
	var size := _boxes[index].size
	var center := pose*_boxes[index].get_center()
	var weight := .87-.76*smoothstep(.08,1.12,center.y)
	var along := pose.basis.y*size.y if size.y>size.x else pose.basis.x*size.x
	along.y = 0.
	center.y = .008-_anchor.origin.y
	var shadow := Basis(Vector3.UP,atan2(along.x,along.z) if not along.is_zero_approx() else 0.)
	var spread := minf(size.x*pose.basis.x.length(),size.y*pose.basis.y.length())
	if spread<.075: weight = 0.
	shadow.x *= spread+.4
	shadow.z *= along.length()*1.23+.46
	_tint.multimesh.set_instance_transform(index,Transform3D(shadow,center))
	_tint.multimesh.set_instance_color(index,Color(1,1,1,weight))


func jolt(host: Node3D, parts: Array[Node3D], force: float) -> void:
	_pieces = parts
	_from = []
	for part in parts: _from.append(part.transform)
	_motion = host.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.tween_method(_shake.bind(clampf(force,.065,.28)),0.,1.,.34)


func _shake(t: float, force: float) -> void:
	var load := -.37*force*sin(2.6*PI*t)*pow(1.-t,2.)
	var tilt := Transform3D(Basis(Vector3.RIGHT,load),Vector3.ZERO)
	for i in _pieces.size(): _pieces[i].transform = tilt * _from[i]


func stop() -> void:
	if _motion: _motion.kill()
	if is_instance_valid(_tint): _tint.queue_free()
	if is_instance_valid(_support):
		_support.collision_layer = 0
		_support.queue_free()
