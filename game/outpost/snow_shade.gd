extends RefCounted
## Contact shade is painted once from the same shapes that block movement.
## A settlement adds only the texels under its own structures.
const Geometry := preload("res://world/geometry.gd")
const Coast := preload("res://world/scenery/headlands.gd")
const SIDE := 512
const SCALE := 8.
const CENTER := Vector2.ONE*SIDE*.5
var _feet: Image
var _sheet: ImageTexture
var _key := ""
var _base: Image


func configure(world: Node3D, material: ShaderMaterial, mobile: bool) -> void:
	_base = Geometry.library().get("shade") if mobile else bake(world)
	if _base:
		_sheet = ImageTexture.create_from_image(_base)
		material.set_shader_parameter("shade",_sheet)


func bake(world: Node3D) -> Image:
	_feet = Image.create(SIDE,SIDE,false,Image.FORMAT_R8)
	for branch in ["Lodge","Bearicado","Palisade","WorkingYard","Forest","SouthClearing","FrozenRiver"]:
		_collect(world.get_node(branch))
	for boulder: Vector4 in Coast.FACES + Coast.CREST:
		_disc(Vector2(boulder.x,boulder.y),boulder.z*.91,1.22)
	_feet.generate_mipmaps()
	return _feet


func update(villages: Node3D) -> void:
	if not _base: return
	var sites: Array[String] = []
	for site: Node3D in villages.get_children():
		if site.visible: sites.append(str(site.name))
	var key := "/".join(sites)
	if key==_key: return
	_key = key
	var pixels := _base.get_data()
	for id in sites:
		var stamps := patch(villages.get_node(id))
		for texel in stamps:
			var i := texel >> 8
			pixels[i] = maxi(pixels[i],texel & 255)
	_feet = Image.create_from_data(SIDE,SIDE,true,Image.FORMAT_R8,pixels)
	_feet.generate_mipmaps()
	_sheet.update(_feet)


func patch(site: Node3D) -> PackedInt32Array:
	var library := Geometry.library()
	var key := "shade/" + str(site.name)
	if library.has(key): return library[key]
	_feet = Image.create(SIDE,SIDE,false,Image.FORMAT_R8)
	var area := _collect(site)
	var values := _feet.get_data()
	var patch_pixels: PackedInt32Array
	for y in range(area.position.y,area.end.y):
		var start := y*SIDE
		for x in range(area.position.x,area.end.x):
			var i := start+x
			if values[i]>0: patch_pixels.append((i<<8)|values[i])
	library[key] = patch_pixels
	return patch_pixels


func _collect(branch: Node3D) -> Rect2i:
	var area := Rect2i()
	for shape: CollisionShape3D in branch.find_children("*","CollisionShape3D",true,false):
		var basis := shape.global_basis
		var center := shape.global_position
		var half: Vector3
		if shape.shape is BoxShape3D:
			half = shape.shape.size * basis.get_scale() * 0.5
		elif shape.shape is CylinderShape3D:
			half = Vector3(shape.shape.radius,shape.shape.height*0.5,shape.shape.radius)
		else: continue
		if center.y-half.y>.14 or half.y<.105: continue
		var c := Vector2(center.x,center.z)*SCALE+CENTER
		var size := Vector2(half.x,half.z)*SCALE
		var blur := clampf(half.y*.68,.46,1.23)*SCALE
		var extent := size.length()+blur
		var axis := Vector2(basis.x.x,basis.x.z).normalized()
		var rect := _bounds(c,extent)
		if not rect.has_area(): continue
		area = area.merge(rect) if area.has_area() else rect
		for y in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				var v := Vector2(x+.5,y+.5)-c
				var gap := (Vector2(v.dot(axis),v.cross(axis)).abs()-size).max(Vector2.ZERO)
				_darken(x,y,1.-smoothstep(0.,blur,gap.length()))
	return area


func _disc(point: Vector2, width: float, reach: float) -> void:
	var c := point*SCALE+CENTER
	var rect := _bounds(c,(width+reach)*SCALE)
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var distance := Vector2(x+.5,y+.5).distance_to(c)/SCALE
			_darken(x,y,.76*(1.-smoothstep(width*.78,width+reach,distance)))


func _bounds(c: Vector2, extent: float) -> Rect2i:
	var begin := Vector2i((c-Vector2.ONE*extent).floor())
	var end := Vector2i((c+Vector2.ONE*extent).ceil())
	return Rect2i(begin,end-begin).intersection(Rect2i(0,0,SIDE,SIDE))


func _darken(x: int,y: int,amount:float) -> void:
	if amount>_feet.get_pixel(x,y).r:
		_feet.set_pixel(x,y,Color(amount,0,0))
