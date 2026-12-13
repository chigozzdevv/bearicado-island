extends Node3D
## The island's five-round watch rifle, assembled in metres around the trigger hand.
const Sculpt := preload("res://characters/visuals/mesh.gd")
const WALNUT := Color("#604330")
const CUT := Color("#8e6246")
const STEEL := Color("#303d41")
const EDGE := Color("#748087")
const BRASS := Color("#ab8751")

var bolt: Node3D
var magazine: Node3D
var _flash := MeshInstance3D.new()
var _lamp := OmniLight3D.new()
var _flash_left := 0.0

func _ready() -> void:
	var s := Sculpt.new()
	var stock := Sculpt.joint(self,Vector3.ZERO,"Stock")
	s.garment(stock,Vector3.ZERO,[Vector3(-.15,.029,.035),Vector3(-.07,.038,.042),Vector3(.035,.046,.040),Vector3(.12,.038,.027)],WALNUT)
	s.box(stock,Vector3(0,.071,.104),Vector3(.079,.086,.27),WALNUT,Vector3(.12,0,0))
	s.box(stock,Vector3(0,.024,.242),Vector3(.092,.15,.074),CUT,Vector3(.17,0,0))
	s.box(stock,Vector3(0,.025,.28),Vector3(.095,.158,.025),STEEL,Vector3(.17,0,0))
	var foregrip := Sculpt.joint(stock, Vector3(0, 0.088, -0.187), "Foregrip")
	foregrip.rotation.x = PI * 0.5
	s.garment(foregrip, Vector3.ZERO, [
		Vector3(-0.205, 0.027, 0.019), Vector3(-0.183, 0.033, 0.030),
		Vector3(-0.025, 0.036, 0.035), Vector3(0.155, 0.036, 0.033), Vector3(0.202, 0.030, 0.028),
	], CUT, 18)
	s.taper(stock,Vector3(0,.127,-.28),Vector3(0,.127,-.685),.026,.014,STEEL,24)
	s.taper(stock,Vector3(0,.127,-.663),Vector3(0,.127,-.706),.019,.019,EDGE,28)
	s.taper(stock,Vector3(0,.127,-.705),Vector3(0,.127,-.711),.011,.011,Color("#10181c"),20)
	s.taper(stock,Vector3(0,.153,-.617),Vector3(0,.179,-.617),.011,.006,STEEL,12)
	s.taper(stock, Vector3(0, 0.145, 0.059), Vector3(0, 0.145, -0.151), 0.037, 0.029, STEEL, 20)
	s.box(stock, Vector3(0, 0.128, -0.041), Vector3(0.063, 0.032, 0.212), STEEL)
	s.box(stock, Vector3(0, 0.185, 0.038), Vector3(0.046, 0.009, 0.031), EDGE)
	var sight: Array[Vector3] = []
	for tick in 19:
		var tilt := TAU * float(tick) / 18.0
		sight.append(Vector3(0.012 * cos(tilt), 0.199 + 0.012 * sin(tilt), 0.039))
	s.strand(stock, sight, 0.0029, STEEL)
	for side: float in [-1,1]:
		s.box(stock, Vector3(side * 0.030, 0.143, -0.076), Vector3(0.004, 0.016, 0.051), EDGE, Vector3(0, 0, side * 0.34))
		for pin: float in [-0.017, -0.103]:
			s.taper(stock, Vector3(side * 0.030, 0.142, pin), Vector3(side * 0.033, 0.142, pin), 0.005, 0.005, STEEL.lightened(0.17), 10)
		s.taper(stock,Vector3(side*.040,.05,-.30),Vector3(side*.040,.062,-.22),.005,.005,BRASS,12)
	for z: float in [-.38,-.28,-.20]:
		s.box(stock,Vector3(0,.098,z),Vector3(.071,.070,.016),STEEL)
	s.strand(stock,[Vector3(0,.105,.071),Vector3(0,.0,.065),Vector3(0,-.017,-.030),Vector3(0,.082,-.066)],.009,STEEL)
	s.taper(stock,Vector3(0,.079,.005),Vector3(0,.046,.029),.006,.005,EDGE,9)
	bolt = Sculpt.joint(self,Vector3(0,.157,.012),"Bolt")
	s.taper(bolt,Vector3.ZERO,Vector3(.070,-.023,.045),.010,.009,EDGE,12)
	s.oval(bolt,Vector3(.071,-.025,.048),Vector3(.026,.027,.032),STEEL)
	magazine = Sculpt.joint(self,Vector3(0,.014,-.092),"Magazine")
	s.box(magazine,Vector3(0,-.029,0),Vector3(.058,.087,.083),STEEL,Vector3(-.18,0,0))
	s.box(magazine,Vector3(0,-.071,.003),Vector3(.065,.016,.089),EDGE)
	for side: float in [-1,1]:
		s.box(magazine,Vector3(side*.031,-.032,.003),Vector3(.004,.043,.051),Color("#465459"),Vector3(-.18,0,0))
		s.box(stock,Vector3(side*.039,.055,-.192),Vector3(.004,.011,.145),WALNUT)
	s.bake()
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://characters/defender/rifle.gdshader")
	finish.set_shader_parameter("wood_map", preload("res://assets/textures/timber.jpg"))
	for part: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		part.material_override = finish
		part.layers = 2
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flare := SphereMesh.new()
	flare.radius = .047
	flare.height = .095
	flare.radial_segments = 8
	flare.rings = 4
	var powder := StandardMaterial3D.new()
	powder.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	powder.albedo_color = Color("#ffcd8a")
	powder.emission_enabled = true
	powder.emission = Color("#ffac57")
	powder.emission_energy_multiplier = 1.5
	flare.material = powder
	_flash.mesh = flare
	_flash.scale = Vector3(.75,.70,2.0)
	_flash.position = Vector3(0,.127,-.755)
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flash)
	_lamp.light_color = Color("#ffb161")
	_lamp.light_energy = 2.5
	_lamp.omni_range = 5.0
	_lamp.light_cull_mask = 1
	_lamp.position = _flash.position
	add_child(_lamp)
	_flash.hide()
	_lamp.hide()

func discharge() -> void:
	_flash_left = .038
	_flash.show()
	_lamp.show()

func animate(delta: float, shot: float, reload: float) -> void:
	_flash_left = maxf(0.0,_flash_left-delta)
	_flash.visible = _flash_left > 0
	_lamp.visible = _flash.visible
	bolt.position.z = .012+sin(clampf(shot/.21,0.0,1.0)*PI)*.047
	magazine.position.y = .014 - .17*sin(clampf(reload,0.0,1.0)*PI)
