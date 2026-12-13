extends Node3D
## Timber, hardware, people and moving river at the North Cut.
const Sites := preload("res://story/crossing/sites.gd")
const Sculpt := preload("res://characters/visuals/mesh.gd")
const Person := preload("res://characters/visuals/crew.gd")
const Bell := preload("res://outpost/watch_bell.gd")
const River := preload("res://story/crossing/river.gd")
const OAK := Color("#765442")
const END := Color("#ab8b62")
const SLEEPER := Color("#564331")
const RED := Color("#ae4b31")
const BLUE := Color("#39778a")
const IRON := Color("#444d51")
const RUST := Color("#7c5540")
const BRASS := Color("#d1a85a")
const PAINT := Color("#e4d7a8")
const SNOW := Color("#d8e3df")
const HEMP := Color("#ab9170")

var basket: Node3D
var runa := Person.new()
var _helper := Person.new()
var _drum: Node3D
var _cart: Node3D
var _needle: Node3D
var _tag: Node3D
var _pulley: Node3D
var _gate: Node3D
var _guy: MeshInstance3D
var _flags: Array[Node3D] = []
var _water := River.new()
var _indicator := StandardMaterial3D.new()
var _gauge_lamp := OmniLight3D.new()
var _clock := 0.0
var _ratchet := AudioStreamPlayer3D.new()
var _bell := Bell.new()
var _away := Vector3.ZERO
var _before := ""
var _backstay := false
var _selector: Node3D
var _upper_wire: Node3D

func _ready() -> void:
	add_child(_water)
	var craft := Sculpt.new()
	_make_frames(craft)
	_make_capstan(craft)
	_make_ballast(craft)
	_make_car(craft)
	_make_station(craft)
	_make_overlook(craft)
	_make_wreck(craft)
	craft.bake()
	_dress()
	runa.name = "Runa"
	runa.role = "line_tender"
	add_child(runa)
	_helper.name = "BrakeTender"
	_helper.role = "traps"
	add_child(_helper)
	_helper.position = Sites.DRUM+Vector3(-1.9,0,-1.15)
	_helper.rotation.y = -0.92
	_helper.set_pose("brace",0.80)
	_ratchet.stream = preload("res://assets/audio/lens_latch.wav")
	_ratchet.position = Sites.DRUM+Vector3.UP*0.8
	_ratchet.volume_db = -15
	_ratchet.pitch_scale = 0.63
	add_child(_ratchet)

func _dress() -> void:
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://story/crossing/surface.gdshader")
	surface.set_shader_parameter("boards",preload("res://assets/textures/timber.jpg"))
	for mesh in find_children("Mesh", "MeshInstance3D", true, false):
		# The river owns the material that animates the current and foam.
		if not _water.is_ancestor_of(mesh) and not _bell.is_ancestor_of(mesh):
			mesh.material_override = surface

func setup(public_call: bool) -> void:
	_actor_active(runa,true)
	runa.position = Sites.FAR+Vector3(1.35,0.02,-0.33)
	runa.rotation = Vector3(0,1.65,0.09)
	runa.set_pose("brace",0.6)
	_actor_active(_helper,public_call)
	_before = ""
	_tag.show()
	set_upper(false)
	_away = Vector3.ZERO

func retire() -> void:
	_actor_active(runa,false)
	_actor_active(_helper,false)
	_tag.hide()

func _actor_active(person: Node3D, active: bool) -> void:
	person.visible=active
	person.get_node("VillagerBody").collision_layer=4 if active else 0

func in_lead(at: Vector3) -> bool:
	return _water.in_lead(at)

func _solid(owner: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = 4
	var holder := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	holder.shape = box
	body.add_child(holder)
	owner.add_child(body)

func _joist(s: Sculpt, node: Node3D, a: Vector3, b: Vector3, width: float, depth: float, tint: Color) -> void:
	var joint := Quaternion(Vector3.UP,(b-a).normalized())
	s.box(node,(a+b)*0.5,Vector3(width,a.distance_to(b),depth),tint,joint.get_euler())

func _lamp(s: Sculpt, node: Node3D, at: Vector3, color: Color) -> void:
	s.box(node,at+Vector3.DOWN*0.145,Vector3(0.27,0.08,0.23),IRON)
	s.box(node,at+Vector3.UP*0.145,Vector3(0.29,0.07,0.25),IRON)
	s.glow(node,at,Vector3(0.16,0.21,0.16),color)
	for x: float in [-0.102,0.102]:
		for z: float in [-0.09,0.09]:
			s.taper(node,at+Vector3(x,-0.13,z),at+Vector3(x,0.13,z),0.013,0.013,IRON,5)

func _make_frames(s: Sculpt) -> void:
	for i in 2:
		var foot: Vector3 = Sites.NEAR if i == 0 else Sites.FAR
		var tower := Sculpt.joint(self,foot,"ReceivingHead" if i == 0 else "RiverHead")
		var height := _wire_y(float(i))
		for side: float in [-1,1]:
			var p := Vector3(0,0,side*1.20)
			s.box(tower,p+Vector3.UP*0.11,Vector3(0.76,0.25,0.69),RUST)
			s.box(tower,p+Vector3.UP*0.24,Vector3(0.62,0.12,0.55),SNOW)
			_joist(s,tower,p,Vector3(0,height,side*0.56),0.26,0.26,OAK)
			_solid(tower,p+Vector3.UP*0.77,Vector3(0.39,1.55,0.35))
			for bolt_y: float in [0.58,0.83,height-0.37]:
				var z := lerpf(p.z,side*0.56,bolt_y/height)
				s.box(tower,Vector3(0,bolt_y,z),Vector3(0.29,0.066,0.31),IRON)
			var brace_end := Vector3(-1.28 if i == 0 else 1.28,0.1,side*1.03)
			_joist(s,tower,brace_end,Vector3(0,height*0.72,side*0.73),0.16,0.18,SLEEPER)
			s.taper(tower,brace_end-Vector3.UP*0.12,brace_end+Vector3.UP*0.40,0.062,0.05,RUST)
		s.box(tower,Vector3.UP*height,Vector3(0.48,0.29,1.86),SLEEPER)
		s.box(tower,Vector3.UP*(height+0.16),Vector3(0.52,0.07,1.91),SNOW)
		for side: float in [-0.48,0.48]:
			s.oval(tower,Vector3(0,height,side),Vector3(0.30,0.30,0.10),IRON)
		_lamp(s,tower,Vector3(0.1,height-0.45,0.9),Color("#ffb56b"))
		_flag(s,tower,Vector3(0.0,height+0.23,-0.64),RED)
	# Parallel standing ropes run over both heads. The passenger car follows the same sag.
	for z: float in [-0.34,0.34]:
		var cable: Array[Vector3] = []
		for k in 16:
			var t := float(k)/15
			cable.append(Sites.NEAR.lerp(Sites.FAR,t)+Vector3(0,_wire_y(t),z))
		s.strand(self,cable,0.026,IRON)
		s.strand(self,[cable[0],Sites.DRUM+Vector3.UP*0.88],0.025,HEMP)
		s.strand(self,[cable[-1],Sites.FAR+Vector3(2.65,0.3,z)],0.021,IRON)
	_guy = MeshInstance3D.new()
	var rope := CylinderMesh.new()
	rope.top_radius = 0.022
	rope.bottom_radius = 0.022
	rope.height = 1.0
	rope.radial_segments = 6
	rope.rings = 0
	var dyed := StandardMaterial3D.new()
	dyed.albedo_color = BLUE.lightened(0.35)
	rope.material = dyed
	_guy.mesh = rope
	add_child(_guy)

func _wire_y(t: float) -> float:
	return lerpf(3.34,3.54,t)-sin(t*PI)*0.50

func _make_capstan(s: Sculpt) -> void:
	var base := Sculpt.joint(self,Sites.DRUM,"HandCapstan")
	s.taper(base,Vector3.DOWN*0.03,Vector3.UP*0.15,0.65,0.59,IRON,20)
	s.taper(base,Vector3.UP*0.11,Vector3.UP*0.38,0.39,0.38,RUST,20)
	_solid(base,Vector3.UP*0.51,Vector3(0.87,1.04,0.87))
	_drum = Sculpt.joint(base,Vector3.UP*0.38,"Barrel")
	s.taper(_drum,Vector3.ZERO,Vector3.UP*0.56,0.34,0.30,SLEEPER,24)
	for j in 10:
		var y := 0.03+j*0.044
		s.taper(_drum,Vector3.UP*y,Vector3.UP*(y+0.039),0.375,0.375,HEMP.darkened(float(j%3)*0.045),24)
	s.taper(_drum,Vector3.UP*0.49,Vector3.UP*0.59,0.45,0.46,IRON,20)
	for j in 18:
		var theta := TAU*float(j)/18.0
		s.box(_drum,Vector3(cos(theta)*0.44,0.56,sin(theta)*0.44),Vector3(0.081,0.081,0.10),BRASS,Vector3(0,-theta,0))
	for j in 3:
		var radial := Vector3(cos(TAU*j/3.0),0,sin(TAU*j/3.0))
		s.taper(_drum,Vector3.UP*0.65,Vector3.UP*0.66+radial*1.49,0.072,0.049,OAK,10)
		s.taper(_drum,Vector3.UP*0.66+radial*1.09,Vector3.UP*0.66+radial*1.40,0.061,0.061,BRASS,10)
	for j in 12:
		var angle := TAU*float(j)/12
		var at := Vector3(cos(angle)*1.53,0.026,sin(angle)*1.53)
		s.box(base,at,Vector3(0.15,0.016,0.32),PAINT.darkened(float(j%4)*0.055),Vector3(0,-angle,0))
		var tangent := Vector3(-sin(angle),0,cos(angle))
		s.taper(base,at+tangent*0.09,at+tangent*0.282,0.12,0.001,PAINT,3)
	var dial := Sculpt.joint(base,Vector3(0.17,1.18,0.29),"TensionGauge")
	s.taper(dial,Vector3(0,0,-0.05),Vector3(0,0,0.05),0.225,0.225,IRON,20)
	s.taper(dial,Vector3(0,0,0.056),Vector3(0,0,0.066),0.196,0.196,PAINT,24)
	for i in 13:
		var theta := lerpf(PI*0.13,PI*0.87,float(i)/12)
		s.box(dial,Vector3(cos(theta)*0.159,sin(theta)*0.159,0.08),Vector3(0.02,0.046,0.013),RED if i < 4 else IRON,Vector3(0,0,theta-PI*0.5))
	_needle = Sculpt.joint(dial,Vector3(0,0,0.09),"LoadNeedle")
	s.taper(_needle,Vector3.ZERO,Vector3.UP*0.155,0.014,0.004,RED,5)
	s.oval(dial,Vector3(0,0,0.098),Vector3.ONE*0.034,BRASS)
	_indicator.emission_enabled = true
	_indicator.emission_energy_multiplier = 1.8
	var alert := MeshInstance3D.new()
	var bulb := SphereMesh.new()
	bulb.radius = 0.069
	bulb.height = 0.13
	bulb.radial_segments = 10
	bulb.rings = 4
	bulb.material = _indicator
	alert.mesh = bulb
	alert.position = Vector3(-0.26,1.22,0.24)
	base.add_child(alert)
	_gauge_lamp.position = Vector3(-0.26,1.30,0.24)
	_gauge_lamp.omni_range = 1.9
	_gauge_lamp.light_energy = 0.8
	base.add_child(_gauge_lamp)

func _make_ballast(s: Sculpt) -> void:
	var rail := Sculpt.joint(self,Sites.RAIL,"BalanceRail")
	for i in 11:
		var x := -0.35+float(i)*0.52
		s.box(rail,Vector3(x,0.057,0),Vector3(0.17,0.115,1.01),SLEEPER)
	for side: float in [-0.31,0.31]:
		s.box(rail,Vector3(2.17,0.132,side),Vector3(5.20,0.12,0.073),IRON)
		for k: float in [0.56,0.88]:
			s.box(rail,Vector3(k*Sites.RAIL_LENGTH,0.186,side),Vector3(0.135,0.03,0.12),BRASS)
	for i in 4:
		var x := Sites.RAIL_LENGTH*(0.56+i*0.105)
		s.box(rail,Vector3(x,0.025,0.57),Vector3(0.16,0.034,0.31),BRASS,Vector3(0,0.35,0))
	_cart = Sculpt.joint(rail,Vector3.ZERO,"BallastCarriage")
	for x: float in [-0.40,0.40]:
		for z: float in [-0.31,0.31]:
			s.taper(_cart,Vector3(x,0.30,z-0.052),Vector3(x,0.30,z+0.052),0.135,0.135,IRON,14)
	s.box(_cart,Vector3.UP*0.49,Vector3(1.12,0.15,0.80),RED)
	for i in 3:
		s.box(_cart,Vector3(-0.34+i*0.34,0.79,0),Vector3(0.30,0.48,0.63),IRON.lightened(i*0.025))
		s.box(_cart,Vector3(-0.34+i*0.34,1.04,0.01),Vector3(0.27,0.05,0.58),SNOW)
	s.strand(_cart,[Vector3(-0.39,0.58,0.37),Vector3(-0.39,0.91,0.54),Vector3(0.38,0.91,0.54),Vector3(0.39,0.58,0.37)],0.034,BRASS)
	# Moving ballast blocks the center. The operator walks beside its handrail.
	var chassis := AnimatableBody3D.new()
	chassis.sync_to_physics = false
	chassis.collision_layer = 4
	var holder := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.07,0.88,0.72)
	holder.shape = shape
	holder.position.y = 0.59
	chassis.add_child(holder)
	_cart.add_child(chassis)

func _make_car(s: Sculpt) -> void:
	_pulley = Sculpt.joint(self,Sites.NEAR,"WireTrolley")
	for z: float in [-0.34,0.34]:
		for x: float in [-0.17,0.17]:
			s.taper(_pulley,Vector3(x,0.035,z-0.045),Vector3(x,0.035,z+0.045),0.105,0.105,IRON,12)
		s.box(_pulley,Vector3(0,-0.08,z),Vector3(0.52,0.09,0.1),RED)
	s.box(_pulley,Vector3(0,-0.105,0),Vector3(0.15,0.075,0.77),IRON)
	basket = Sculpt.joint(_pulley,Vector3(0,-0.12,0),"RescueCarrier")
	for x: float in [-0.64,0.64]:
		for z: float in [-0.42,0.42]:
			s.taper(basket,Vector3(0.14*signf(x),0,z*0.68),Vector3(x,-1.86,z),0.023,0.02,IRON,7)
			s.taper(basket,Vector3(x,-1.83,z),Vector3(x,-2.61,z),0.032,0.032,RED,8)
	for k in 8:
		var x := -0.59+k*0.17
		s.box(basket,Vector3(x,-2.63,0),Vector3(0.151,0.083,0.90),END.darkened(0.035*(k%4)))
	for z: float in [-0.44,0.44]:
		s.box(basket,Vector3(0,-2.70,z),Vector3(1.49,0.12,0.075),IRON)
		s.box(basket,Vector3(0,-1.84,z),Vector3(1.33,0.088,0.08),RED)
		for k in 9:
			s.taper(basket,Vector3(-0.60+k*0.15,-2.58,z),Vector3(-0.60+k*0.15,-1.90,z),0.014,0.014,IRON,6)
	_gate = Sculpt.joint(basket,Vector3(-0.65,-2.35,0.43),"BasketLatch")
	s.box(_gate,Vector3(0,0.28,-0.43),Vector3(0.069,0.07,0.89),BRASS)
	s.box(_gate,Vector3(0,-0.12,-0.43),Vector3(0.069,0.057,0.87),IRON)
	s.box(_gate,Vector3(0,0.06,-0.84),Vector3(0.07,0.48,0.07),RED)

func _flag(s: Sculpt, parent: Node3D, at: Vector3, color: Color) -> void:
	s.taper(parent,at,at+Vector3.UP*0.88,0.020,0.012,IRON,7)
	var pennant := Sculpt.joint(parent,at+Vector3.UP*0.81,"Windsock")
	_flags.append(pennant)
	var corners: Array[Vector3] = [Vector3(0,-0.04,0),Vector3(0,-0.23,0),Vector3(0.63,-0.13,0.06)]
	# A two-sided, tapered fabric pennant remains recognizable at the opposite bank.
	var tri := SurfaceTool.new()
	tri.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0,1,2,0,2,1]:
		tri.add_vertex(corners[i])
	tri.generate_normals()
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = color
	cloth.roughness = 0.94
	var mesh := MeshInstance3D.new()
	mesh.mesh = tri.commit()
	mesh.material_override = cloth
	pennant.add_child(mesh)

func _make_station(s: Sculpt) -> void:
	_bell.name = "CallBell"
	_bell.position = Sites.SIGNAL
	_bell.rotation.y = 0.35
	add_child(_bell)
	var hut := Sculpt.joint(self,Sites.SHELTER+Vector3(0,0,-1.15),"LineTendersShelter")
	for index in 14:
		var x := -1.28+index*0.194
		s.box(hut,Vector3(x,0.97,-0.55),Vector3(0.186,1.92,0.105),OAK.darkened(float(index%4)*0.07))
		s.box(hut,Vector3(x,1.97,-0.14),Vector3(0.199,0.072,1.26),SLEEPER,Vector3(-0.13,0,0))
	s.box(hut,Vector3(0,2.04,-0.14),Vector3(2.86,0.093,1.36),SNOW,Vector3(-0.13,0,0))
	_solid(hut,Vector3(0,1,-0.56),Vector3(2.72,2.0,0.14))
	for x: float in [-1.27,1.27]:
		s.box(hut,Vector3(x,0.96,0.32),Vector3(0.13,1.93,0.13),OAK)
		s.box(hut,Vector3(x,1.37,0.32),Vector3(0.145,0.34,0.15),PAINT)
		_solid(hut,Vector3(x,0.97,0.32),Vector3(0.16,1.94,0.16))
	s.box(hut,Vector3(-0.18,0.55,-0.16),Vector3(1.85,0.09,0.48),END)
	for x: float in [-0.8,0.46]:
		s.box(hut,Vector3(x,0.26,-0.16),Vector3(0.10,0.51,0.37),SLEEPER)
	_lamp(s,hut,Vector3(0.91,1.51,-0.30),Color("#ffc380"))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.85,1.48,0.0)
	lamp.light_color = Color("#ffc384")
	lamp.light_energy = 1.65
	lamp.omni_range = 4.8
	hut.add_child(lamp)
	# A worn foil blanket, open thermos, and a pair of gloves on the watchman's bench.
	s.box(hut,Vector3(-0.63,0.65,-0.13),Vector3(0.56,0.12,0.39),RED,Vector3(0.03,0.07,0.02))
	for band in 3:
		s.box(hut,Vector3(-0.83+band*0.15,0.715,-0.13),Vector3(0.024,0.015,0.37),PAINT)
	s.taper(hut,Vector3(0.59,0.59,-0.19),Vector3(0.59,0.92,-0.19),0.068,0.063,BLUE,12)
	s.taper(hut,Vector3(0.77,0.59,-0.12),Vector3(0.77,0.67,-0.12),0.042,0.047,IRON,12)
	_tag = Sculpt.joint(hut,Vector3(0.05,0.62,0.0),"ShoeTag")
	s.box(_tag,Vector3.ZERO,Vector3(0.19,0.022,0.11),BRASS)
	for n in 3:
		s.box(_tag,Vector3(-0.04+float(n)*0.034,0.013,0),Vector3(0.012,0.003,0.066),IRON)
	# The two matching blue posts are visible from the drum and the broken span.
	for at: Vector3 in [Sites.GUIDE,Sites.CLEAT]:
		s.taper(self,at+Vector3.DOWN*0.03,at+Vector3.UP*0.86,0.117,0.098,SLEEPER,11)
		s.taper(self,at+Vector3.UP*0.56,at+Vector3.UP*0.85,0.12,0.11,BLUE,11)
		s.taper(self,at+Vector3(-0.22,0.68,0),at+Vector3(0.22,0.68,0),0.052,0.042,BRASS)
	for n in 4:
		var coil: Array[Vector3] = []
		for k in 20:
			var angle := TAU*float(k)/19
			var rad := 0.22+0.054*n
			coil.append(Sites.GUIDE+Vector3(0.42+cos(angle)*rad,0.07+0.015*n,sin(angle)*rad))
		s.strand(self,coil,0.022,BLUE.lightened(float(n%2)*0.16))

func set_upper(used: bool) -> void:
	_backstay = used
	_selector.rotation.z = 0.68 if used else -0.80
	_upper_wire.visible = used

func _make_overlook(s: Sculpt) -> void:
	var start := Sites.RAMP
	var end := Vector3(Sites.RAMP.x,2.23,-24.85)
	var ramp := Sculpt.joint(self,(start+end)*0.5, "Slipway")
	ramp.rotation.x = atan2(end.y, start.z-end.z)
	var length := start.distance_to(end)
	_solid(ramp,Vector3(0,-0.095,0),Vector3(1.64,0.19,length+0.22))
	for j in 20:
		var z := -length*0.5 + j*length/19.0
		s.box(ramp,Vector3(0,-0.048,z),Vector3(1.64,0.084,length/20.0-0.016),END.darkened(0.11*(j%3)))
		if j%4==0:
			s.box(ramp,Vector3(0,0.022,z),Vector3(1.58,0.05,0.071),OAK)
	for side: float in [-1,1]:
		var offset := Vector3(side*0.78,0,0)
		_joist(s,self,start+offset+Vector3.UP*0.91,end+offset+Vector3.UP*0.91,0.075,0.085,OAK)
		for j in 5:
			var p := start.lerp(end,j/4.0)+offset
			s.box(self,p+Vector3.UP*0.41,Vector3(0.085,1.04,0.085),OAK)
		var side_body := Sculpt.joint(self,(start+end)*0.5+offset+Vector3.UP*0.49,"RampRail")
		side_body.rotation.x = ramp.rotation.x
		_solid(side_body,Vector3.ZERO,Vector3(0.08,0.86,length-0.26))
	var deck := Sculpt.joint(self,Vector3(start.x,2.19,-25.82),"RidgeAnchor")
	_solid(deck,Vector3(0,-0.09,0),Vector3(2.0,0.17,1.94))
	for i in 8:
		s.box(deck,Vector3(-0.88+i*0.251,-0.04,0),Vector3(0.238,0.075,1.95),SLEEPER)
	for x: float in [-0.86,0.86]:
		for z: float in [-0.80,0.80]:
			s.box(deck,Vector3(x,-1.12,z),Vector3(0.19,2.24,0.21),OAK)
			_solid(deck,Vector3(x,-1.12,z),Vector3(0.19,2.24,0.21))
	s.box(deck,Vector3(-0.1,0.81,-0.86),Vector3(1.8,0.09,0.11),END)
	s.box(deck,Vector3(0.65,0.27,-0.35),Vector3(0.49,0.58,0.59),IRON)
	s.taper(deck,Vector3(0.65,0.59,-0.57),Vector3(0.65,0.59,-0.17),0.27,0.27,BRASS,16)
	_selector = Sculpt.joint(deck,Vector3(0.55,0.66,-0.19),"WinterSwitch")
	s.taper(_selector,Vector3.ZERO,Vector3.UP*0.68,0.041,0.052,RED)
	_flag(s,deck,Vector3(-0.68,0.08,-0.86),BLUE)
	_upper_wire = Sculpt.joint(self,Vector3.ZERO,"UpperBrakeWire")
	s.strand(_upper_wire,[deck.position+Vector3(0.65,0.61,-0.35),Sites.NEAR+Vector3(0,3.33,-0.64)],0.027,HEMP)
	# The high shoe lifts the carriage in the center of the span, clearing the drowned spar.
	for z: float in [-0.34,0.34]:
		var points: Array[Vector3] = []
		for j in 16:
			var t := j/15.0
			points.append(Sites.NEAR.lerp(Sites.FAR,t)+Vector3(0,_wire_y(t)+0.44*sin(t*PI),z))
		s.strand(_upper_wire,points,0.028,IRON)

func _make_wreck(s: Sculpt) -> void:
	# A torn footbridge lies downstream. A sheared metal shoe remains on the near bank.
	var wreck := Sculpt.joint(self,Vector3(17.8,0.12,-16.9),"ShearedFootbridge")
	for side: float in [-1,1]:
		for z: float in [-0.48,0.48]:
			var end := Vector3(2.05*side,-0.02,z+0.17*side)
			var root := Vector3(5.07*side,0.38,z)
			_joist(s,wreck,root,end,0.16,0.18,SLEEPER)
			for k in 5:
				var pct := float(k+1)/5
				var splinter := Vector3(end.x-side*(0.14+0.13*k),0.04*k-0.06,end.z+pct*0.21-0.10)
				s.taper(wreck,end,splinter,0.057-0.004*k,0.002,END,5)
		for i in 6:
			var x := side*(4.87-i*0.42)
			s.box(wreck,Vector3(x,0.44-0.074*i,float(i%2)*0.10),Vector3(0.30,0.09,1.13),OAK,Vector3(-0.04,i*side*0.046,side*(-0.13+i*0.013)))
		s.box(wreck,Vector3(side*5.14,0.30,-0.02),Vector3(0.25,0.092,1.45),IRON)
	var spar := Vector3(0.12,0.18,-0.11)
	s.taper(wreck,spar,Vector3(-0.27,1.14,-0.86),0.104,0.053,END,8)
	s.taper(wreck,spar+Vector3(0.03,0,0.08),Vector3(0.38,0.52,-0.34),0.071,0.004,OAK,6)

func _span_rope(a: Vector3, b: Vector3) -> void:
	var diff := b-a
	var length := diff.length()
	if length > 0.001:
		_guy.transform = Transform3D(Basis(Quaternion(Vector3.UP,diff.normalized())).scaled_local(Vector3(1,length,1)),(a+b)*0.5)

func animate(stage: String, weight: float, drum_turn: float, tension: float, fraction: float, tilt: float, guide: float, boarded: float, time: float) -> void:
	var delta := clampf(time-_clock,0,0.1)
	_clock = time
	_cart.position.x = Sites.RAIL_LENGTH*weight
	_drum.rotation.y = -drum_turn
	_needle.rotation.z = lerpf(PI*0.37,-PI*0.37,clampf(tension/100,0,1))
	var color := Color("#ed674e") if tension >= 84 else (Color("#efbf58") if tension > 70 else Color("#8bc7af"))
	_indicator.albedo_color = color
	_indicator.emission = color
	_gauge_lamp.light_color = color
	_pulley.position = Sites.NEAR.lerp(Sites.FAR,fraction)+Vector3.UP*(_wire_y(fraction)+(0.44*sin(PI*fraction) if _backstay else 0.0))
	var snag := stage in ["snag","guide"]
	var side_load := sin(PI*fraction) * guide * 0.50
	var target := Vector3(0,-0.12,-side_load)
	if snag: target.z += 0.23*(1-guide)
	basket.position = basket.position.lerp(target,1-exp(-5.0*delta)) if delta > 0 else target
	basket.rotation = Vector3(tilt+side_load*0.18, tilt*0.26,tilt*0.54)
	_gate.rotation.y = lerp_angle(_gate.rotation.y,1.25 if stage in ["outbound","boarding","landed","escort","done"] else 0.0, minf(1,delta*4))
	var rider: Vector3 = basket.to_global(Vector3(0,-2.58,0))
	if stage == "boarding":
		runa.global_position = (Sites.FAR+Vector3(1.35,0.02,-0.33)).lerp(rider,smoothstep(0,1,boarded))
		runa.set_motion(0.95)
	elif stage in ["winding","slip","snag","guide","landed"]:
		runa.global_position = rider
		runa.rotation = Vector3(basket.rotation.x*0.65,1.64,basket.rotation.z*0.78-0.045)
		runa.set_motion(0)
		runa.set_pose("brace",0.84)
	_span_rope(Sites.GUIDE.lerp(Sites.CLEAT,guide)+Vector3.UP*0.67,basket.to_global(Vector3(0.42,-2.18,-0.46)))
	for index in _flags.size():
		var flag := _flags[index]
		flag.rotation.y = 0.2 + sin(time*3.6+index)*0.16 + sin(time*1.37)*0.34
		flag.rotation.z = sin(time*3.2+index)*0.11
	_water.animate(time)
	if _helper.visible:
		_helper.set_pose("work" if stage=="winding" else "idle",clampf(0.35+tension/175,0,1))
	if stage != _before:
		_before = stage
		if stage == "weight": _bell.set_swing(0.43)
	if stage == "weight": _bell.set_swing(sin(time*7.1)*exp(-time*0.22)*0.32)

func disembark() -> void:
	runa.set_pose("idle",0)
	_away = runa.global_position

func walk_survivor(to: Vector3, delta: float) -> bool:
	var offset := to-runa.global_position
	var flat := Vector2(offset.x,offset.z)
	if flat.length() > 0.05:
		runa.rotation.y = lerp_angle(runa.rotation.y,atan2(-flat.x,-flat.y),minf(1,delta*4.8))
	var limp := 1.02 + 0.29*sin(_clock*5.2)
	runa.global_position = runa.global_position.move_toward(to,delta*limp)
	runa.rotation.z = 0.055+0.038*sin(_clock*5.2)
	runa.set_motion(limp)
	return runa.global_position.distance_squared_to(to) < 0.036

func take_tag() -> void:
	_tag.hide()
	runa.set_pose("interact",0.73)

func click_ratchet() -> void:
	if DisplayServer.get_name() != "headless": _ratchet.play()

func cue(id: String, at: Vector3, level: float) -> void:
	if DisplayServer.get_name() == "headless": return
	var sound := AudioStreamPlayer3D.new()
	sound.stream = load("res://assets/audio/%s.wav"%id)
	sound.volume_db = level
	sound.unit_size = 6.0
	sound.max_distance = 36
	add_child(sound)
	sound.global_position = at+Vector3.UP
	sound.finished.connect(sound.queue_free)
	sound.play()
