extends Node3D
## A faceted short sword with swept brass quillons and an inlaid polar star.

const STEEL := 0.0
const BRASS := 1.0
const HIDE := 2.0
const ENAMEL := 3.0
const BRONZE := Color("9b7950")
const GOLD := Color("cfab73")
const PATINA := Color("675540")
const CHANNEL := Color("345651")
const LENGTH := 0.91
const SHADER := preload("res://characters/defender/blade.gdshader")

var view_model := false
var _surface := SurfaceTool.new()
var _material := ShaderMaterial.new()


func _init() -> void:
	_material.shader = SHADER


func _ready() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_steel()
	_quillon(-1.0)
	_quillon(1.0)
	_ring(0.077, 0.098, 0.043, 0.041, 0.57, GOLD, BRASS)
	_ring(-0.112, 0.076, 0.017, 0.020, 0.82, Color("49342b"), HIDE)
	for index in 12:
		var y := -0.106 + index * 0.015
		_wrap(y)
	_ring(-0.124,-0.108,0.022,0.022,0.84,GOLD,BRASS)
	_ring(-0.153,-0.124,0.018,0.030,0.85,BRONZE,BRASS)
	_ring(-0.171,-0.153,0.003,0.018,0.85,PATINA,BRASS)
	_ring(0.061,0.076,0.023,0.023,0.80,GOLD,BRASS)
	_badge()
	_material.set_shader_parameter("view_model", view_model)
	var blade := MeshInstance3D.new()
	blade.name = "ForgedSword"
	blade.mesh = _surface.commit()
	blade.material_override = _material
	blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blade)


func set_finish(id: String) -> void:
	_material.set_shader_parameter("finish", 2.0 if id == "ember" else (1.0 if id == "frost" else 0.0))


func set_season(thaw: bool, seeker: bool) -> void:
	_material.set_shader_parameter("thaw",thaw)
	_material.set_shader_parameter("seeker",seeker)


func set_energy(amount: float, slash: float) -> void:
	_material.set_shader_parameter("surge", amount)
	_material.set_shader_parameter("strike", slash)


func _steel() -> void:
	# Rows describe height, blade center, half-width and spine depth in model space.
	var rows: Array[Vector4] = [
		Vector4(0.097,0,0.030,0.009), Vector4(0.133,0,0.030,0.009),
		Vector4(0.149,0,0.041,0.0095), Vector4(0.198,0,0.040,0.0090),
		Vector4(0.233,0,0.035,0.0084), Vector4(0.405,0.000,0.032,0.0082),
		Vector4(0.622,0.005,0.030,0.0075), Vector4(0.764,0.013,0.026,0.0062),
		Vector4(0.841,0.022,0.021,0.0050), Vector4(0.876,0.029,0.013,0.0035),
		Vector4(LENGTH,0.040,0.00025,0.0002),
	]
	var widths := [-1.0,-0.74,-0.28,-0.10,0.0,0.10,0.28,0.74,1.0]
	var depths := [0.0,0.85,1.0,0.63,0.65,0.63,1.0,0.85,0.0]
	var tints := [Color("e0e1d8"),Color("969f9d"),Color("7b898a"),Color("384d52"),
		Color("4f6364"),Color("657778"),Color("bcc3be"),Color("eeeade")]
	for i in rows.size()-1:
		var a := rows[i]
		var b := rows[i+1]
		for j in widths.size()-1:
			for face: float in [-1.0,1.0]:
				var lo := Vector2(widths[j],depths[j]*face)
				var hi := Vector2(widths[j+1],depths[j+1]*face)
				var tint: Color = tints[j]
				var kind := STEEL
				if (j == 3 or j == 4) and i > 2 and i < 9:
					tint = Color("568279")
					kind = ENAMEL
				_quad(_facet(a,lo),_facet(a,hi),_facet(b,hi),_facet(b,lo),tint,kind,Vector3.BACK*face)
	# Tiny northward chevrons engraved on the wider base of the blade.
	for at: float in [0.16,0.175,0.19]:
		for side: float in [-1.0,1.0]:
			var end := Vector3(0.014*side,at-0.006,0.0096)
			var root := Vector3(0.0,at,0.0098)
			_quad(root + Vector3.UP*0.001, end, end-Vector3.UP*0.002, root-Vector3.UP*0.001, PATINA, BRASS, Vector3.BACK)


func _facet(row: Vector4, section: Vector2) -> Vector3:
	return Vector3(row.y+row.z*section.x,row.x,row.w*section.y)


func _quillon(side: float) -> void:
	# A curved, tapering casting with a bevel on each face.
	var rows: Array[Vector4] = [Vector4(0.000,0.099,0.022,0.018),Vector4(0.035,0.103,0.020,0.018),
		Vector4(0.067,0.100,0.016,0.014),Vector4(0.093,0.092,0.012,0.010),
		Vector4(0.114,0.095,0.008,0.007),Vector4(0.129,0.110,0.004,0.003),
		Vector4(0.134,0.119,0.001,0.001)]
	if side < 0.0:
		for j in rows.size():
			rows[j].y += rows[j].x*0.21
	var corners: Array[Vector2] = [Vector2(-0.74,1),Vector2(0.72,1),Vector2(1,0.48),
		Vector2(1,-0.45),Vector2(0.72,-1),Vector2(-0.74,-1),Vector2(-1,-0.48),Vector2(-1,0.48)]
	for i in rows.size()-1:
		for j in corners.size():
			var next := (j+1)%corners.size()
			var at := corners[j]
			var then := corners[next]
			var outside := Vector3(0,at.x+then.x,at.y+then.y).normalized()
			_quad(_wing(rows[i],at,side),_wing(rows[i],then,side),_wing(rows[i+1],then,side),_wing(rows[i+1],at,side),
				GOLD if j in [1,3,7] else BRONZE,BRASS,outside)


func _wing(row: Vector4, corner: Vector2, side: float) -> Vector3:
	return Vector3(row.x*side,row.y+row.z*corner.x,row.w*corner.y)


func _ring(bottom: float, top: float, r0: float, r1: float, ratio: float, tint: Color, kind: float) -> void:
	const SIDES := 16
	for n in SIDES:
		var a := n*TAU/SIDES
		var b := (n+1)*TAU/SIDES
		var outer := Vector3(cos(a)+cos(b),0,sin(a)+sin(b))
		_quad(Vector3(cos(a)*r0,bottom,sin(a)*r0*ratio),Vector3(cos(b)*r0,bottom,sin(b)*r0*ratio),
			Vector3(cos(b)*r1,top,sin(b)*r1*ratio),Vector3(cos(a)*r1,top,sin(a)*r1*ratio),tint,kind,outer)


func _wrap(height: float) -> void:
	const SIDES := 14
	var radius := lerpf(0.0185,0.021,(height+0.107)/0.18)
	for i in SIDES:
		var a := i*TAU/SIDES
		var b := (i+1)*TAU/SIDES
		var lo := Vector3(cos(a)*radius,height + i*0.015/SIDES,sin(a)*radius*0.83)
		var hi := Vector3(cos(b)*radius,height + (i+1)*0.015/SIDES,sin(b)*radius*0.83)
		var exterior := Vector3(cos(a),0,sin(a))
		_quad(lo,hi,hi+Vector3.UP*0.010,lo+Vector3.UP*0.010,Color("715040"),HIDE,exterior)
		_quad(lo,hi,hi+Vector3.UP*0.002,lo+Vector3.UP*0.002,Color("aa8663"),HIDE,exterior)


func _badge() -> void:
	for face: float in [-1.0,1.0]:
		var center := Vector3(0.0,0.108,face*0.026)
		for n in 16:
			var a := n*TAU/16.0
			var b := (n+1)*TAU/16.0
			var u := Vector3(cos(a)*0.035,sin(a)*0.030,0)
			var v := Vector3(cos(b)*0.035,sin(b)*0.030,0)
			_quad(center+u,center+v,center+v*0.83,center+u*0.83,GOLD,BRASS,Vector3.BACK*face)
			_tri(center,center+u*0.84,center+v*0.84,CHANNEL,ENAMEL,Vector3.BACK*face)
		center.z += face*0.0007
		for n in 8:
			var angle := n*PI/4.0
			var point := Vector3(sin(angle),cos(angle),0)
			var aside := Vector3(point.y,-point.x,0)
			var tip := center+point*(0.020 if n%2==0 else 0.013)
			_tri(center+aside*0.0033,tip,center-aside*0.0033,GOLD,BRASS,Vector3.BACK*face)


func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,kind: float,outside: Vector3) -> void:
	_tri(a,b,c,tint,kind,outside)
	_tri(a,c,d,tint,kind,outside)


func _tri(a: Vector3,b: Vector3,c: Vector3,tint: Color,kind: float,outside: Vector3) -> void:
	var raw := (b-a).cross(c-a)
	if raw.length_squared() < 0.000000000000001:
		return
	var normal := raw.normalized()
	if normal.dot(outside)<0:
		normal = -normal
	var color := tint.srgb_to_linear()
	for point: Vector3 in [a,b,c]:
		_surface.set_color(color)
		_surface.set_uv(Vector2(kind,1.0))
		_surface.set_normal(normal)
		_surface.add_vertex(point)
