extends Node3D
## Runa's launch, leading marks, hazards, and the old lifeboat's remains in the outer inlet.
const Model := preload("res://story/pilot/launch.gd")
const Land := preload("res://story/pilot/skerries.gd")
const Sculpt := preload("res://characters/visuals/mesh.gd")
const DEPART := Vector3(-31,-2.06,36)
const BEACONS := [Vector3(-66,-2.06,110),Vector3(-131,-2.06,152)]
const WRECK := Vector3(-160,-2.06,95)
const RETURN := Vector3(-32,-2.06,43)
const IRON := Color("#344349")
const RUST := Color("#915a42")
const IVORY := Color("#e1daca")
const RED := Color("#bd4d39")
const GREEN := Color("#476e63")
const BRASS := Color("#c29b5c")

var boat := CharacterBody3D.new()
var deck := Model.new()
var _lenses: Array[StandardMaterial3D] = []
var _lights: Array[OmniLight3D] = []
var _buoys: Array[Node3D] = []
var _on: Array[bool] = [false,false]
var _clock := 0.0
var _book: Node3D
var _land := Land.new()

func _ready() -> void:
	boat.name = "PilotLaunch"
	boat.position = DEPART
	boat.collision_layer = 16
	boat.collision_mask = 1|4
	boat.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_child(boat)
	deck.name="Deck"
	boat.add_child(deck)
	var section := CollisionShape3D.new()
	var convex := ConvexPolygonShape3D.new()
	var vertices := PackedVector3Array()
	for edge in [Vector2(0,-2.36),Vector2(0.84,-1.38),Vector2(1.01,0.35),Vector2(0.86,2.17),Vector2(-0.86,2.17),Vector2(-1.01,0.35),Vector2(-0.84,-1.38)]:
		for height: float in [-0.35,0.46]:
			vertices.append(Vector3(edge.x,height,edge.y))
	convex.points = vertices
	section.shape = convex
	boat.add_child(section)
	add_child(_land)
	var s := Sculpt.new()
	for index in 2: _make_buoy(s,index)
	_make_wreck(s)
	s.bake()

func set_occupied(occupied:bool) -> void:
	deck.set_occupied(occupied)

func set_helm(rudder: float, speed_ratio: float) -> void:
	deck.set_helm(rudder,speed_ratio)
	deck.set_heading(boat.global_rotation.y)

func set_contact(rotor: float, green: bool) -> void:
	deck.set_contact(rotor,green)

func mark_lit(index: int) -> void:
	if index >= 0 and index < 2:
		_on[index] = true
		_lights[index].visible = true
		_lenses[index].emission_energy_multiplier = 4.0
		_lenses[index].albedo_color = Color("#fff4bc") if index == 0 else Color("#a3f0d3")
		deck.signal_lit(index)
		deck.set_contact(-1,false)

func retrieve_record() -> void:
	if _book: _book.hide()

func _physics_process(delta: float) -> void:
	_clock += delta
	for i in _buoys.size():
		var buoy := _buoys[i]
		var t := _clock + float(i)*2.7
		buoy.position.y = DEPART.y+sin(t*1.52)*0.055
		buoy.rotation = Vector3(0.033*sin(1.19*t),0.32*i,0.053*sin(t*1.60))
		if _on[i]:
			var pulse := maxf(0,1-pow(fmod(t+0.15,2.6)*1.1,2))
			_lenses[i].emission_energy_multiplier = 1.3+2.8*pulse
			_lights[i].light_energy = 0.65+1.7*pulse

func _collider(parent: Node3D, at: Vector3, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position=at
	var piece := CollisionShape3D.new()
	piece.shape=shape
	body.add_child(piece)
	parent.add_child(body)

func _make_buoy(s: Sculpt, index: int) -> void:
	var buoy := Sculpt.joint(self,BEACONS[index],"InnerCan" if index==0 else "OuterConical")
	_buoys.append(buoy)
	var paint := RED if index == 0 else GREEN
	s.taper(buoy,Vector3.DOWN*0.42,Vector3.UP*0.26,0.62,0.93,IRON,24)
	s.taper(buoy,Vector3.UP*0.26,Vector3.UP*0.74,0.94,0.86 if index==0 else 0.62,paint,24)
	s.taper(buoy,Vector3.UP*0.49,Vector3.UP*0.61,0.935 if index==0 else 0.79,0.90 if index==0 else 0.72,IVORY,24)
	s.taper(buoy,Vector3.UP*0.74,Vector3.UP*0.80,0.89 if index==0 else 0.66,0.81 if index==0 else 0.59,IRON,24)
	for j in 4:
		var theta:=TAU*float(j)/4
		var lo := Vector3(cos(theta)*0.54,0.77,sin(theta)*0.54)
		var hi := Vector3(cos(theta)*0.27,2.12,sin(theta)*0.27)
		s.taper(buoy,lo,hi,0.045,0.034,paint,7)
		s.taper(buoy,lo.lerp(hi,0.46),Vector3(hi.z,2.12,-hi.x),0.021,0.021,IRON,6)
	s.taper(buoy,Vector3.UP*2.11,Vector3.UP*2.20,0.40,0.39,IRON,16)
	# A square can and a pointed cone are readable even before their lamps work.
	if index == 0:
		s.box(buoy,Vector3(0,2.76,0),Vector3(0.41,0.33,0.41),RED)
	else:
		s.taper(buoy,Vector3.UP*2.58,Vector3.UP*2.99,0.28,0.006,GREEN,12)
	s.taper(buoy,Vector3.UP*2.20,Vector3.UP*2.59,0.031,0.034,BRASS,8)
	var globe := MeshInstance3D.new()
	var lens := CylinderMesh.new()
	lens.top_radius = 0.160
	lens.bottom_radius=0.17
	lens.height=0.33
	lens.radial_segments=16
	var mat := StandardMaterial3D.new()
	mat.albedo_color=Color("#7e988b")
	mat.emission_enabled=true
	mat.emission=Color("#ffde8e") if index == 0 else Color("#93ffcb")
	mat.emission_energy_multiplier=0.07
	lens.material=mat
	globe.mesh=lens
	globe.position.y=2.40
	buoy.add_child(globe)
	_lenses.append(mat)
	var light := OmniLight3D.new()
	light.position.y=2.41
	light.light_color=mat.emission
	light.omni_range=9.5
	buoy.add_child(light)
	light.hide()
	_lights.append(light)
	for j in 5:
		s.taper(buoy,Vector3.UP*(2.23+j*0.072),Vector3.UP*(2.24+j*0.072),0.173,0.175,BRASS,18)
	var body := CylinderShape3D.new()
	body.height=2.2
	body.radius=0.91
	_collider(self,BEACONS[index]+Vector3.UP*0.40,body)
	# Bolted enamel number plates on both faces identify the marks at working distance.
	for side: float in [-1,1]:
		s.box(buoy,Vector3(0,1.41,0.37*side),Vector3(0.41,0.47,0.031),IVORY)
		for slot in index+1:
			s.box(buoy,Vector3((float(slot)-0.5*index)*0.117,1.41,0.390*side),Vector3(0.058,0.29,0.027),IRON)

func _make_wreck(s: Sculpt) -> void:
	var hulk := Sculpt.joint(self,WRECK,"TheWinterPassenger")
	hulk.rotation = Vector3(0.04,-0.76,-0.24)
	var wood := Color("#74604c")
	for side: float in [-1,1]:
		for i in 8:
			var z: float = -3.70+i*0.97
			var width := maxf(0.13,1.12*(1.0-pow(absf(z)/4.2,2)))
			if not (side<0 and i in [4,5]):
				s.strand(hulk,[Vector3(side*width*0.56,-0.16,z),Vector3(side*width,0.37,z),Vector3(side*width*1.01,0.85+0.12*sin(i*1.7),z)],0.085,wood)
		for j in 3:
			var p: Array[Vector3]=[]
			for i in 11:
				var z := -4.05+i*0.78
				var w := maxf(0.04,1.12*(1-pow(absf(z)/4.2,2)))
				if side<0 and i==6: break
				p.append(Vector3(side*w*(0.83+j*0.055),0.11+0.17*j,z))
			s.strand(hulk,p,0.085,wood.darkened(0.13*j))
	s.taper(hulk,Vector3(0.31,-0.17,-1.21),Vector3(-0.95,3.72,-1.49),0.12,0.06,wood,11)
	s.strand(hulk,[Vector3(-0.94,3.7,-1.49),Vector3(-0.80,1.62,0.58),Vector3(-0.76,0.45,2.56)],0.014,IRON)
	s.box(hulk,Vector3(0,0.37,-2.4),Vector3(1.14,0.09,0.32),wood)
	var trunk := Sculpt.joint(hulk,Vector3(0.34,0.53,-2.30),"LogLocker")
	s.box(trunk,Vector3.ZERO,Vector3(0.57,0.27,0.44),IRON)
	s.box(trunk,Vector3(0,0.23,-0.16),Vector3(0.58,0.043,0.44),RUST,Vector3(-1.1,0,0))
	_book=Sculpt.joint(trunk,Vector3(0,0.17,0.02),"WatchRoll")
	s.box(_book,Vector3.ZERO,Vector3(0.39,0.055,0.26),Color("#b9a478"))
	s.box(_book,Vector3(0,0.035,0),Vector3(0.41,0.025,0.27),Color("#974832"))
	s.box(_book,Vector3(-0.11,0.052,0),Vector3(0.032,0.015,0.285),BRASS)
	var mesh := BoxShape3D.new()
	mesh.size=Vector3(1.87,1.50,6.85)
	_collider(hulk,Vector3(0,0.12,0),mesh)
