extends RefCounted
## Prop sections share the same packed surface as the workshops. UV2
## carries the finish and the slope, leaving the colour free for weathering.
const Architecture := preload("res://outpost/architecture.gd")
const Geometry := preload("res://world/geometry.gd")
enum { PAINT, WOOD, STONE, BASALT, SNOW, ICE, LIGHT, WOOL, HOT, METAL }
var boards := Architecture.MeshBatch.new({},true)
var face := SurfaceTool.new()
var rng := RandomNumberGenerator.new()


func _init(key := 1859) -> void:
	rng.seed = key
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	boards.surfaces.facade = face


static func mount(parent: Node3D, palette: Dictionary, key: String, build: Callable) -> MeshInstance3D:
	var library := Geometry.library()
	var path := "scenery/" + key
	if not library.has(path):
		var batch := new() as RefCounted
		build.call(batch)
		library[path] = batch.boards.mesh()
	var model := MeshInstance3D.new()
	model.name = key
	model.mesh = library[path]
	model.material_override = palette.scenery
	parent.add_child(model)
	return model


func tri(a: Vector3, b: Vector3, c: Vector3, outside: Vector3, tint: Color, finish := PAINT) -> void:
	var normal := (b-a).cross(c-a)
	if normal.length_squared()<1e-14: return
	if normal.dot(outside)>0.:
		var store := c
		c = b
		b = store
		normal = -normal
	var up := -normal.normalized().y
	face.set_smooth_group(-1)
	face.set_color(tint)
	face.set_uv2(Vector2(finish,up))
	var grain := Vector2(0.0,0.0)
	var horizontal := absf(up)>.65
	var along_x := absf(normal.z)>absf(normal.x)
	for p: Vector3 in [a,b,c]:
		grain = Vector2(p.x,p.z) if horizontal else Vector2(p.x if along_x else p.z,p.y)
		face.set_uv(grain)
		face.add_vertex(p)


func panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outside: Vector3, tint: Color, finish := PAINT) -> void:
	tri(a,b,c,outside,tint,finish)
	tri(a,c,d,outside,tint,finish)


func board(center: Vector3, size: Vector3, paint: String, turn := Basis.IDENTITY) -> void:
	boards.box(Transform3D(turn,center),Vector3.ZERO,size,paint,Vector2(center.x,center.y+center.z)*.173)


func beam(a: Vector3, b: Vector3, width: float, paint: String, depth := 0.) -> void:
	boards.beam(a,b,Vector2(width,depth if depth>0. else width),paint)


func pole(a: Vector3, b: Vector3, foot: float, top: float, tint: Color, sides := 7, finish := PAINT, cap := true) -> void:
	var axis := (b-a).normalized()
	var x := Vector3.RIGHT if absf(axis.y)>.9 else Vector3.UP
	var depth := axis.cross(x).normalized()
	x = depth.cross(axis)
	var prev := x
	for i in sides:
		var phi := TAU*float(i+1)/sides
		var point := x*cos(phi) + depth*sin(phi)
		var rear := a+prev*foot
		var fore := a+point*foot
		var tail := b+prev*top
		var tip := b+point*top
		panel(rear,fore,tip,tail,prev+point,tint,finish)
		if cap:
			tri(rear,fore,a,-axis,tint,finish)
			tri(tail,tip,b,axis,tint,finish)
		prev = point


func cable(a: Vector3, b: Vector3, slack: float, radius: float, tint: Color, links := 8) -> void:
	var last := a
	for i in links:
		var t := float(i+1)/links
		var p := a.lerp(b,t)-Vector3.UP*(4.*t*(1.-t)*slack)
		pole(last,p,radius,radius,tint,4,PAINT,false)
		last = p


func ring(at: Vector3, axis: Vector3, radius: float, tube: float, tint: Color, segments := 18) -> void:
	var delta := Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT
	var edge := axis.cross(delta).normalized()*radius
	var last := at + edge
	for i in segments:
		var p := at + edge.rotated(axis,TAU*(i+1)/segments)
		pole(last,p,tube,tube,tint,5,PAINT,false)
		last = p
