extends RefCounted
## At less than roughly forty screen pixels, use the same moving joints
## inside a single coloured mesh. Loads and hand props stay independent.

static var _form: ArrayMesh
var _bones: Array[Node3D] = []
var _offsets: Array[Transform3D] = []
var _colors: Array[Color] = []
var _detail: Array[GeometryInstance3D] = []
var _outline := MultiMeshInstance3D.new()
var _buffer := MultiMesh.new()
var active := false
var _quality := 2


func _part(bone: Node3D, at: Vector3, size: Vector3, dye: Color) -> void:
	_bones.append(bone)
	_offsets.append(Transform3D(Basis.from_scale(size),at))
	_colors.append(dye)


func dress(person, coat: Color, patch: Color, scarf: Color, skin: Color, style: String) -> void:
	var chest: Node3D = person._body
	var head: Node3D = person._head
	for item: GeometryInstance3D in person.find_children("*","GeometryInstance3D",true,false):
		if item.visible and item is not CPUParticles3D: _detail.append(item)
	_part(chest,Vector3(0,.325,0),Vector3(.456,.56,.331),coat)
	_part(chest,Vector3(0,.026,.008),Vector3(.491,.469,.36),coat)
	_part(chest,Vector3(0,.136,.004),Vector3(.467,.093,.37),person.LEATHER)
	_part(chest,Vector3(0,.581,-.014),Vector3(.338,.16,.32),scarf)
	_part(head,Vector3(0,.076,-.014),Vector3(.185,.211,.193),skin.darkened(.13))
	_part(head,Vector3(0,.096,-.103),Vector3(.115,.023,.013),skin.darkened(.49))
	_part(chest,Vector3(0,.309,-.159),Vector3(.028,.388,.043),patch)
	if style == "hood":
		_part(head,Vector3(0,.086,.055),Vector3(.321,.352,.26),patch)
		_part(head,Vector3(0,.212,-.03),Vector3(.28,.11,.162),person.LINEN)
		for side in [-.11,.11]:
			_part(head,Vector3(side,.085,-.067),Vector3(.072,.264,.098),person.LINEN)
	else:
		var wool := Color("97462e") if person.identity == "Tova" else patch
		_part(head,Vector3(0,.177,0),Vector3(.215,.164,.25),wool)
		if style == "beard":
			_part(head,Vector3(0,.018,-.077),Vector3(.156,.109,.115),Color("75685b"))
		elif style == "plaits":
			for side in [-.095,.095]:
				_part(head,Vector3(side,.035,.01),Vector3(.048,.243,.101),Color("57382a"))
	if person._backpack:
		for side in [-.123,.123]:
			_part(chest,Vector3(side,.373,-.13),Vector3(.043,.445,.087),Color("8b613d"))
		_part(person._backpack,Vector3(0,-.038,.049),Vector3(.33,.412,.254),Color("575444"))
	var pants: Color = person.SOOT.lerp(Color("464638"),.47) if person.role=="runner" else person.SOOT
	for i in 2:
		_part(person._arms[i],Vector3(0,-.132,0),Vector3(.171,.427,.178),coat)
		_part(person._elbows[i],Vector3(0,-.115,0),Vector3(.142,.315,.148),coat)
		_part(person._elbows[i],Vector3(0,-.31,-.01),Vector3(.097,.17,.095),person.LEATHER)
		_part(person._legs[i],Vector3(0,-.228,0),Vector3(.168,.543,.205),pants)
		_part(person._knees[i],Vector3(0,-.157,0),Vector3(.147,.444,.157),pants)
		_part(person._boots[i],Vector3(0,.092,.002),Vector3(.144,.282,.15),person.LEATHER)
		_part(person._boots[i],Vector3(0,.017,-.059),Vector3(.164,.133,.3),person.LEATHER)
	if not _form: _form = _make_shape()
	_buffer.transform_format = MultiMesh.TRANSFORM_3D
	_buffer.use_colors = true
	_buffer.mesh = _form
	_buffer.instance_count = _bones.size()
	for i in _colors.size():
		_buffer.set_instance_color(i,_colors[i])
	_colors.clear()
	_outline.name = "DistantClothing"
	_outline.multimesh = _buffer
	_outline.custom_aabb = AABB(Vector3(-.8,-.25,-1),Vector3(1.6,2.4,2))
	_outline.hide()
	person.add_child(_outline)


func select(distance_squared: float, mode: int) -> void:
	if mode != _quality:
		_quality = mode
		# Simplify the folded garment surfaces independently of the face and props.
		for item in _detail:
			if item is MeshInstance3D and item.name == &"Mesh":
				item.lod_bias = 0.4 if mode == 0 else (0.72 if mode == 1 else 1.0)
	var limit := (16.0 if mode == 0 else 23.0) - (1.45 if active else 0.0)
	var use := mode < 2 and distance_squared > limit*limit
	if use == active: return
	active = use
	_outline.visible = use
	for item in _detail: item.visible = not use


func pose(inverse: Transform3D, index: int) -> Transform3D:
	return inverse*_bones[index].global_transform*_offsets[index]


func follow(person: Node3D) -> void:
	if not active: return
	var inverse := person.global_transform.affine_inverse()
	for i in _bones.size():
		_buffer.set_instance_transform(i,pose(inverse,i))


static func _make_shape() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 7
	var rings := [Vector2(-.5,.05),Vector2(-.31,.445),Vector2(.23,.5),Vector2(.46,.305),Vector2(.5,.05)]
	for row in rings.size():
		for j in SIDES:
			var a := j * TAU / SIDES
			var axis := Vector3(cos(a),0,sin(a))
			var radial: float = rings[row].y
			var y: float = rings[row].x
			surface.set_normal((axis + Vector3.UP*pow(absf(y)*2.0,4)*2.0*signf(y)).normalized())
			surface.add_vertex(axis*radial+Vector3.UP*y)
			if row == 0: continue
			var i := (row-1)*SIDES + j
			var k := (row-1)*SIDES + (j+1)%SIDES
			for corner in [i,k,i+SIDES,k,k+SIDES,i+SIDES]: surface.add_index(corner)
	var cloth := StandardMaterial3D.new()
	# Share the working yard’s vertex-colour material on the small distant silhouette.
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.roughness = 1.0
	cloth.metallic_specular = 0.0
	surface.set_material(cloth)
	return surface.commit()
