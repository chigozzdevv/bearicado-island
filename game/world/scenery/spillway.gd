extends RefCounted
## The drain is level with the snow. The operating arm sits on the village side.
const Batch := preload("res://world/scenery/batch.gd")
const GATE := Vector3(13.31,0,17.46)
const PIVOT := Vector3(-.442,.841,.075)
const GRIP := Vector3(-.107,.354,-.116)
const BLUE := Color("#255c6a")
const IRON := Color("#394643")
const BRASS := Color("#d6a25d")
const BRICK := Color("#92422d")
const FOAM := Color("#c3e3da")


static func install(w, site: Node3D) -> void:
	Batch.mount(site,w._materials,"SaltGate",frame).position = GATE
	w._solid(site,GATE+Vector3(.229,.279,0),Vector3(1.047,.653,1.68))
	w._lantern(site,GATE+Vector3(.363,.954,.624))


static func prepare(parent: Node3D, palette: Dictionary) -> void:
	Batch.mount(parent,palette,"TideArm",arm)
	Batch.mount(parent,palette,"TideSluice",panel)
	Batch.mount(parent,palette,"TideIce",fragment)
	Batch.mount(parent,palette,"TideRipple",ring)
	Batch.mount(parent,palette,"TideSpray",drop)


static func frame(g: Batch) -> void:
	var turn := Vector3(-8.51,.005,0)
	_drain(g,Vector3(-8.51,.005,8.8),turn,20)
	_drain(g,turn,Vector3(-.4,.005,0),18)
	for s in [-1,1]:
		var z: float = .652*s
		for i in 3:
			g.board(Vector3(.335,.091+i*.205,z),Vector3(1.32,.204,.31),"blue_stone" if i%2 else "stone")
		g.board(Vector3(.719,.646,z),Vector3(.566,.085,.348),"snow")
		g.board(Vector3(.082,.636,z),Vector3(.51,.093,.37),"iron")
	g.board(Vector3(.46,.018,0),Vector3(1.1,.084,1.067),"blue_stone")


static func panel(g: Batch) -> void:
	for s in [-1,1]:
		var z: float = .652*s
		g.board(Vector3(0,1.09,z),Vector3(.26,1.21,.25),"dark")
		g.board(Vector3(-.152,1.077,z),Vector3(.075,1.049,.188),"blue_boards")
		for y in [.67,1.452]:
			g.board(Vector3(0,y,z),Vector3(.31,.073,.299),"iron")
			g.pole(Vector3(-.211,y,z),Vector3(-.165,y,z),.034,.037,BRASS,6)
		g.beam(Vector3(0,1.484,z),Vector3(.406,.667,z),.097,"wood")
		g.board(Vector3(.273,.791,z),Vector3(.14,1.617,.095),"iron")
		g.pole(Vector3(.32,.33,z),Vector3(.32,1.72,z),.025,.025,BRASS,6)
	for i in 6:
		g.board(Vector3(-.087,.239+i*.206,0),Vector3(.15,.199,1.06),"blue_boards")
	g.board(Vector3(.013,1.66,0),Vector3(.508,.175,1.885),"dark")
	g.board(Vector3(.009,1.787,0),Vector3(.555,.115,1.926),"snow")
	_screen(g)
	# Split drum, pressure gauge and bronze stop pins.
	g.pole(Vector3(-.141,1.228,.328),Vector3(-.211,1.228,.328),.121,.119,BRASS,18)
	g.pole(Vector3(-.212,1.228,.328),Vector3(-.217,1.228,.328),.097,.097,FOAM,18)
	g.pole(Vector3(-.229,1.211,.334),Vector3(-.229,1.29,.289),.012,.003,BRICK,5)
	for h in [-1.,1.]:
		var hub := PIVOT+Vector3(.0,0,.209*h)
		g.board(hub+Vector3(.136,0,0),Vector3(.349,.241,.104),"iron")
		g.pole(hub-Vector3.BACK*.077,hub+Vector3.BACK*.077,.109,.109,IRON,9)
		g.pole(hub-Vector3.BACK*.098,hub+Vector3.BACK*.098,.045,.045,BRASS,6)
	g.ring(Vector3(-.174,.839,0),Vector3.LEFT,.336,.027,BRASS)


static func _drain(g: Batch, a: Vector3, b: Vector3, count: int) -> void:
	var dir := (b-a).normalized()
	var side := Vector3.UP.cross(dir)
	var turn := Basis.looking_at(dir)
	g.board((a+b)*.5+Vector3.DOWN*.026,Vector3(.372,.082,a.distance_to(b)),"iron",turn)
	for s in [-1,1]:
		g.beam(a+side*.204*s,b+side*.204*s,.055,"dark")
	for i in count:
		var at := a.lerp(b,(i+.5)/count)
		for j in 3:
			g.board(at+Vector3.UP*.021+dir*.127*(j-1),Vector3(.367,.031,.045),"blue_stone",turn)
		if i%3==0:
			g.board(at+Vector3.UP*.045,Vector3(.515,.021,.077),"wood",turn)
			for s in [-1,1]:
				var head: Vector3 = at+side*.184*s
				g.pole(head+Vector3.UP*.055,head+Vector3.UP*.065,.028,.022,BRASS,5)


static func arm(g: Batch) -> void:
	g.pole(Vector3(0,0,-.224),Vector3(0,0,.224),.08,.08,BRASS,9)
	var neck := Vector3(GRIP.x,GRIP.y,0)
	g.pole(Vector3.ZERO,neck,.063,.029,IRON,7)
	g.pole(neck+Vector3.BACK*.039,neck+Vector3.FORWARD*.226,.049,.05,BRICK,9,Batch.WOOD)
	for z in [-.223,.049]:
		g.pole(neck+Vector3.BACK*z,neck+Vector3.BACK*(z+.028),.054,.057,BRASS,9)


static func _screen(g: Batch) -> void:
	for i in 6:
		g.board(Vector3(.243,.091+.13*i,0),Vector3(.099,.126,1.17),"red_boards")
	for s in [-1,1]:
		g.board(Vector3(.292,.42,.394*s),Vector3(.046,.83,.078),"iron")
	g.board(Vector3(.241,.869,.0),Vector3(.15,.09,1.34),"wood")


static func fragment(g: Batch) -> void:
	var last := Vector3(.69,0,0)
	for i in 7:
		var p := TAU*float(i+1)/7.
		var r := g.rng.randf_range(.57,1.07) if i<6 else .69
		var point := Vector3(r*cos(p),0,r*sin(p))
		g.tri(Vector3.ZERO,last,point,Vector3.UP,FOAM.lerp(Color.WHITE,g.rng.randf_range(.15,.7)),Batch.SNOW)
		g.panel(last,point,point+Vector3.DOWN*.216,last+Vector3.DOWN*.216,last+point,Color("#6b99b0"),Batch.ICE)
		last = point


static func drop(g: Batch) -> void:
	var a := Vector3(-1.,0.,-.46)
	var b := Vector3(.796,0.,-.66)
	var c := Vector3(0.,-.975,.77)
	var d := Vector3(.2,.82,.34)
	g.tri(a,b,d,Vector3.FORWARD,FOAM)
	g.tri(b,c,d,Vector3.RIGHT,Color("#88b6be"))
	g.tri(c,a,d,Vector3.LEFT,Color("#a8c9ca"))
	g.tri(a,c,b,Vector3.DOWN,Color("#68929e"))


static func ring(g: Batch) -> void:
	for i in 16:
		if i==6 or i==11: continue
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.)
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/16.)
		var thickness := g.rng.randf_range(.882,.987)
		g.panel(a*thickness,a,b,b*thickness,Vector3.UP,FOAM.lerp(BLUE,g.rng.randf_range(.23,.71)))
