extends Node3D
## Portable brass Fresnel cartridge, with its glass face toward local +Z.

const METAL := Color("b69560")
const LIP := Color("d5b882")
const DARK := Color("574936")
const SEA := Color("91c3bf")
const SHADER := preload("res://characters/defender/lens.gdshader")
var _surface := SurfaceTool.new()
var view_model := false


func _ready() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Both rolled lips project over the glass and protect the optical rings.
	var shell: Array[Vector2] = [
		Vector2(0.001,-0.024), Vector2(0.067,-0.024), Vector2(0.072,-0.021),
		Vector2(0.072,-0.017), Vector2(0.069,-0.015), Vector2(0.069,0.012),
		Vector2(0.073,0.014), Vector2(0.073,0.020), Vector2(0.069,0.022),
		Vector2(0.062,0.022), Vector2(0.061,0.017),
	]
	for i in shell.size()-1:
		var tint := LIP if i in [1,5,7] else (DARK if i in [3,9] else METAL)
		_band(shell[i],shell[i+1],tint,false)
	for i in 7:
		var r := 0.062 - float(i)*0.0084
		_band(Vector2(r,0.015),Vector2(r-0.0068,0.021),SEA,true)
		_band(Vector2(r-0.0068,0.021),Vector2(r-0.0084,0.015),SEA.darkened(0.26),true)
	_band(Vector2(0.0032,0.015),Vector2(0.00001,0.021),SEA.lightened(0.15),true)
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("view_model",view_model)
	var cartridge := MeshInstance3D.new()
	cartridge.name = "FresnelCartridge"
	cartridge.mesh = _surface.commit()
	cartridge.material_override = material
	cartridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if view_model else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(cartridge)


func _band(a: Vector2,b: Vector2,tint: Color,glass: bool) -> void:
	for i in 72:
		var u := TAU*i/72.0
		var v := TAU*(i+1)/72.0
		var edge := Vector2(cos(u),sin(u))
		var after := Vector2(cos(v),sin(v))
		var corners := [Vector3(edge.x*a.x,edge.y*a.x,a.y),Vector3(after.x*a.x,after.y*a.x,a.y),
			Vector3(after.x*b.x,after.y*b.x,b.y),Vector3(edge.x*b.x,edge.y*b.x,b.y)]
		for index: int in [0,2,1,0,3,2]:
			var radial := edge if index in [0,3] else after
			var normal := Vector3(radial.x*(b.y-a.y),radial.y*(b.y-a.y),a.x-b.x).normalized()
			_surface.set_normal(normal)
			_surface.set_uv(Vector2(float(glass),0))
			_surface.set_color(tint.srgb_to_linear())
			_surface.add_vertex(corners[index])
