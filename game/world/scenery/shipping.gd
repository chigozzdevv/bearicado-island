extends Node3D
## The listing hulk marks the harbour entrance. On the other side of the
## spit the larger freight boat rides alongside the wharf.
const Batch := preload("res://world/scenery/batch.gd")
const BOOT := Color("#a74327")
const TAR := Color("#202527")
const PORTHOLE := Color("#ecbd6c")
const ROPE := Color("#947857")
const WATERLINE := -2.06
const FRAMES := [
	# Station, beam and sheer. The stern is a flat transom.
	Vector3(-6.48,1.66,1.94),Vector3(-5.41,2.1,1.78),Vector3(-3.52,2.36,1.72),
	Vector3(0,2.4,1.72), Vector3(3.21,2.37,1.83),Vector3(4.85,1.97,2.03),
	Vector3(6.51,.94,2.54),Vector3(7.46,.035,2.89)
]
const BERTH := Vector3(-34.48,WATERLINE,6.11)
var _swell := 0.
var voyage := 0.


static func alongside(parent: Node3D, palette: Dictionary) -> void:
	var vessel := new() as Node3D
	vessel.name = "Coaster"
	parent.add_child(vessel)
	vessel.position = BERTH
	vessel.rotation.y = .058
	Batch.mount(vessel,palette,"Freighter",_freighter)
	Batch.mount(parent,palette,"WharfIronwork",_ironwork)
	Batch.mount(parent,palette,"MooringLines",ties)


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_swell = fmod(_swell+delta,TAU*100.)
	position.x = BERTH.x - voyage*(.79+.41*voyage)
	position.z = BERTH.z + voyage*(.32+.51*voyage)
	rotation.y = .058-smoothstep(.35,6.11,voyage)*.84
	position.y = WATERLINE + .079*sin(_swell*1.72) + .038*sin(_swell*2.7+.61)
	rotation.x = .012*sin(_swell*1.26)
	rotation.z = .026*sin(_swell*1.43+.8)


static func wreck(parent: Node3D, palette: Dictionary) -> void:
	var hulk := Batch.mount(parent,palette,"Wreck",_hulk)
	hulk.position = Vector3(-34.21,-4.88,26.06)
	hulk.rotation = Vector3(.26,.26,-.46)
	hulk.scale *= .95


static func _hull(g: Batch, paint: Color, abandoned := false) -> void:
	const RIMS := [-.8,.22,.38,.84,.91,1.]
	var bands := [BOOT,TAR,paint,Color("#dfcd9f"),paint]
	if abandoned:
		bands = [TAR,TAR,Color("#643420"),Color("#c98d53"),paint]
	for s: float in [-1,1]:
		var last: PackedVector3Array
		for i in FRAMES.size():
			var frame: Vector3 = FRAMES[i]
			var edge := PackedVector3Array()
			for k in RIMS.size():
				var u: float = RIMS[k]
				var width := frame.y*(1.-maxf(0.,.45-u)*.3)
				edge.append(Vector3(s*width,frame.z*u,frame.x-maxf(0.,frame.x-4.9)*.39*(1.-u)))
			if i>0:
				for k in bands.size():
					var tint: Color = bands[k]
					g.panel(last[k],edge[k],edge[k+1],last[k+1],Vector3.RIGHT*s,tint,Batch.WOOD)
				var a := last[-1]
				var b := edge[-1]
				var down := Vector3.DOWN*.15
				g.beam(a,b,.12,"iron")
				g.panel(Vector3(0,a.y,a.z),a,b,Vector3(0,b.y,b.z),Vector3.UP,Color("#76694d"),Batch.WOOD)
				if not abandoned or i%3!=0:
					# Keep the gangway clear between the last two rail sections.
					var start := a.lerp(b,.308) if s>0 and i==5 and not abandoned else a
					var end := a.lerp(b,.581) if s>0 and i==4 and not abandoned else b
					g.pole(start+down,start+Vector3.UP*.69,.044,.036,TAR,5)
					if end!=b: g.pole(end+down,end+Vector3.UP*.69,.044,.036,TAR,5)
					g.pole(start+Vector3.UP*.68,end+Vector3.UP*.68,.03,.03,TAR,5)
					g.cable(start+Vector3.UP*.39,end+Vector3.UP*.39,.057,.015,TAR,5)
				if i<4 and not abandoned:
					for k in 2:
						var pintle := a.lerp(b,k*.44+.23)
						var socket := pintle+Vector3(s*.039,-.54,0)
						g.pole(socket,socket+Vector3.RIGHT*s*.076,.115,.122,TAR,10)
						g.pole(socket+Vector3.RIGHT*s*.076,socket+Vector3.RIGHT*s*.08,.084,.084,PORTHOLE,9,Batch.LIGHT)
			else:
				for k in bands.size():
					var a := edge[k]
					var b := edge[k+1]
					g.panel(Vector3(0,a.y,a.z),a,b,Vector3(0,b.y,b.z),Vector3.FORWARD,bands[k],Batch.WOOD)
			last = edge
		for z in [-4.62,-1.47,1.61,4.11]:
			var x := 2.46 if absf(z)<4.0 else 2.26
			var pin := Vector3(s*x,1.91,z)
			g.cable(pin,pin+Vector3(s*.16,-.54,0),.038,.037,ROPE,4)
			g.ring(pin+Vector3(s*.16,-.89,0),Vector3.RIGHT,.32,.107,TAR,12)


static func _freighter(g: Batch) -> void:
	_hull(g,Color("#175460"))
	g.board(Vector3(0,2.81,-3.91),Vector3(3.48,2.12,3.57),"pale")
	g.board(Vector3(0,4.66,-3.67),Vector3(3.22,1.72,2.9),"blue_boards")
	for s: float in [-1,1]:
		for i in 4:
			var z := -4.64+i*.67
			var wall := Vector3(s*1.61,4.93,z)
			g.board(wall,Vector3(.09,.81,.62),"iron")
			g.panel(wall+Vector3(s*.052,.35,.26),wall+Vector3(s*.052,-.35,.26),
				wall+Vector3(s*.052,-.35,-.26),wall+Vector3(s*.052,.35,-.26),Vector3.RIGHT*s,
				Color("#c68944") if i!=1 else Color("#5d8791"),Batch.LIGHT if i!=1 else Batch.PAINT)
			var fore := Vector3(-1.17+.78*i,4.9,-3.67+1.47*s)
			g.board(fore,Vector3(.708,.87,.13),"iron")
			g.board(fore+Vector3.BACK*s*.063,Vector3(.622,.78,.073),"river_cloth")
		var door := Vector3(s*1.75,2.65,-2.69)
		g.board(door,Vector3(.112,1.83,.77),"iron")
		g.board(door+Vector3.RIGHT*s*.052,Vector3(.057,1.71,.68),"red_boards")
		g.ring(door+Vector3(s*.1,.38,0),Vector3.RIGHT,.171,.035,TAR,10)
		g.ring(Vector3(s*1.78,2.99,-4.79),Vector3.RIGHT,.332,.083,BOOT,14)
		var pin := Vector3(s*1.77,5.63,-3.92)
		g.pole(pin,pin+Vector3.UP*.19,.074,.071,Color("#e9441e") if s<0 else Color("#37b586"),7,Batch.LIGHT)
		g.cable(Vector3(0,8.73,-3.59),Vector3(s*2.06,2.39,-5.43),.12,.025,TAR)
		g.cable(Vector3(0,7.44,4.43),Vector3(s*1.57,2.95,5.43),.15,.023,TAR)
	for i in 2:
		var y := 3.81+1.76*i
		g.board(Vector3(0,y,-3.73),Vector3(3.99,.16,3.78),"iron")
		g.board(Vector3(0,y+.11,-3.73),Vector3(3.97,.086,3.77),"snow")
	var hatch := Vector3(0,1.82,-.389)
	g.board(hatch+Vector3.UP*.39,Vector3(3.54,.99,2.88),"iron")
	g.board(hatch+Vector3.UP*.91,Vector3(3.64,.15,2.94),"dark")
	g.board(hatch+Vector3.UP*.99,Vector3(3.62,.08,2.86),"snow")
	for s: float in [-1,1]:
		for z: float in [-.93,.93]:
			g.beam(hatch+Vector3(1.95*s,-.09,z),hatch+Vector3(s*1.64,.97,z),.096,"cloth")
	for i in 14:
		g.board(Vector3(0,1.817,1.31+i*.204),Vector3(4.09,.104,.198),"pale" if i%4==0 else "wood")
	# The cot feet rest on the two deck cradles once the carriers kneel.
	for x in [-.908,.794]:
		var bed := Vector3(x,2.286,2.94)
		g.board(bed,Vector3(.158,.088,.883),"red_boards")
		for s in [-1,1]:
			var foot := bed+Vector3(0,0,s*.341)
			g.beam(foot+Vector3.DOWN*.435,foot,.095,"iron")
			g.board(foot+Vector3.UP*.046,Vector3(.178,.043,.144),"cut")
	var mast := Vector3(0,1.93,4.43)
	g.pole(mast,mast+Vector3.UP*5.58,.15,.082,Color("#af692c"))
	g.beam(mast+Vector3(0,4.63,0),mast+Vector3(.61,4.06,-4.3),.15,"cloth")
	g.cable(mast+Vector3.UP*5.46,mast+Vector3(.61,4.06,-4.3),.074,.039,TAR)
	g.pole(mast+Vector3(.61,4.06,-4.3),mast+Vector3(.61,1.64,-4.3),.018,.018,TAR)
	g.ring(mast+Vector3(.61,1.51,-4.3),Vector3.RIGHT,.14,.037,BOOT,9)
	g.pole(Vector3(0,5.54,-3.59),Vector3(0,8.91,-3.59),.097,.047,ROPE)
	g.board(Vector3(0,7.71,-3.59),Vector3(2.33,.092,.13),"pale")
	g.cable(Vector3(0,8.68,-3.59),mast+Vector3.UP*5.5,.4,.014,TAR)
	g.pole(Vector3(0,8.91,-3.59),Vector3(0,9.1,-3.59),.067,.062,PORTHOLE,6,Batch.LIGHT)
	for side: float in [-1,1]:
		var stem := Vector3(side*1.27,1.84,-5.82)
		g.pole(stem,stem+Vector3.UP*4.44,.272,.219,TAR,11)
		g.pole(stem+Vector3.UP*3.65,stem+Vector3.UP*4.17,.239,.23,BOOT,11)


static func _hulk(g: Batch) -> void:
	_hull(g,Color("#b54424"),true)
	g.board(Vector3(0,2.88,-1.54),Vector3(3.06,2.54,4.01),"red_boards")
	g.board(Vector3(0,4.17,-1.54),Vector3(3.49,.18,4.34),"iron")
	g.board(Vector3(.08,4.31,-1.26),Vector3(3.07,.15,3.82),"snow")
	for i in 5:
		g.board(Vector3(1.57,3.57,-3.11+.69*i),Vector3(.13,.74,.57),"iron")
	for i in 3:
		g.board(Vector3(-.91+.91*i,3.59,.48),Vector3(.68,.74,.12),"iron")
	var mast := Vector3(.26,2.11,4.41)
	var tip := mast+Vector3(.45,8.54,.22)
	g.pole(mast,tip,.189,.071,ROPE,9,Batch.WOOD)
	g.beam(tip+Vector3(-1.63,-1.17,0),tip+Vector3(1.63,-1.17,0),.127,"pale")
	g.beam(mast+Vector3.UP*3,mast+Vector3(.25,1.42,-3.88),.17,"dark")
	g.cable(tip,mast+Vector3(.25,1.42,-3.88),.42,.027,TAR,10)
	for side: float in [-1,1]:
		g.cable(tip,Vector3(side*1.61,1.87,5.17),.47,.034,TAR)
		g.cable(tip,Vector3(side*1.61,3.98,-3.54),.63,.02,TAR)
		g.cable(tip+Vector3(1.61*side,-1.19,0),mast+Vector3(.1,2.36,0),.12,.025,TAR)


static func _ironwork(g: Batch) -> void:
	for s: float in [-1,1]:
		var top := Vector3(-25.45,4.55,6.65+.21*s)
		for i in 14:
			var left := top+Vector3((i-7)*.587,.78*(i%2),0)
			g.beam(left,left+Vector3(.587,.78 if i%2==0 else -.78,0),.064,"red_boards")
		g.board(top+Vector3.UP*.78,Vector3(8.42,.159,.16),"red_boards")
		g.board(top+Vector3.UP*.896,Vector3(8.47,.094,.19),"snow")
		for x in [-29.11,-21.79]:
			var foot := Vector3(x,.1,6.65+s*1.48)
			g.board(foot+Vector3.UP*1.41,Vector3(.266,.46,.266),"iron")
			for i in 3:
				g.board(foot+Vector3.UP*(1.245+i*.159),Vector3(.272,.087,.273),"cloth")
			var pin := Vector3(x,4.31,6.65)
			g.pole(pin+Vector3.RIGHT*.24,pin-Vector3.RIGHT*.24,.243,.243,TAR,12)
			g.ring(pin+Vector3.RIGHT*.25,Vector3.RIGHT,.183,.026,ROPE,12)
		g.board(Vector3(-25.45,4.55,6.65+.29*s),Vector3(8.81,.18,.091),"cloth")

static func ties(g: Batch) -> void:
	g.cable(Vector3(-29.779,.695,4.228),Vector3(-32.71,-.11,1.47),.17,.032,ROPE,12)
	g.cable(Vector3(-29.95,.258,9.756),Vector3(-32.91,-.155,11.43),.12,.032,ROPE,12)
