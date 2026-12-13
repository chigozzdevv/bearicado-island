extends Node3D
## A storm-opened lead in the existing north river. The dark water and the unsafe area share the same bank curve.
const CENTER := 17.72
const NORTH := -23.15
const SOUTH := -12.10
var _water := ShaderMaterial.new()
var _ice: Array[MeshInstance3D] = []
var _origins: Array[Vector3] = []

func half_width(z: float) -> float:
	var t := clampf((z-NORTH)/(SOUTH-NORTH),0,1)
	return pow(maxf(0,sin(PI*t)),0.48) * (2.66+0.23*sin(z*1.73)+0.13*sin(z*3.45))

func mid(z: float) -> float:
	return CENTER+sin(z*0.75)*0.25

func in_lead(at: Vector3) -> bool:
	return at.y < 0.46 and at.z > NORTH and at.z < SOUTH and absf(at.x-mid(at.z)) < half_width(at.z)-0.18

func _ready() -> void:
	var face := SurfaceTool.new()
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 39:
		var za := lerpf(NORTH,SOUTH,i/39.0)
		var zb := lerpf(NORTH,SOUTH,(i+1)/39.0)
		var a := Vector3(mid(za)-half_width(za),0.078,za)
		var b := Vector3(mid(za)+half_width(za),0.078,za)
		var c := Vector3(mid(zb)-half_width(zb),0.078,zb)
		var d := Vector3(mid(zb)+half_width(zb),0.078,zb)
		for p in [a,b,c,b,d,c]:
			face.set_normal(Vector3.UP)
			face.add_vertex(p)
	var open := MeshInstance3D.new()
	open.name = "OpenLead"
	open.mesh = face.commit()
	_water.shader = preload("res://story/crossing/current.gdshader")
	open.material_override = _water
	open.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(open)
	var ice := StandardMaterial3D.new()
	ice.vertex_color_use_as_albedo = true
	ice.vertex_color_is_srgb = true
	ice.roughness = 0.52
	ice.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = 22631
	for i in 42:
		var z := rng.randf_range(NORTH+0.55,SOUTH-0.5)
		var w := half_width(z)
		var side := -1.0 if i%2 == 0 else 1.0
		var at := Vector3(mid(z)+side*w*rng.randf_range(0.55,1.12),0.135+rng.randf_range(0.01,0.04),z)
		var flake := MeshInstance3D.new()
		flake.mesh = _plate(rng,rng.randf_range(0.10,0.46),rng.randf_range(0.18,0.64))
		flake.material_override = ice
		flake.position = at
		flake.rotation.y = rng.randf_range(0,TAU)
		add_child(flake)
		_origins.append(at)
		_ice.append(flake)

func _plate(rng: RandomNumberGenerator, radius: float, length: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var n := rng.randi_range(5,8)
	for k in n:
		var theta := (float(k)+rng.randf_range(-0.18,0.18))*TAU/n
		var jag := rng.randf_range(0.78,1.22)
		vertices.append(Vector3(cos(theta)*radius*jag,0,sin(theta)*length*jag))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in n:
		var a := vertices[k]
		var b := vertices[(k+1)%n]
		for p in [Vector3.ZERO,a,b]:
			surface.set_normal(Vector3.UP)
			surface.set_color(Color("#d8e5e8"))
			surface.add_vertex(p)
		for p in [a,b,a+Vector3.DOWN*0.085,b,b+Vector3.DOWN*0.085,a+Vector3.DOWN*0.085]:
			surface.set_normal(Vector3(a.x,0.12,a.z).normalized())
			surface.set_color(Color("#64939e"))
			surface.add_vertex(p)
	return surface.commit()

func animate(t: float) -> void:
	_water.set_shader_parameter("flow_time",t)
	for i in _ice.size():
		var flake := _ice[i]
		flake.position = _origins[i]+Vector3(sin(t*0.54+i*1.83)*0.081,sin(t*1.48+i*0.83)*0.010,sin(t*0.43+i*2.05)*0.15)
		flake.rotation.z = 0.031*sin(t*0.91+i*0.43)
