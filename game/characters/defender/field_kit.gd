extends Node3D
## Field equipment is fitted to the same fist as the sword.
const Sculpt := preload("res://characters/visuals/mesh.gd")
var lamp := Node3D.new()
var case := Node3D.new()

func _ready() -> void:
	add_child(lamp)
	add_child(case)
	var s := Sculpt.new()
	var iron := Color("#384447")
	var brass := Color("#b18b52")
	var leather := Color("#5d4637")
	s.taper(lamp,Vector3(0,-0.13,0),Vector3(0,0.075,0),0.023,0.026,leather,14)
	for i in 10:
		s.taper(lamp,Vector3(0,-0.11+0.016*i,0),Vector3(0,-0.105+0.016*i,0),0.024,0.024,iron,14)
	# Cast-aluminium elbow head. The player sees the back cap and thumb switch.
	s.taper(lamp,Vector3(0,0.047,0),Vector3(0,0.085,0),0.027,0.040,iron,24)
	s.taper(lamp,Vector3(0,0.108,0.046),Vector3(0,0.108,-0.048),0.037,0.052,iron,32)
	s.taper(lamp,Vector3(0,0.108,0.045),Vector3(0,0.108,0.053),0.038,0.033,brass,28)
	s.taper(lamp,Vector3(0,0.108,0.053),Vector3(0,0.108,0.056),0.029,0.029,Color("#2f3835"),28)
	for x in [-1,0,1]:
		s.box(lamp,Vector3(x*0.013,0.108,0.057),Vector3(0.004,0.031,0.003),iron)
	for i in 4:
		s.taper(lamp,Vector3(0,0.108,-0.045+i*0.012),Vector3(0,0.108,-0.041+i*0.012),0.049-i*0.0015,0.049-i*0.0015,Color("#555e59"),28)
	s.box(lamp,Vector3(0,0.151,-0.012),Vector3(0.036,0.009,0.041),Color("#21272a"))
	s.box(lamp,Vector3(0,0.157,-0.018),Vector3(0.024,0.007,0.018),brass)
	for side in [-1,1]:
		s.taper(lamp,Vector3(side*0.04,0.108,0.012),Vector3(side*0.045,0.108,0.012),0.005,0.005,brass,8)
	s.taper(lamp,Vector3(0,0.108,-0.04),Vector3(0,0.108,-0.096),0.05,0.073,brass,28)
	s.taper(lamp,Vector3(0,0.108,-0.093),Vector3(0,0.108,-0.102),0.067,0.065,Color("#fff0bf"),28)
	for x: float in [-0.025,0.025]:
		s.taper(lamp,Vector3(x,0.055,-0.109),Vector3(x,0.164,-0.109),0.003,0.003,iron,6)
	s.taper(case,Vector3(0,-0.12,0),Vector3(0,0.074,0),0.017,0.017,leather,12)
	for y: float in [-0.11,0.067]:
		s.taper(case,Vector3(0,y,0),Vector3(-0.073,y,0),0.008,0.008,brass)
	s.box(case,Vector3(-0.132,-0.02,0),Vector3(0.117,0.27,0.18),Color("#66756d"))
	for y: float in [-0.115,0.087]:
		s.box(case,Vector3(-0.132,y,0),Vector3(0.122,0.02,0.187),leather)
	s.box(case,Vector3(-0.132,-0.02,0.091),Vector3(0.061,0.017,0.006),Color("#f5e2b6"))
	s.box(case,Vector3(-0.132,-0.02,0.091),Vector3(0.017,0.058,0.006),Color("#f5e2b6"))
	s.bake()
	var finish := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type spatial;
	void vertex(){POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.); POSITION.z=mix(POSITION.z,POSITION.w*0.995,0.985);}
	void fragment(){vec3 tint=COLOR.rgb; if(OUTPUT_IS_SRGB){tint=mix(12.92*tint,1.055*pow(tint,vec3(1./2.4))-.055,step(vec3(.00313),tint));} ALBEDO=tint; ROUGHNESS=.64; EMISSION=tint*.16;}"""
	finish.shader = shader
	for mesh: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		mesh.material_override = finish
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
