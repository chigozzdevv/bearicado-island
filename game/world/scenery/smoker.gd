extends RefCounted
const Batch := preload("res://world/scenery/batch.gd")
const CAST := Color("292b29")
const TIN := Color("757773")
const COPPER := Color("b76f37")
const GRIP := Color("a04221")
const BASE := Vector3(.52,0.,2.52)
const DOOR := Vector3(-.413,0.,0.)
const HATCH := DOOR+Vector3(-.068,1.52,-1.68)
const FLUE := BASE+Vector3(.32,3.43,-.084)
const ARM := BASE+Vector3(-.475,.873,.0)

static func prepare(parent: Node3D, palette: Dictionary) -> void:
	Batch.mount(parent,palette,"Draught",draught)
	Batch.mount(parent,palette,"SmokeSlat",slat)
	Batch.mount(parent,palette,"ShutterRope",loop)


static func install(w, parent: Node3D, at: Vector3) -> void:
	Batch.mount(parent,w._materials,"SmokeRoom",room).position = at
	w._solid(parent,at+BASE+Vector3.UP*.648,Vector3(1.,1.296,1.041))
	w._solid(parent,at+BASE+Vector3(.53,.57,-.633),Vector3(.231,1.31,.53))
	# The curing bed reaches the racks. Nothing can slip behind the
	# shutter from the sides and attack from inside the sealed shed.
	w._solid(parent,at+Vector3(1.263,.29,.012),Vector3(2.48,.615,3.124))
	for s in [-1,1]:
		w._solid(parent,at+Vector3(.998,1.207,1.643*s),Vector3(3.094,2.426,.125))


static func room(g: Batch) -> void:
	for s in [-1,1]:
		var sill := DOOR + Vector3(.01,1.18,1.463*s)
		for j in 11:
			var stain := "blue_boards" if j%4 else "dark"
			g.board(Vector3(1.,.112+j*.217,1.643*s),Vector3(3.041,.182,.113),stain)
		for x in [.2,1.97]:
			g.board(Vector3(x,1.207,s*1.711),Vector3(.112,2.378,.083),"log")
		g.beam(Vector3(.295,.44,1.72*s),Vector3(1.883,1.833,1.72*s),.159,"wood")
		for high in [1.681,2.176]: g.board(Vector3(.936,high,s*1.721),Vector3(2.807,.067,.117),"pale")
		g.board(sill,Vector3(.138,2.4,.091),"iron")
		g.board(sill+Vector3(-.07,0,0),Vector3(.085,2.41,.054),"pale")
		var bracket := DOOR + Vector3(.212,2.24,1.51*s)
		g.board(bracket,Vector3(.642,.552,.119),"dark")
		g.pole(bracket-Vector3.BACK*.125,bracket+Vector3.BACK*.125,.124,.124,COPPER,10)
	for i in 7:
		var p := Vector3(1.268,.566,-1.322+i*.445)
		g.board(p,Vector3(2.459,.079,.394),"dark")
		g.board(Vector3(.109,.246,p.z),Vector3(.119,.528,.406),"wood")
	for i in 2:
		var x := -.136+i*.49
		g.board(DOOR+Vector3(x,2.386,0),Vector3(.139,.538,3.04),"blue_boards")
	g.board(DOOR+Vector3(.204,2.64,0),Vector3(.902,.106,3.17),"snow")
	g.board(DOOR+Vector3(-.196,2.298,0),Vector3(.05,.153,2.92),"pale")
	g.pole(HATCH+Vector3(0,.718,0),HATCH+Vector3(0,.718,-.217),.155,.155,CAST,14)
	g.ring(HATCH+Vector3(0,.718,-.212),Vector3.BACK,.156,.016,COPPER)
	g.pole(HATCH+Vector3(-.167,.72,-.119),HATCH+Vector3(-.167,0,-.119),.014,.014,COPPER)
	for i in 7:
		var ring := BASE+Vector3(0,.105+i*.164,0)
		g.board(ring,Vector3(.945,.15,1.032),"slate" if i%2 else "blue_stone")
		g.board(ring+Vector3(-.451,0,.367*(-1. if i%2 else 1.)),Vector3(.085,.14,.275),"stone")
	g.board(BASE+Vector3.UP*1.231,Vector3(1.09,.178,1.139),"iron")
	for i in 7:
		var p := BASE+Vector3(-.504,.437,(i-3)*.10)
		g.board(p,Vector3(.051,.433,.115),"dark")
		g.pole(p+Vector3(-.057,-.22,0),p+Vector3(-.057,.225,0),.024,.024,CAST)
	for h in [.209,.679]:
		g.board(BASE+Vector3(-.52,h,0),Vector3(.125,.062,.77),"iron")
	for s in [-1,1]:
		var p := ARM+Vector3(0,0,s*.164)
		g.pole(p-Vector3.LEFT*.021,p+Vector3.LEFT*.11,.068,.066,TIN,8)
		g.pole(p+Vector3.LEFT*.111,p+Vector3.LEFT*.133,.043,.04,COPPER,8)
	var pipe := BASE+Vector3(.318,1.15,-.084)
	g.pole(pipe,FLUE,.16,.133,CAST,12)
	for i in 5: g.ring(pipe+Vector3.UP*(.24+i*.453),Vector3.UP,.151,.02,TIN,12)
	g.pole(FLUE-Vector3.UP*.11,FLUE+Vector3.UP*.016,.289,.048,COPPER,14)
	g.pole(pipe+Vector3.DOWN*.218,pipe+Vector3(0,-.218,-.94),.164,.164,CAST,10)
	g.ring(pipe+Vector3(0,-.218,-.69),Vector3.BACK,.162,.026,TIN)
	for row in 3:
		for col in 4-row:
			var wood := BASE+Vector3(.984,.124+row*.191,(col-1.52+row*.48)*.236)
			var end := wood-Vector3.RIGHT*.411
			g.pole(end,wood+Vector3.RIGHT*.451,.114,.11,Color("63452f"),8,Batch.WOOD)
			g.pole(end-Vector3.RIGHT*.012,end,.098,.098,Color("cbae79"),7,Batch.WOOD)


static func slat(g: Batch) -> void:
	g.board(Vector3.ZERO,Vector3(.063,.172,2.887),"blue_boards")
	g.board(Vector3(-.032,-.083,0),Vector3(.031,.024,2.89),"dark")
	for s in [-1,1]:
		var n := Vector3(-.047,0,s*1.21)
		g.board(n,Vector3(.034,.17,.1),"iron")
		g.pole(n,n+Vector3.LEFT*.034,.028,.028,COPPER,6)


static func draught(g: Batch) -> void:
	g.pole(Vector3.LEFT*.138,Vector3.LEFT*.047,.083,.086,COPPER,10)
	g.pole(Vector3.LEFT*.099,Vector3(-.10,.274,0),.035,.029,CAST,7)
	g.pole(Vector3(-.122,.284,0),Vector3(-.291,.284,0),.053,.052,GRIP,9)
	g.pole(Vector3(-.292,.284,0),Vector3(-.326,.284,0),.053,.053,COPPER,9)


static func loop(g: Batch) -> void:
	g.ring(Vector3.ZERO,Vector3.BACK,.078,.017,COPPER,12)
	g.pole(Vector3(0,-.097,-.108),Vector3(0,-.097,.108),.033,.033,GRIP,8)
