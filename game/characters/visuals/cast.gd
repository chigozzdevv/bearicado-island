extends RefCounted
## Pre-baked topology, eyelids and fitted brows from art/tools/faces.py.
## Skin tint, iris tint, freckles, wind exposure, stubble, age, breathing rhythm.
const PEOPLE := {
	"Mara": [preload("res://characters/faces/mara.glb"), "ffefdd","ddaf76",0.26,0.62,0.0,0.14,2.03],
	"Iven": [preload("res://characters/faces/iven.glb"), "e5dbd4","83b5c1",0.10,0.98,0.44,0.97,1.85],
	"Tova": [preload("res://characters/faces/tova.glb"), "ebd8c6","c88654",0.47,0.54,0.0,0.34,2.08],
	"Runa": [preload("res://characters/faces/runa.glb"), "c8b8ae","936942",0.17,0.91,0.0,0.49,1.89],
	"Edda": [preload("res://characters/faces/edda.glb"), "f5e1d9","968969",0.12,0.74,0.0,0.88,1.77],
	"Liv": [preload("res://characters/faces/liv.glb"), "f8e6e1","77a1b4",0.84,0.73,0.0,0.26,2.10],
	"Nils": [preload("res://characters/faces/nils.glb"), "b9a195","bca05c",0.23,0.54,0.86,0.28,2.30],
	"Signe": [preload("res://characters/faces/signe.glb"), "ffe9c1","b6934f",0.41,0.39,0.0,0.11,2.14],
	"Kari": [preload("res://characters/faces/kari.glb"), "caad96","617962",0.37,0.68,0.0,0.66,1.97],
	"Astrid": [preload("res://characters/faces/astrid.glb"), "f6d9ca","e6bd86",0.36,0.61,0.0,0.28,1.98],
	"Oskar": [preload("res://characters/faces/oskar.glb"), "a49786","9f9280",0.08,0.61,0.36,0.62,1.73],
	"Soren": [preload("res://characters/faces/soren.glb"), "efd9c6","a4a373",0.48,0.85,0.79,0.63,2.04],
}

const REFERENCE := {"runner":"693926","wall":"cb8c68","traps":"b8846c"}

static func apply_skin(material: ShaderMaterial, person: Array, identity: String, source: String) -> void:
	if person.is_empty(): return
	var prefix := "res://characters/faces/skin/"+identity.to_lower()
	material.set_shader_parameter("pigment",load(prefix+".png"))
	material.set_shader_parameter("relief",load(prefix+"_relief.png"))
	material.set_shader_parameter("reference",Color(REFERENCE[source]))
	material.set_shader_parameter("individual",true)
	material.set_shader_parameter("undertone",Color(person[1]))
	material.set_shader_parameter("weathering",Vector4(person[3],person[4],person[5],person[6]))

static func eyes(mesh: MeshInstance3D, person: Array) -> void:
	var surface := mesh.get_active_material(0) as StandardMaterial3D
	if not surface: return
	var cornea := ShaderMaterial.new()
	cornea.shader = preload("res://characters/visuals/cornea.gdshader")
	cornea.set_shader_parameter("sclera",surface.albedo_texture)
	if not person.is_empty(): cornea.set_shader_parameter("hue",Color(person[2]))
	mesh.set_surface_override_material(0,cornea)
