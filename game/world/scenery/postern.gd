extends Node3D
## The counterweight runs in the left jamb. The crank and wooden gate
## share a single stroke so the gap always matches the raised boards.
const Batch := preload("res://world/scenery/batch.gd")
const SILL := Vector3(-4.30,0,-10.30)
const HANDLE := Vector3(1.41,1.05,-.36)
const PIN := Vector3(.26,0,-.17)
const TURN := Vector3(-3.00,0,-11.65)
const OPEN := Vector3(-4.30,0,-11.52)
const DOOR := Vector3(-4.30,0,-9.41)
const BRASS := Color("bd8252")
const METAL := Color("444d50")
const ROPE := Color("af9460")
const BULB := Color("ffd699")
const LIFT := 2.45
var crank: MeshInstance3D
var rack: MeshInstance3D
var weight: MeshInstance3D
var height := 0.

static func prepare(parent: Node3D, palette: Dictionary) -> void:
	Batch.mount(parent,palette,"NorthGate",_frame)
	Batch.mount(parent,palette,"OakDoor",_door)
	Batch.mount(parent,palette,"Capstan",_wheel)
	Batch.mount(parent,palette,"Counterweight",_weight)


func build(winter, raised: bool) -> void:
	position = SILL
	Batch.mount(self,winter._materials,"NorthGate",_frame)
	crank = Batch.mount(self,winter._materials,"Capstan",_wheel)
	crank.position = HANDLE
	weight = Batch.mount(self,winter._materials,"Counterweight",_weight)
	rack = Batch.mount(self,winter._materials,"OakDoor",_door)
	winter._solid(rack,Vector3.UP*1.14,Vector3(2.57,2.3,.28))
	for side in [-1,1]:
		winter._solid(self,Vector3(1.44*side,1.36,0),Vector3(.34,2.72,.59))
	set_stroke(1. if raised else 0.)


func grip() -> Vector3:
	return crank.to_global(PIN)


func set_stroke(t: float) -> void:
	height = LIFT*smoothstep(0.,1.,t)
	crank.rotation.z = t * TAU * 1.75
	rack.position.y = height
	weight.position = Vector3(-1.447,3.54-height,-.36)


static func _frame(g: Batch) -> void:
	for s: float in [-1,1]:
		var x := 1.45*s
		for z: float in [-.185,.185]:
			g.board(Vector3(x,2.56,z), Vector3(.312,5.12,.19),"dark")
			g.board(Vector3(x,2.46,z*1.46),Vector3(.248,4.92,.043),"red_boards")
			for y: float in [.22,1.66,2.85,4.34,4.96]:
				g.board(Vector3(x,y,z), Vector3(.347,.127,.258),"iron")
		g.beam(Vector3(x,3.71,.19),Vector3(x+.91*s,2.84,.19),.161,"wood")
		g.board(Vector3(x,4.13,-.29),Vector3(.271,.47,.256),"dark")
		g.ring(Vector3(x,4.21,-.433),Vector3.FORWARD,.103,.015,BRASS,14)
		g.cable(Vector3(x,3.99,-.311),Vector3(x,.26,-.311),.0,.019,ROPE,2)
	g.board(Vector3(0,4.93,0),Vector3(3.96,.29,.80),"wood")
	g.board(Vector3(0,5.08,0),Vector3(4.12,.099,1.01),"dark")
	g.board(Vector3(0,5.19,0),Vector3(4.09,.176,.97),"snow")
	g.board(Vector3(0,4.78,-.46),Vector3(1.46,.39,.09),"blue_boards")
	for i in 3:
		var x := (i-1)*.325
		g.beam(Vector3(x-.129,4.69,-.523),Vector3(x,4.882,-.523),.037,"pale")
		g.beam(Vector3(x,4.882,-.523),Vector3(x+.129,4.69,-.523),.037,"pale")
	g.pole(Vector3(1.41,1.05,-.24),HANDLE,.097,.097,METAL,12,Batch.METAL)
	var base := Vector3(1.41,2.12,-.574)
	g.board(base+Vector3(.0,.13,.17),Vector3(.065,.067,.37),"iron")
	g.pole(base,base+Vector3.DOWN*.28,.124,.104,BULB,8,Batch.LIGHT)
	g.pole(base+Vector3.UP*.09,base,.063,.17,METAL,10,Batch.METAL)
	g.pole(base+Vector3.DOWN*.28,base+Vector3.DOWN*.342,.126,.118,METAL,10,Batch.METAL)
	for i in 5:
		var p := base+Vector3(cos(i*TAU/5.),0,sin(i*TAU/5.))*.115
		g.beam(p,p+Vector3.DOWN*.28,.013,"iron")


static func _door(g: Batch) -> void:
	for i in 13:
		var x := (i-6)*.198
		g.board(Vector3(x,1.15,0),Vector3(.196,2.294,.126),"wood" if i%4 else "dark")
	g.board(Vector3(0,1.33,.066),Vector3(2.55,.29,.038),"pale")
	for s: float in [-1,1]:
		for y: float in [.19,1.72,2.14]:
			g.board(Vector3(0,y,.094*s),Vector3(2.566,.141,.064),"iron" if y>2. else "red_boards")
			for i in 5:
				var p := Vector3((i-2)*.582,y,.115*s)
				g.pole(p,p+Vector3.BACK*s*.024,.026,.018,METAL,6,Batch.METAL)
	g.beam(Vector3(-1.16,.27,-.094),Vector3(1.16,1.64,-.094),.136,"wood",.067)
	g.board(Vector3.UP*.043,Vector3(2.554,.086,.164),"iron")


static func _wheel(g: Batch) -> void:
	g.ring(Vector3.ZERO,Vector3.FORWARD,.264,.031,BRASS,24)
	g.pole(Vector3.BACK*.06,Vector3.FORWARD*.05,.076,.068,METAL,10,Batch.METAL)
	for i in 5:
		var p := Vector3(cos(i*TAU/5.),sin(i*TAU/5.),0)*.26
		g.pole(Vector3.ZERO,p,.023,.019,METAL,6,Batch.METAL)
	g.pole(Vector3(.26,0,0),PIN,.027,.027,BRASS,9,Batch.METAL)
	g.pole(PIN+Vector3.BACK*.073,PIN+Vector3.FORWARD*.046,.036,.035,Color("d9a260"),10,Batch.WOOD)


static func _weight(g: Batch) -> void:
	g.board(Vector3.ZERO,Vector3(.20,.59,.19),"iron")
	for i in 3:
		g.board(Vector3(0,(i-1)*.218,0),Vector3(.212,.022,.202),"pale")
