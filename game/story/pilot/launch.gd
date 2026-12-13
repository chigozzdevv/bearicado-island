extends Node3D
## Working launch built on transverse stations. All fittings use the hull's waterline as datum.
const Sculpt := preload("res://characters/visuals/mesh.gd")
const NAVY := Color("#294e53")
const DARK := Color("#29393a")
const BRASS := Color("#bb9a64")
const WOOD := Color("#98714e")
const PALE := Color("#dfd7bb")
const RED := Color("#ac5042")
const SECTIONS := [Vector3(-2.37,0.028,1.00),Vector3(-2.09,0.41,0.94),Vector3(-1.58,0.75,0.86),Vector3(-0.89,0.96,0.80),Vector3(0.03,1.03,0.77),Vector3(1.12,1.01,0.79),Vector3(2.11,0.86,0.85)]
const HAND := Color("#3c413e")
var wheel := Node3D.new()
var speed_needle := Node3D.new()
var compass := Node3D.new()
var wiper := Node3D.new()
var _arc_lamp: MeshInstance3D
var _signals: Array[MeshInstance3D]=[]
var _sleeves: Array[MeshInstance3D]=[]
var _hands: Array[Node3D]=[]
var _mat := ShaderMaterial.new()

func _ready() -> void:
	var s:=Sculpt.new()
	_hull(s)
	_console(s)
	_wheel(s)
	s.bake()
	_mat.shader=preload("res://story/crossing/surface.gdshader")
	_mat.set_shader_parameter("boards",preload("res://assets/textures/timber.jpg"))
	for n in find_children("Mesh","MeshInstance3D",true,false): n.material_override=_mat
	set_helm(0,0)
	set_contact(-1,false)
	set_occupied(false)

func _hull(s: Sculpt) -> void:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width: Array[float]=[0.13,0.59,0.82,0.91,0.97,1.0]
	var height: Array[float]=[-0.33,-0.19,0.03,0.32,0.78,1.0]
	var paint: Array[Color]=[Color("#533d32"),Color("#844c39"),NAVY,NAVY.darkened(0.09),PALE]
	for side: float in [-1,1]:
		for i in SECTIONS.size()-1:
			for j in width.size()-1:
				var a:Vector3=SECTIONS[i]
				var b:Vector3=SECTIONS[i+1]
				var p:=[Vector3(side*a.y*width[j],height[j]*a.z,a.x),Vector3(side*b.y*width[j],height[j]*b.z,b.x),Vector3(side*b.y*width[j+1],height[j+1]*b.z,b.x),Vector3(side*a.y*width[j+1],height[j+1]*a.z,a.x)]
				for k:int in [0,1,2,0,2,3]:
					surface.set_color(paint[j].srgb_to_linear())
					surface.set_normal(Vector3(side,(-0.37 if j<3 else -0.11),0.02).normalized())
					surface.add_vertex(p[k])
			s.taper(self,Vector3(side*SECTIONS[i].y,SECTIONS[i].z,SECTIONS[i].x),Vector3(side*SECTIONS[i+1].y,SECTIONS[i+1].z,SECTIONS[i+1].x),0.037,0.037,WOOD,9)
	var finish:=StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo=true
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	finish.roughness=0.72
	surface.set_material(finish)
	var skin:=MeshInstance3D.new()
	skin.mesh=surface.commit()
	add_child(skin)
	s.box(self,Vector3(0,0.30,2.10),Vector3(1.71,1.06,0.07),NAVY)
	for i in 15:
		var z:float=-2.05+i*0.284
		var beam:=0.0
		var sheer:=0.0
		for j in SECTIONS.size()-1:
			if z>=SECTIONS[j].x and z<=SECTIONS[j+1].x:
				var t:=inverse_lerp(float(SECTIONS[j].x),float(SECTIONS[j+1].x),z)
				beam=lerpf(float(SECTIONS[j].y),float(SECTIONS[j+1].y),t)
				sheer=lerpf(float(SECTIONS[j].z),float(SECTIONS[j+1].z),t)
				break
		var floor_y:=sheer-0.055 if z < -0.86 else 0.29
		s.box(self,Vector3(0,floor_y,z),Vector3(beam*(1.80 if z<-.86 else 1.62),0.074,0.266),WOOD.darkened(0.05+0.055*(i%4)))
		for side:float in [-1,1]:
			s.box(self,Vector3(side*beam*0.88,0.48,z),Vector3(0.074,0.46,0.055),NAVY.lightened(0.12),Vector3(0,0,-side*0.13))
	# Bollards, forehatch, dip rail and mooring line on the foredeck.
	s.box(self,Vector3(0,0.89,-1.55),Vector3(0.55,0.11,0.49),NAVY)
	s.box(self,Vector3(0,0.96,-1.55),Vector3(0.59,0.045,0.52),WOOD)
	for side:float in [-1,1]:
		var rail:Array[Vector3]=[]
		for v in [Vector3(0.33,0.96,-2.11),Vector3(0.70,0.87,-1.58),Vector3(0.91,0.81,-0.89)]:
			var a:=Vector3(v.x*side,v.y,v.z)
			s.taper(self,a,a+Vector3.UP*0.27,0.020,0.019,PALE,8)
			rail.append(a+Vector3.UP*0.27)
		s.strand(self,rail,0.022,PALE)
		s.box(self,Vector3(side*0.48,0.95,-1.61),Vector3(0.06,0.07,0.19),DARK)
		s.taper(self,Vector3(side*.48,1.005,-1.75),Vector3(side*.48,1.005,-1.48),.022,.022,BRASS)
		for i in 4:
			var rope:Array[Vector3]=[]
			for j in 19:
				var a:=TAU*float(j)/18
				rope.append(Vector3(-0.25+cos(a)*(0.077+i*0.011),0.87+i*0.013,-1.09+sin(a)*(0.12+i*0.018)))
			if side<0: s.strand(self,rope,.012,Color("#ad9870"))
	s.box(self,Vector3(0,0.56,1.55),Vector3(1.47,0.092,0.35),WOOD)
	# Bow searchlight with a separate lens, guard, and beam.
	s.taper(self,Vector3(0,.96,-1.96),Vector3(0,1.12,-1.96),.041,.045,BRASS)
	s.taper(self,Vector3(0,1.15,-1.82),Vector3(0,1.15,-2.11),.095,.147,NAVY)
	s.taper(self,Vector3(0,1.15,-2.109),Vector3(0,1.15,-2.126),.147,.138,BRASS,24)
	s.glow(self,Vector3(0,1.15,-2.131),Vector3(.193,.171,.008),Color("#eddaab"))
	var spot:=SpotLight3D.new()
	spot.position=Vector3(0,1.15,-2.15)
	spot.rotation.x=-0.09
	spot.light_color=Color("#ffe4ad")
	spot.spot_range=30
	spot.spot_angle=24
	spot.light_energy=2.6
	add_child(spot)

func _console(s:Sculpt) -> void:
	s.box(self,Vector3(0,.71,-.16),Vector3(1.60,.80,.36),NAVY)
	s.box(self,Vector3(0,1.12,-.13),Vector3(1.66,.14,.51),WOOD)
	_paper_chart(s)
	s.box(self,Vector3(0,1.17,.151),Vector3(1.59,.039,.042),PALE)
	s.box(self,Vector3(.36,.99,.055),Vector3(.67,.24,.036),DARK)
	# Pilothouse screen. A slender sill below the horizon and no centre mullion.
	for side:float in [-1,1]:
		var lo:=Vector3(side*.80,1.165,-.32)
		var hi:=Vector3(side*.72,1.77,-.47)
		s.taper(self,lo,hi,.027,.023,DARK)
		s.taper(self,hi,Vector3(side*.89,.83,.52),.017,.019,PALE)
		s.taper(self,Vector3(side*.79,1.23,-.30),Vector3(side*.79,1.23,-.11),.022,.022,BRASS)
	s.taper(self,Vector3(-.72,1.77,-.47),Vector3(.72,1.77,-.47),.020,.020,DARK,10)
	var pane:=BoxMesh.new()
	pane.size=Vector3(1.45,.55,.006)
	var glass:=StandardMaterial3D.new()
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color=Color(.56,.71,.75,.065)
	glass.roughness=.19
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	pane.material=glass
	var windshield:=MeshInstance3D.new()
	windshield.mesh=pane
	windshield.position=Vector3(0,1.47,-.4)
	windshield.rotation.x=-.24
	windshield.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(windshield)
	s.taper(self,Vector3(-.53,1.23,-.31),Vector3(-.29,1.50,-.38),.011,.007,DARK)
	s.taper(self,Vector3(-.44,1.55,-.405),Vector3(-.16,1.448,-.38),.010,.010,DARK)
	var dial:=Vector3(.35,1.005,.083)
	for g in [dial, Vector3(.606,1.005,.083)]:
		s.taper(self,g,g+Vector3.BACK*.016,.082,.084,BRASS,28)
		s.taper(self,g+Vector3.BACK*.017,g+Vector3.BACK*.021,.073,.073,PALE,28)
		for i in 11:
			var ang:float=deg_to_rad(-137+i*27.4)
			var dir:=Vector3(sin(ang),cos(ang),0)
			s.taper(self,g+dir*.055+Vector3.BACK*.024,g+dir*.064+Vector3.BACK*.024,.002,.002,DARK,5)
	speed_needle.position=dial+Vector3.BACK*.027
	add_child(speed_needle)
	s.taper(speed_needle,Vector3.ZERO,Vector3.UP*.055,.006,.002,RED)
	s.taper(self,Vector3(.605,1.002,.109),Vector3(.644,1.036,.109),.006,.002,RED)
	compass.position=Vector3(-.54,1.22,-.10)
	add_child(compass)
	s.taper(self,compass.position-Vector3.UP*.032,compass.position+Vector3.UP*.012,.092,.087,BRASS,24)
	s.taper(compass,Vector3.UP*.012,Vector3.UP*.019,.077,.074,PALE,24)
	s.taper(compass,Vector3(0,.020,.062),Vector3(0,.020,-.065),.005,.008,RED,6)
	# The contact dial swings across a painted green sector while servicing a mark.
	var contact:=Vector3(.08,1.233,-.095)
	s.taper(self,contact-Vector3.UP*.02,contact,.095,.093,BRASS,24)
	s.taper(self,contact,contact+Vector3.UP*.006,.086,.086,DARK,24)
	for i in 12:
		var angle:=TAU*(.52+float(i)*.33/11)
		var d:=Vector3(sin(angle),0,-cos(angle))
		s.taper(self,contact+Vector3.UP*.009+d*.061,contact+Vector3.UP*.009+d*.079,.006,.006,Color("#8fb876"))
	wiper.position=contact+Vector3.UP*.016
	add_child(wiper)
	s.taper(wiper,Vector3.ZERO,Vector3.FORWARD*.073,.007,.002,PALE)
	_arc_lamp=_lamp(Vector3(.20,1.215,-.09),.023)
	for i in 2: _signals.append(_lamp(Vector3(.44+i*.089,1.228,-.09),.019))
	s.taper(self,Vector3(.70,.91,.19),Vector3(.70,1.14,.32),.028,.022,BRASS)
	s.oval(self,Vector3(.70,1.15,.33),Vector3(.075,.060,.085),RED)

func _paper_chart(s:Sculpt) -> void:
	var chart:=Sculpt.joint(self,Vector3(-.265,1.199,-.12),"PilotCard")
	chart.rotation.y=-.085
	var ink:=Color("#52665e")
	var redlead:=Color("#ac5543")
	var paper:=Color("#c6bc97")
	s.box(chart,Vector3.ZERO,Vector3(.43,.004,.31),paper)
	s.box(chart,Vector3(-.09,.002,-.004),Vector3(.15,.003,.30),paper.lightened(.035))
	for axis in 2:
		for j in 8:
			var k:float=-.19+j*.053
			if axis==0: s.strand(chart,[Vector3(k,.004,-.14),Vector3(k,.004,.14)],.00048,Color("#9f9f84"))
			elif absf(k)<.13: s.strand(chart,[Vector3(-.20,.004,k),Vector3(.2,.004,k)],.00048,Color("#9f9f84"))
	var islands:Array[Vector2]=[Vector2(-.095,-.062),Vector2(.086,-.055),Vector2(.119,.06),Vector2(-.154,.076)]
	for i in islands.size():
		for j in 3:
			var line:Array[Vector3]=[]
			for k in 33:
				var a:=TAU*k/32
				var radial:=.016+j*.009+.0043*sin(a*4.+i)+.0054*cos(a*3.+i)
				line.append(Vector3(islands[i].x+cos(a)*radial*(1.07+.135*i),.006,islands[i].y+sin(a)*radial*.80))
			s.strand(chart,line,.0010,ink)
	var path:Array[Vector3]=[Vector3(-.18,.009,.02),Vector3(-.075,.009,.015),Vector3(.018,.009,-.052),Vector3(.076,.009,.013),Vector3(.16,.009,-.022)]
	for m in path.size()-1:
		for j in 4:
			s.strand(chart,[path[m].lerp(path[m+1],j*.25),path[m].lerp(path[m+1],j*.25+.15)],.0017,redlead)
	for side:float in [-1,1]:
		s.box(chart,Vector3(.185*side,.009,-.119),Vector3(.032,.011,.061),BRASS)
	s.taper(chart,Vector3(-.153,.012,.105),Vector3(.025,.012,.136),.005,.005,Color("#9b643d"),7)
	s.taper(chart,Vector3(.025,.012,.136),Vector3(.039,.012,.138),.005,.0005,ink,7)

func _lamp(at:Vector3,r:float) -> MeshInstance3D:
	var mesh:=SphereMesh.new()
	mesh.radius=r
	mesh.height=r*1.35
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#304142")
	mat.emission_enabled=true
	mat.emission=Color("#79e3a0")
	mat.emission_energy_multiplier=0.0
	mesh.material=mat
	var led:=MeshInstance3D.new()
	led.mesh=mesh
	led.position=at
	add_child(led)
	return led

func _wheel(s:Sculpt) -> void:
	wheel.position=Vector3(-.09,.99,.43)
	add_child(wheel)
	s.taper(self,Vector3(-.09,.98,.02),wheel.position,.067,.045,DARK)
	var rim:Array[Vector3]=[]
	for i in 57:
		var a:=TAU*float(i)/56
		rim.append(Vector3(cos(a)*.269,sin(a)*.269,0))
	s.strand(wheel,rim,.023,WOOD)
	for i in 3:
		var a:=TAU*i/3+.50
		var tip:=Vector3(cos(a)*.263,sin(a)*.263,0)
		s.taper(wheel,Vector3(0,0,-.026),tip,.018,.012,BRASS)
	s.taper(wheel,Vector3.FORWARD*.035,Vector3.BACK*.040,.058,.051,DARK,24)
	s.taper(wheel,Vector3.BACK*.040,Vector3.BACK*.049,.041,.037,BRASS,24)
	for side:float in [-1,1]:
		var hand:=Sculpt.joint(wheel,Vector3(side*.248,.101,.004),"PortGlove" if side<0 else "StarboardGlove")
		_hands.append(hand)
		s.oval(hand,Vector3(side*.018,-.019,.045),Vector3(.097,.140,.092),HAND,Vector3(0,0,-side*.19))
		for j in 4:
			var y:=.037-float(j)*.025
			s.strand(hand,[Vector3(side*.035,y,.044),Vector3(side*.047,y+.008,.007),Vector3(side*.025,y+.010,-.033),Vector3(-side*.005,y+.009,-.036)],.012+float(j%2)*.001,HAND.lightened(.055))
			s.taper(hand,Vector3(side*.031,y+.001,.072),Vector3(side*.010,y-.015,.079),.0024,.0018,Color("#76766a"),5)
		s.strand(hand,[Vector3(-side*.014,.007,.058),Vector3(-side*.041,.017,.034),Vector3(-side*.033,.045,.003)],.018,HAND)
		var arm:=MeshInstance3D.new()
		var sleeve:=CylinderMesh.new()
		sleeve.top_radius=.073
		sleeve.bottom_radius=.108
		sleeve.height=1.0
		sleeve.radial_segments=14
		var material:=StandardMaterial3D.new()
		material.albedo_color=Color("#3c4b4b")
		material.roughness=0.96
		sleeve.material=material
		arm.mesh=sleeve
		add_child(arm)
		_sleeves.append(arm)
		s.taper(hand,Vector3(side*.017,-.033,.079),Vector3(side*.024,-.041,.135),.054,.065,Color("#55574c"),14)
		s.taper(hand,Vector3(side*.024,-.041,.121),Vector3(side*.026,-.043,.137),.065,.066,Color("#958a6c"),14)

func set_helm(rudder:float,speed_ratio:float) -> void:
	wheel.rotation.z=-clampf(rudder,-1,1)*.65
	speed_needle.rotation.z=deg_to_rad(137.0-274.0*clampf(speed_ratio,0,1))
	for i in _sleeves.size():
		var side:float=-1 if i==0 else 1
		var shoulder:=Vector3(side*.63,.70,1.21)
		var wrist:Vector3=wheel.transform*_hands[i].transform*Vector3(side*.024,-.042,.122)
		var v:=wrist-shoulder
		var y:=v.normalized()
		var x:=y.cross(Vector3.UP).normalized()
		_sleeves[i].transform=Transform3D(Basis(x,y*v.length(),x.cross(y)),(shoulder+wrist)*.5)

func set_heading(radians:float) -> void: compass.rotation.y=-radians
func set_contact(rotor:float,green:bool) -> void:
	wiper.rotation.y=-TAU*maxf(0,rotor)
	_arc_lamp.mesh.material.emission_energy_multiplier=2.8 if green else 0.0
func signal_lit(index:int) -> void:
	if index>=0 and index<_signals.size():
		_signals[index].mesh.material.albedo_color=Color("#9ce2b2")
		_signals[index].mesh.material.emission_energy_multiplier=2.3

func set_occupied(occupied:bool) -> void:
	for hand in _hands: hand.visible=occupied
	for sleeve in _sleeves: sleeve.visible=occupied
