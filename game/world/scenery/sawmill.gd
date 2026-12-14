extends RefCounted
## The line runs from the sloping stacker, through a reciprocating frame
## and onto a small lifting table. All the working parts share one palette.
const Batch := preload("res://world/scenery/batch.gd")
const Mill := preload("res://world/scenery/mill.gd")
const CUT := Vector3(-16.91,0.,-12.873)
const PIVOT := CUT+Vector3(-.72,.555,.516)
const RACK := CUT+Vector3(1.11,0.,0.)
const POST := Vector3(-12.97,0.,-10.54)
const IRON := Mill.IRON
const BRASS := Color("bd8251")
const STEEL := Color("9ea6a6")
const RED := Color("93391d")
const GRIP := Vector3(0,.131,0)
const CENTER := Vector3(0,.695,0)
const SLAT := .081

static func install(w, parent: Node3D) -> void:
	Batch.mount(parent,w._materials,"SawFrame",_frame).position = CUT
	w._solid(parent,CUT+Vector3(.034,.32,0),Vector3(4.02,.715,.92))
	w._solid(parent,CUT+Vector3(0,1.08,0),Vector3(.34,1.1,.887))


static func prepare(parent: Node3D, palette: Dictionary) -> void:
	Batch.mount(parent,palette,"Sash",sash)
	Batch.mount(parent,palette,"MillCrank",crank)
	Batch.mount(parent,palette,"Clutch",clutch)
	Batch.mount(parent,palette,"Board",plank)
	Batch.mount(parent,palette,"Yoke",yoke)
	Batch.mount(parent,palette,"Press",press)
	Batch.mount(parent,palette,"BoardFence",fence)


static func _frame(g: Batch) -> void:
	for s in [-1.,1.]:
		var z: float = .374*s
		g.board(Vector3(0,.205,z),Vector3(3.92,.166,.134),"wood")
		for x in [-1.76,-.28,1.91]:
			g.board(Vector3(x,.174,z),Vector3(.18,.48,.156),"dark")
			g.board(Vector3(x,.084,z),Vector3(.215,.12,.199),"iron")
		g.board(Vector3(0,1.08,z),Vector3(.21,1.64,.128),"red_boards")
		g.board(Vector3(.04,1.772,z),Vector3(.34,.24,.172),"dark")
		g.board(Vector3(.04,1.902,z),Vector3(.36,.055,.185),"snow")
		g.pole(Vector3(.033,1.78,z-.117),Vector3(.033,1.78,z+.117),.056,.056,BRASS,8)
		for y in [.99,1.38]:
			g.board(Vector3(.018,y,z),Vector3(.256,.085,.17),"iron")
		g.beam(Vector3(0,1.48,z),Vector3(-.896,.325,z),.066,"iron")
		g.beam(Vector3(0,1.05,z),Vector3(.49,.326,z),.057,"iron")
	for i in 17:
		var x := -1.868+i*.234
		g.pole(Vector3(x,.317,-.379),Vector3(x,.317,.379),.069,.069,IRON if i%2 else STEEL,7)
	g.board(Vector3(0,1.64,0),Vector3(.195,.161,.844),"wood")
	g.pole(Vector3(.027,1.39,-.55),Vector3(.027,1.39,.51),.052,.052,IRON,9)
	g.board(Vector3(-.72,.461,.46),Vector3(.193,.461,.179),"iron")
	g.pole(Vector3(-.72,.555,.41),Vector3(-.72,.555,.576),.085,.085,BRASS,9)
	g.board(Vector3(1.11,.314,0),Vector3(1.795,.09,.726),"dark")
	for s in [-1.,1.]:
		g.board(Vector3(1.1,.406,s*.28),Vector3(1.759,.14,.08),"pale")
	for i in 4:
		var p := Vector3(.527+i*.364,.231,.449)
		g.beam(p-Vector3(.091,.061,0),p,.015,"pale",.009)
		g.beam(p-Vector3(.091,-.061,0),p,.015,"pale",.009)


static func crank(g: Batch) -> void:
	g.ring(Vector3.ZERO,Vector3.BACK,.325,.043,RED,22)
	g.ring(Vector3.ZERO,Vector3.BACK,.289,.017,BRASS,22)
	for i in 6:
		var a := Vector3.UP.rotated(Vector3.BACK,TAU*i/6.)
		g.pole(a*.061,a*.324,.033,.016,IRON,6)
	g.pole(Vector3.FORWARD*.06,Vector3.BACK*.071,.09,.082,BRASS,9)
	g.pole(Vector3(0,.155,0),Vector3(0,.155,.066),.047,.044,STEEL,8)


static func sash(g: Batch) -> void:
	for y in [-.537,.463]:
		g.board(Vector3(0,y,0),Vector3(.144,.071,.636),"iron")
	for z in [-.256,.256]:
		g.board(Vector3(0,-.021,z),Vector3(.113,1.04,.057),"iron")
	for y in [-.086,0.,.086]:
		g.pole(Vector3(-.018,y,-.273),Vector3(-.018,y,.273),.009,.009,STEEL,4)


static func clutch(g: Batch) -> void:
	g.pole(Vector3.ZERO,Vector3.UP*.366,.039,.028,IRON)
	g.pole(Vector3(-.12,.382,0),Vector3(.12,.382,0),.049,.049,RED,9)
	for s in [-1.,1.]:
		g.pole(Vector3(s*.10,.382,0),Vector3(s*.121,.382,0),.052,.052,BRASS,8)


static func press(g: Batch) -> void:
	g.board(Vector3.ZERO,Vector3(1.777,.064,.412),"iron")
	for x in [-.66,.66]:
		g.board(Vector3(x,-.20,0),Vector3(.108,.389,.137),"iron")
		g.board(Vector3(x,-.176,0),Vector3(.122,.064,.145),"cloth")


static func plank(g: Batch) -> void:
	g.board(Vector3.ZERO,Vector3(1.735,.074,.264),"pale")
	for s in [-1.,1.]:
		g.board(Vector3(s*.867,0,0),Vector3(.012,.065,.253),"cut")


static func yoke(g: Batch) -> void:
	for x in [-.214,.214]:
		g.pole(Vector3(x,.017,-.115),Vector3(x,.049,.112),.019,.017,IRON,6)
		g.pole(Vector3(x,.025,.02),Vector3(signf(x)*.12,GRIP.y,0),.023,.018,BRASS,7)
	g.pole(GRIP+Vector3.LEFT*.143,GRIP+Vector3.RIGHT*.143,.032,.032,RED,9)


static func fence(g: Batch) -> void:
	for s in [-1.,1.]:
		var foot := Vector3(.805*s,0,0)
		g.board(foot+Vector3(.115*s,.651,0),Vector3(.164,1.341,.197),"log")
		g.board(foot+Vector3(.112*s,1.33,0),Vector3(.227,.085,.248),"snow")
		for z in [-.17,.17]:
			g.board(foot+Vector3(0,.65,z),Vector3(.139,1.24,.073),"iron")
			for y in [.255,.685,1.116]:
				g.board(foot+Vector3(0,y,z),Vector3(.18,.075,.091),"cloth")
				g.pole(foot+Vector3(0,y,z),foot+Vector3(0,y,z*1.35),.026,.028,BRASS,6)
		g.board(foot+Vector3(0,.171,0),Vector3(.213,.168,.429),"wood")
		for i in 3:
			var len := .335+.162*i
			g.board(foot+Vector3(.092*s+len*.5*s,.372*i+.289,-.09),Vector3(len,.181,.067),"dark",Basis(Vector3.BACK,.121*s))
