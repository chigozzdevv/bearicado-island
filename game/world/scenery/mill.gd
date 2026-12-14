extends RefCounted
## The rollers start below the hinged end of the trolley deck.
const Batch := preload("res://world/scenery/batch.gd")
const RUST := Color("#974e2a")
const IRON := Color("#3d4244")
const BARK := Color("#725438")
const RINGS := Color("#bb8a4c")
const LINEN := Color("#dab679")
const TEAL := Color("#276160")
const FLY := Vector3(-1.69,1.66,.08)
const HINGE := Vector3(0,.448,-.738)


static func install(w, site: Node3D, at: Vector3) -> void:
	Batch.mount(site,w._materials,"Stacker",_frame).position = at
	w._solid(site,at+Vector3(0,.31,-2.16),Vector3(2.12,.64,2.52))
	w._solid(site,at+FLY,Vector3(.34,2.,2.11))


static func prepare(parent: Node3D, palette: Dictionary) -> void:
	Batch.mount(parent,palette,"MillWheel",wheel)
	Batch.mount(parent,palette,"PineLog",log_roll)
	Batch.mount(parent,palette,"TimberDeck",deck)
	Batch.mount(parent,palette,"LogChock",chock)
	Batch.mount(parent,palette,"RailBed",rail_bed)
	Batch.mount(parent,palette,"RailWheel",rail_wheel)
	Batch.mount(parent,palette,"BirchBundle",kindling)


static func kindling(g: Batch) -> void:
	for i in 8:
		var outer := Vector3.UP.rotated(Vector3.RIGHT,TAU*i/7.)*.082 if i<7 else Vector3.ZERO
		var length := .26+.031*sin(4.34*i)
		var a := outer + Vector3.LEFT*length
		var b := outer + Vector3.RIGHT*(.273+.028*cos(5.41*i))
		var bark := BARK.lerp(Color("b2966d"),.41+.36*cos(2.81*i))
		g.pole(a,b,.04,.038,bark,7,Batch.WOOD,false)
		g.pole(a,a+Vector3.RIGHT*.004,.039,.037,RINGS,7)
		g.pole(b,b+Vector3.LEFT*.004,.036,.035,LINEN,7)
		var twig := outer*.88
		g.pole(a.lerp(b,.18)+twig*.52,a.lerp(b,.84)+twig*.53,.009,.006,LINEN.darkened(.16),4)
	for side in [-1,1]:
		var edge: Vector3 = Vector3.RIGHT*.161*side
		g.ring(edge,Vector3.RIGHT,.12,.012,LINEN,14)
		g.ring(edge+Vector3.RIGHT*.018,Vector3.RIGHT,.12,.009,RINGS,14)
		g.pole(edge+Vector3.UP*.117,Vector3(side*.07,.176,0),.014,.013,RINGS)
	g.pole(Vector3(-.075,.176,0),Vector3(.075,.176,0),.022,.022,BARK,10,Batch.WOOD)


static func _frame(g: Batch) -> void:
	for s in [-1.,1.]:
		var edge := Vector3(.937*s,.248,-2.08)
		g.board(edge,Vector3(.178,.255,2.83),"wood",Basis(Vector3.RIGHT,-.054))
		g.board(edge+Vector3.UP*.11,Vector3(.06,.046,2.83),"iron",Basis(Vector3.RIGHT,-.054))
		for z in [-1.23,-3.19]:
			var foot := Vector3(s*.961,.29,z)
			g.board(foot,Vector3(.24,.66,.23),"log")
			g.board(foot+Vector3.UP*.27,Vector3(.273,.083,.25),"iron")
		g.board(Vector3(s*.79,.58,-3.34),Vector3(.156,.84,.12),"iron")
		g.board(Vector3(s*.79,.99,-3.34),Vector3(.164,.065,.13),"cloth")
	for i in 9:
		var p := Vector3(0,.338-i*.018,-1.02-i*.266)
		g.pole(p-Vector3.RIGHT*.89,p+Vector3.RIGHT*.89,.093,.093,IRON,9)
		for s in [-1.,1.]:
			g.pole(p+Vector3.RIGHT*s*.82,p+Vector3.RIGHT*s*1.1,.056,.056,RUST,8)
	# Ribbed rain hood, belt supports and a snow-dusted stack of offcuts.
	g.board(Vector3(0,2.39,-3.55), Vector3(2.91,1.61,.12),"red_boards")
	for x in [-1.23,1.23]:
		g.board(Vector3(x,1.54,-3.55),Vector3(.22,3.19,.25),"dark")
		g.beam(Vector3(x,2.96,-3.51),Vector3(x,3.4,-.79),.182,"dark")
		g.beam(Vector3(x,1.84,-3.51),Vector3(x,3.18,-2.21),.14,"pale")
	for i in 13:
		var p := Vector3(-1.668+i*.278,3.36,-2.28)
		g.board(p,Vector3(.257,.14,3.38),"red_boards",Basis(Vector3.RIGHT,-.167))
		g.board(p+Vector3.UP*.094,Vector3(.273,.106,3.34),"snow",Basis(Vector3.RIGHT,-.167))
	g.board(Vector3(0,2.47,-3.458),Vector3(2.25,.78,.08),"dark")
	for x in 7:
		var foot := Vector3(-.919+.31*x,2.12,-3.408)
		g.panel(foot,foot+Vector3.RIGHT*.26,foot+Vector3(.26,.65,0),foot+Vector3.UP*.65,Vector3.BACK,Color("#d79d61"),Batch.LIGHT)
	for rail in [-1.,1.]:
		var p := Vector3(-1.76,1.66,.08+.99*rail)
		g.beam(p,p+Vector3(0,1.33,rail*-.68),.075,"dark",.115)
	g.pole(Vector3(-1.89,2.96,.08),Vector3(1.59,2.96,.08),.125,.125,IRON,12)
	g.pole(FLY-Vector3.RIGHT*.18,FLY+Vector3.RIGHT*.25,.145,.145,IRON,12)
	for i in 5:
		for j in 3:
			var at := Vector3(-2.87+j*.148,1.08+i*.129,.384)
			g.board(at+Vector3(0,0,.086*sin(i+4*j)),Vector3(.126,.101,2.62-.14*j),"pale" if (i+j)%3!=0 else "wood")


static func wheel(g: Batch) -> void:
	for x in [-.065,.065]:
		g.ring(Vector3.RIGHT*x,Vector3.RIGHT,.97,.072,TEAL,30)
	g.ring(Vector3.ZERO,Vector3.RIGHT,.95,.09,IRON,30)
	g.ring(Vector3.ZERO,Vector3.RIGHT,.86,.032,LINEN,28)
	for i in 8:
		var radial := Vector3.UP.rotated(Vector3.RIGHT,i*PI*.25)
		g.pole(radial*.165,radial*.931,.074,.042,TEAL,8)
		g.pole(radial*.74-Vector3.RIGHT*.062,radial*.74-Vector3.RIGHT*.09,.049,.043,RUST,7)
	g.pole(-Vector3.RIGHT*.139,Vector3.RIGHT*.14,.25,.25,TEAL,12)
	g.ring(-Vector3.RIGHT*.14,Vector3.RIGHT,.22,.025,LINEN)


static func rail_bed(g: Batch) -> void:
	for s in [-1.,1.]:
		g.board(Vector3(.485*s,.294,0),Vector3(.155,.106,1.61),"iron")
		g.beam(Vector3(.56*s,.32,.5),Vector3(.56*s,1.15,.99),.064,"iron")
		g.board(Vector3(.57*s,.822,.74),Vector3(.109,.947,.095),"dark")
		g.board(Vector3(.57*s,1.25,.74),Vector3(.12,.07,.131),"cloth")
		g.pole(Vector3(-.68,.22,.56*s),Vector3(.68,.22,.56*s),.052,.052,IRON,8)
	g.pole(Vector3(-.61,1.15,.99),Vector3(.61,1.15,.99),.048,.048,LINEN,12,Batch.WOOD)
	for s in [-1.,1.]:
		g.pole(Vector3(.09*s,1.15,.99),Vector3(.42*s,1.15,.99),.052,.052,RUST,12)


static func rail_wheel(g: Batch) -> void:
	g.pole(Vector3.LEFT*.07,Vector3.RIGHT*.07,.156,.156,IRON,12)
	g.ring(Vector3.ZERO,Vector3.RIGHT,.154,.03,IRON,14)
	for s in [-1.,1.]:
		g.pole(Vector3.RIGHT*.066*s,Vector3.RIGHT*.093*s,.063,.063,RUST,8)
		g.board(Vector3(.073*s,.097,0),Vector3(.02,.07,.031),"cut")


static func deck(g: Batch) -> void:
	for i in 6:
		g.board(Vector3(0,-.061,.12+.244*i),Vector3(1.5,.123,.23),"wood" if i%2 else "pale")
	for x in [-.686,.686]:
		g.board(Vector3(x,-.084,.72),Vector3(.096,.096,1.47),"iron")


static func chock(g: Batch) -> void:
	for x in [-.57,.57]:
		g.board(Vector3(x,.334,0),Vector3(.11,.77,.075),"iron")
		g.board(Vector3(x,.671,0),Vector3(.126,.095,.086),"cloth")
	g.pole(Vector3.LEFT*.65,Vector3.RIGHT*.65,.05,.05,IRON,8)


static func log_roll(g: Batch) -> void:
	g.pole(Vector3.LEFT*.857,Vector3.RIGHT*.857,.206,.198,BARK,13,Batch.WOOD)
	for s in [-1.,1.]:
		var side: Vector3 = Vector3.RIGHT*s
		g.pole(side*.855,side*.864,.184,.174,RINGS,13,Batch.WOOD)
		g.pole(side*.864,side*.87,.131,.129,LINEN,11,Batch.WOOD)
		g.pole(side*.87,side*.875,.064,.059,RINGS,9,Batch.WOOD)
	for i in 8:
		var n := Vector3.UP.rotated(Vector3.RIGHT,.785*i)
		g.pole(n*.195-Vector3.RIGHT*.74,n*.187+Vector3.RIGHT*.72,.019,.012,Color("#543f2b"),4,Batch.WOOD)
