extends Node3D
## The high and low kelp landings, a working netter, and the horizontal chest carrier.
const Sculpt:=preload("res://characters/visuals/mesh.gd")
const Human:=preload("res://characters/visuals/human.gd")
const SEA:=-2.06
const GREEN:=Color("#57746b")
const RED:=Color("#a6503e")
const IVORY:=Color("#dfd8b9")
const IRON:=Color("#394749")
const OAK:=Color("#98744b")
const NET:=Color("#706955")
const YELLOW:=Color("#d4a255")
var carried:=Node3D.new()
var rack_load:=Node3D.new()
var deck_crate:=Node3D.new()
var _landed:=Node3D.new()
var netter:=CharacterBody3D.new()
var _hull:=Node3D.new()
var person_nils:=Human.new()
var _edda:=Human.new()
var _ada:=Human.new()
var tether:=MeshInstance3D.new()
var gangway:=MeshInstance3D.new()
var _hanger:=MeshInstance3D.new()
var _spar:=MeshInstance3D.new()
var _chest:=Node3D.new()
var _cargo_from:=Vector3.ZERO
var _cargo_to:=Vector3.ZERO
var _high:=Vector3.ZERO
var _low:=Vector3.ZERO
var _landing:=Vector3.ZERO
var _high_lamp:MeshInstance3D
var _low_lamp:MeshInstance3D
var _colors:Array[Color]=[RED,GREEN,Color("#637d91")]

func prepare(rack:Vector3,kelp:Vector3,deep:Vector3,watch:Vector3,adrift:Vector3,variant:int) -> void:
	var s:=Sculpt.new()
	_high=kelp
	_low=deep
	_landing=kelp
	for root in [carried,rack_load,deck_crate,_landed,_chest]:
		add_child(root)
		_case(s,root,_colors[variant])
		root.hide()
	rack_load.position=rack+Vector3(-.88,.51,.46)
	rack_load.show()
	var table:=Sculpt.joint(self,rack+Vector3(-.88,.12,.46),"DispatchBench")
	s.box(table,Vector3(0,.21,0),Vector3(.89,.085,.67),OAK)
	s.box(table,Vector3(0,.09,0),Vector3(.74,.19,.53),GREEN)
	s.box(table,Vector3(.27,.27,.04),Vector3(.19,.082,.16),IRON)
	s.taper(table,Vector3(.25,.29,.03),Vector3(.22,.64,.015),.013,.008,IRON)
	# Separate piles for the deep-water steps. A cedar smokehouse and drying racks identify this village.
	var hut:=Sculpt.joint(self,Vector3(-83.45,SEA+3.6,52.8),"KelpHouse")
	hut.rotation.y=.19
	s.box(hut,Vector3(0,.12,0),Vector3(3.28,.30,2.6),IRON)
	s.box(hut,Vector3(0,1.14,0),Vector3(3,1.91,2.38),RED)
	for i in 17:
		s.box(hut,Vector3(-1.45+i*.181,1.12,1.21),Vector3(.16,1.87,.057),RED.lightened(.043*(i%3)))
	for side:float in [-1,1]:
		s.box(hut,Vector3(.83*side,2.28,0),Vector3(1.86,.13,2.75),IVORY,Vector3(0,0,-side*.39))
		s.box(hut,Vector3(1.48*side,1.11,1.235),Vector3(.095,1.99,.078),IVORY)
	s.box(hut,Vector3(-.70,1.02,1.25),Vector3(.68,1.70,.08),OAK)
	s.box(hut,Vector3(.65,1.34,1.26),Vector3(.86,.68,.08),IVORY)
	s.glow(hut,Vector3(.65,1.34,1.315),Vector3(.68,.51,.023),Color("#f5c488"))
	s.box(hut,Vector3(.65,1.34,1.34),Vector3(.044,.52,.022),GREEN)
	for i in 3:
		var rack_at:=Vector3(1.6+i*.65,-.45,1.40+i*.19)
		var far:=rack_at+Vector3(-.16,.04,1.77)
		s.taper(hut,rack_at,rack_at+Vector3.UP*1.72,.041,.033,OAK)
		s.taper(hut,far,far+Vector3.UP*1.72,.041,.033,OAK)
		s.taper(hut,rack_at+Vector3.UP*1.65,far+Vector3.UP*1.65,.027,.026,OAK)
		for j in 8:
			var p:=rack_at.lerp(far,j*.12)+Vector3.UP*1.60
			s.strand(hut,[p,p+Vector3(.04,-.27,.06),p+Vector3(.08,-.52-.17*sin(j*3),.09)],.039,GREEN.darkened(.32+j%2*.09))
	_high_lamp=_kelp_jetty(s,kelp,Vector3(-83,SEA+3.2,54.0))
	_low_lamp=_kelp_jetty(s,deep,Vector3(-81,SEA+2.75,52.0))
	_low_lamp.hide()
	netter.position=adrift
	netter.collision_layer=4
	netter.collision_mask=1
	netter.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	add_child(netter)
	var shape:=BoxShape3D.new()
	shape.size=Vector3(1.34,.70,3.1)
	var collision:=CollisionShape3D.new()
	collision.shape=shape
	collision.position.y=.12
	netter.add_child(collision)
	netter.add_child(_hull)
	for side:float in [-1,1]:
		var points:Array[Vector3]=[Vector3(0,.71,-1.83),Vector3(.55*side,.64,-1.20),Vector3(.76*side,.59,-.16),Vector3(.72*side,.58,1.39)]
		for i in 5:
			var planks:Array[Vector3]=[]
			for p in points: planks.append(Vector3(p.x*(1-.054*i),p.y-.11*i,p.z))
			s.strand(_hull,planks,.095,IVORY if i==0 else GREEN.darkened(i*.04))
		for i in 5:
			var z:float=-1.15+i*.54
			s.taper(_hull,Vector3(.55*side,.15,z),Vector3(.68*side,.57,z),.044,.038,OAK)
	s.box(_hull,Vector3(0,.28,1.38),Vector3(1.35,.58,.094),GREEN)
	s.box(_hull,Vector3(0,.33,0),Vector3(1.17,.091,2.55),OAK)
	s.box(_hull,Vector3(0,.56,.77),Vector3(1.35,.085,.32),OAK)
	s.box(_hull,Vector3(-.22,.59,-.71),Vector3(.51,.36,.58),RED)
	for i in 6:
		var thread:Array[Vector3]=[]
		for j in 19:
			var t:=TAU*j/18
			thread.append(Vector3(.38+.17*cos(t),.4+i*.029,.25+.29*sin(t)))
		s.strand(_hull,thread,.024,NET)
	s.taper(_hull,Vector3(.59,.37,-.71),Vector3(.59,1.91,-.71),.038,.026,IRON)
	s.glow(_hull,Vector3(.59,1.93,-.71),Vector3(.17,.20,.17),Color("#ffc579"))
	person_nils.role="traps"
	_hull.add_child(person_nils)
	person_nils.position=Vector3(-.21,.39,.51)
	person_nils.set_pose("brace",.83)
	_edda.role="line_tender"
	add_child(_edda)
	_edda.position=_high+Vector3(-.82,.66,.22)
	_edda.set_pose("work",.43)
	_ada.role="runner"
	add_child(_ada)
	_ada.hide()
	for mesh in [tether,_hanger,_spar,gangway]:
		add_child(mesh)
		var piece:=BoxMesh.new()
		piece.size=Vector3(.54,.087,1) if mesh==gangway else (Vector3(.12,.15,1) if mesh==_spar else Vector3(.026,.026,1))
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=OAK if mesh==gangway else (YELLOW if mesh==_spar else NET)
		piece.material=mat
		mesh.mesh=piece
		mesh.hide()
	s.bake()

func _case(s:Sculpt,body:Node3D,tint:Color) -> void:
	s.box(body,Vector3.ZERO,Vector3(.51,.29,.39),tint)
	s.box(body,Vector3(0,.161,0),Vector3(.54,.066,.413),tint.lightened(.19))
	for side:float in [-1,1]:
		s.box(body,Vector3(.186*side,.028,0),Vector3(.028,.329,.420),IRON)
		s.box(body,Vector3(.186*side,.102,.219),Vector3(.05,.075,.028),YELLOW)
	s.box(body,Vector3(0,.2,0),Vector3(.18,.014,.055),IVORY)
	s.box(body,Vector3(0,.201,0),Vector3(.052,.014,.14),IVORY)
	s.strand(body,[Vector3(-.071,.195,.04),Vector3(-.071,.226,.04),Vector3(.071,.226,.04),Vector3(.071,.195,.04)],.013,IRON)

func _kelp_jetty(s:Sculpt,at:Vector3,uphill:Vector3) -> MeshInstance3D:
	var signpost:=Sculpt.joint(self,at,"TideSteps")
	var dir:=(uphill-at).normalized()
	for i in 9:
		var p:=at.lerp(uphill,float(i)/9)-at
		var tilt:=atan2(dir.x,dir.z)
		s.box(signpost,p+Vector3.UP*.57,Vector3(1.32,.12,.56),OAK.darkened((i%3)*.06),Vector3(0,tilt,0))
		if i%2==0:
			var offset:=Vector3(dir.z,0,-dir.x)*.65
			for side:float in [-1,1]:
				var high:=p+offset*side+Vector3.UP*.99
				s.taper(signpost,Vector3(high.x,-.34,high.z),high,.055,.044,OAK)
	for roller in 6:
		var z:float=-.32+roller*.12
		s.taper(signpost,Vector3(-.40,.68,z),Vector3(.40,.68,z),.041,.041,YELLOW,12)
	for side:float in [-1,1]:
		s.box(signpost,Vector3(.43*side,.62,-.01),Vector3(.08,.14,.82),IRON)
	var jetty_body:=StaticBody3D.new()
	jetty_body.collision_layer=1
	jetty_body.collision_mask=0
	var platform:=CollisionShape3D.new()
	var jetty_shape:=BoxShape3D.new()
	jetty_shape.size=Vector3(1.28,1.05,.84)
	platform.shape=jetty_shape
	platform.position.y=.09
	jetty_body.add_child(platform)
	signpost.add_child(jetty_body)
	s.taper(signpost,Vector3(-.75,.30,.23),Vector3(-.75,1.68,.23),.064,.054,GREEN)
	var lamp:=MeshInstance3D.new()
	var tex:=SphereMesh.new()
	tex.radius=.13
	tex.height=.27
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#ffdab0")
	mat.emission_enabled=true
	mat.emission=Color("#ffb96c")
	mat.emission_energy_multiplier=2.7
	tex.material=mat
	lamp.mesh=tex
	lamp.position=Vector3(-.75,1.63,.23)
	signpost.add_child(lamp)
	return lamp

func lower_station(low:bool) -> void:
	_landing=_low if low else _high
	_high_lamp.visible=not low
	_low_lamp.visible=low
	_edda.position=_landing+Vector3(-.82,.66,.22)

func start_sling(from:Vector3,to:Vector3) -> void:
	_cargo_from=from
	_cargo_to=to+Vector3.UP*.75
	_line(_spar,_cargo_from+Vector3.UP*1.88,_cargo_to+Vector3.UP*1.88)
	_spar.show()
	_hanger.show()
	_chest.show()
	move_sling(Vector2(0,.18),0)

func move_sling(travel:Vector2,sway:float) -> void:
	var origin:=_cargo_from.lerp(_cargo_to,travel.x)
	var tangent:=(_cargo_to-_cargo_from).normalized().cross(Vector3.UP)
	var hook:=origin+Vector3.UP*(travel.y*1.29)+tangent*sway*.55
	_chest.global_position=hook
	_chest.rotation.z=sway*.32
	_line(_hanger,origin+Vector3.UP*1.88,hook+Vector3.UP*.17)

func finish_sling() -> void:
	_landed.global_position=_cargo_to
	_landed.show()
	_chest.hide()
	_hanger.hide()
	_spar.hide()
	_edda.set_pose("interact",.75)

func draw_rope(a:Vector3,b:Vector3) -> void: _line(tether,a,b)
func _line(mesh:MeshInstance3D,a:Vector3,b:Vector3) -> void:
	var v:=b-a
	mesh.position=(a+b)*.5
	var z:=v.normalized()
	var reference:=Vector3.RIGHT if absf(z.y)>.97 else Vector3.UP
	var x:=reference.cross(z).normalized()
	mesh.basis=Basis(x,z.cross(x),z*maxf(.02,v.length()))

func bob(t:float) -> void:
	_hull.rotation.z=sin(t*1.11)*.042
	_hull.position.y=.047*sin(t*1.32)

func walk_board(a:Vector3,b:Vector3,t:float,motion:float) -> void:
	if person_nils.get_parent()!=self: person_nils.reparent(self)
	_line(gangway,a-Vector3.UP*.075,b-Vector3.UP*.075)
	person_nils.global_position=a.lerp(b,t)+Vector3.UP*.027*sin(t*TAU*3.0)
	person_nils.rotation=Vector3(0,atan2(a.x-b.x,a.z-b.z),.09)
	person_nils.set_pose("idle",0)
	person_nils.set_motion(motion*.80)

func board_patient(deck:Node3D) -> void:
	person_nils.reparent(deck,false)
	person_nils.position=Vector3(.45,.33,1.62)
	person_nils.rotation=Vector3(-.13,.85,.10)
	person_nils.set_motion(0)
	person_nils.set_pose("brace",.75)
	gangway.hide()

func unload_patient(at:Vector3) -> void:
	person_nils.reparent(self,false)
	person_nils.position=at+Vector3(.93,.08,-.44)
	person_nils.rotation=Vector3(0,-1.8,.06)
	_ada.position=at+Vector3(1.27,.08,-1.41)
	_ada.show()
	_ada.rotation.y=-.3
	_ada.set_pose("interact",.65)

func finish_patient() -> void:
	person_nils.set_pose("idle",0)
