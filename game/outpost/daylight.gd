extends RefCounted
## Location sets the light on the snow. The market changes how far we can
## see through it. Reapplying a reading never compounds the previous one.
const ROUTES := {
	"river": {
		"haze":"728497", "light":"ffd9ad", "fill":"adccec", "edge":"e69767",
		"sky":Vector3(.34,.48,.69), "sun":Vector3(-11,-53,0), "energy":Vector2(.37,.37), "mist":.007
	},
	"ridge": {
		"haze":"82758b", "light":"ecaf9f", "fill":"b3bcea", "edge":"ee746d",
		"sky":Vector3(.26,.26,.56), "sun":Vector3(-9,113,0), "energy":Vector2(.36,.34), "mist":.012
	},
	"harbour": {
		"haze":"b09989", "light":"ffca8c", "fill":"cfdaec", "edge":"ffb66c",
		"sky":Vector3(.76,.71,.67), "sun":Vector3(-17,-153,0), "energy":Vector2(.58,.42), "mist":.013
	},
	"pass": {
		"haze":"334359", "light":"bcdcff", "fill":"8badd2", "edge":"285b94",
		"sky":Vector3(.12,.22,.46), "sun":Vector3(-32,47,0), "energy":Vector2(.31,.28), "mist":.006
	},
	"pine": {
		"haze":"859993", "light":"ffe6aa", "fill":"b5d3d7", "edge":"f3dfb2",
		"sky":Vector3(.84,.9,.9), "sun":Vector3(-29,13,0), "energy":Vector2(.61,.43), "mist":.008
	},
	"cove": {
		"haze":"426e7e", "light":"9fdffa", "fill":"8bccda", "edge":"377698",
		"sky":Vector3(.13,.33,.53), "sun":Vector3(-20,-94,0), "energy":Vector2(.35,.34), "mist":.006
	},
	"flats": {
		"haze":"a09b9a", "light":"ffebd4", "fill":"c2d5ee", "edge":"f6c88c",
		"sky":Vector3(.87,.86,.97), "sun":Vector3(-39,-109,0), "energy":Vector2(.67,.45), "mist":.005
	},
	"wharf": {
		"haze":"607987", "light":"c5deec", "fill":"a9c2d8", "edge":"9ca8a7",
		"sky":Vector3(.44,.55,.72), "sun":Vector3(-18,137,0), "energy":Vector2(.42,.4), "mist":.017
	}
}


static func apply(id: String, winter: Node3D, sky: ShaderMaterial, storm: float) -> void:
	var local: Dictionary = ROUTES[id]
	var base: Environment = winter.get_node("WinterDusk").environment
	var sun := winter.get_node("LowWinterSun") as DirectionalLight3D
	var snow := winter.get_node("Snowfall") as CPUParticles3D
	var overcast := storm * 0.62
	base.sky.sky_material = sky
	base.background_energy_multiplier = 1.0 - storm*.22
	base.fog_light_color = Color(local.haze).lerp(Color("8398a8"),overcast)
	base.fog_density = lerpf(local.mist, .032, storm)
	base.ambient_light_color = Color(local.fill).lerp(Color("bed3ed"),overcast)
	base.ambient_light_energy = local.energy.y * (1.-.11*storm)
	sun.rotation_degrees = local.sun
	sun.light_color = Color(local.light).lerp(Color("cfdded"),overcast)
	sun.light_energy = local.energy.x * (1.-storm*.5)
	var gust := -1. if id in ["ridge","pine","wharf"] else 1.
	snow.direction.x = gust*(.42+1.54*storm+(.47 if id=="wharf" else 0.))
	sky.set_shader_parameter("mist",base.fog_light_color)
	sky.set_shader_parameter("tint",local.sky)
	sky.set_shader_parameter("glow",Color(local.edge))
	sky.set_shader_parameter("overcast",storm)
	sky.set_shader_parameter("aurora",1.0-storm if id=="cove" else 0.0)


static func reset(sky: ShaderMaterial) -> void:
	sky.set_shader_parameter("tint",Vector3.ZERO)
	sky.set_shader_parameter("aurora",0.0)
	sky.set_shader_parameter("overcast",0.0)
