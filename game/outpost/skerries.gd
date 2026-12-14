extends MeshInstance3D
## Two ridgelines between the playable island and the high peaks. One
## static draw, including the wind-swept treeline. No collision at sea.
const Geometry := preload("res://world/geometry.gd")
const Terrain := preload("res://outpost/landscape.gd")
const ROCK := Color("#384553")
const ICE := Color("#c8d8e1")
const PINE := Color("#273c43")
const BANKS := [
	# Angle, distance, half width, height above sea.
	Vector4(-1.37,86,34,11),Vector4(-1.04,66,12,5),
	Vector4(-.28,99,39,15),Vector4(.09,75,20,8),
	Vector4(.64,89,29,6.2),Vector4(1.16,104,28,13),
	Vector4(2.13,92,42,10),Vector4(2.38,61,15,5),
	Vector4(2.99,104,24,12),Vector4(-2.55,86,34,8)
]
var _noise := FastNoiseLite.new()
var _random := RandomNumberGenerator.new()

func _ready() -> void:
	name="OuterCoast"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material:=ShaderMaterial.new()
	material.shader=preload("res://outpost/skerries.gdshader")
	material.set_shader_parameter("rock",preload("res://assets/textures/basalt.jpg"))
	material_override=material
	mesh = Geometry.shape("coast", build.bind(OS.has_feature("mobile")))


func build(phone: bool) -> ArrayMesh:
	_random.seed=2613
	_noise.seed=783
	_noise.frequency=.068
	_noise.fractal_octaves=4
	_noise.fractal_gain=.56
	var geometry:=SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ridge:Vector4 in BANKS:
		_bank(geometry,ridge,phone)
	geometry.generate_normals()
	geometry.index()
	return geometry.commit()

func _bank(g:SurfaceTool,ridge:Vector4,phone:bool) -> void:
	var normal:=Vector3(cos(ridge.x),0,sin(ridge.x))
	var across:=normal.cross(Vector3.UP)
	var length:=42 if phone else 79
	var depth:=10 if phone else 18
	var rows:Array[PackedVector3Array]=[]
	for j in depth+1:
		var row:=PackedVector3Array()
		for i in length+1:
			var x:=2.0*float(i)/length-1.0
			var z:=2.0*float(j)/depth-1.0
			var base:=normal*(ridge.y+z*.47*ridge.z)+across*x*ridge.z
			var fold:=_noise.get_noise_2d(base.x,base.z)
			var falloff:=maxf(0.0,(1.0-x*x)*(1.0-z*z))
			var ledge:=ridge.w*pow(falloff,.59)*(.81+.36*fold+.12*sin(x*10+ridge.x))
			base.y=-3.25+ledge+1.4*fold
			base+=across*fold*.84+normal*.75*fold
			row.append(base)
			if j==0 or i==0:continue
			var near:=rows[j-1][i-1]
			var left:=row[i-1]
			var right:=rows[j-1][i]
			_face(g,near,left,base)
			_face(g,near,right,base)
			if z<.12 and base.y>-.9 and base.y<5.6 and fold<.11 and _random.randf()<(.57 if phone else .47):
				var point:=near.lerp(base,_random.randf())
				_tree(g,point-Vector3.UP*.19,_random.randf_range(1.35,3.1))
		rows.append(row)

func _face(g:SurfaceTool,a:Vector3,b:Vector3,c:Vector3) -> void:
	var normal:=(b-a).cross(c-a)
	for p in [a,c,b] if normal.y>0.0 else [a,b,c]:
		# Share the shade at every join. Wind leaves streaks on the lee side.
		var snow:=smoothstep(-.4,.51,_noise.get_noise_2d(p.x*1.6,p.z*1.6)+.21)
		g.set_color(ROCK.lerp(ICE,snow*smoothstep(-1.83,6.21,p.y)))
		g.add_vertex(p)

func _tree(g:SurfaceTool,at:Vector3,height:float) -> void:
	var sweep:=Vector3(at.z,0,-at.x).normalized()
	var angle:=Vector3(-.033,1,.036)
	# Broad, broken tiers read against the snow at this distance.
	for j in 4:
		var t:=float(j)*.194
		var tip:=at+angle*height*(1.-t)
		var base:=at+angle*height*(.57-t)
		var extent:=height*(.09+t*.183)
		Terrain._triangle(g,tip,base-sweep*extent,base+sweep*extent+Vector3.UP*.083,PINE)

func atmosphere(tint:Color, storm:float) -> void:
	material_override.set_shader_parameter("haze",tint)
	material_override.set_shader_parameter("snowstorm",storm)
