extends RefCounted
## The cast rides the rails from the mould past a drop hammer. The gantry
## at the far end of the line takes the tray up and over the stockade.
const Batch := preload("res://world/scenery/batch.gd")
const DIE := Vector3(-10.42,0,-14.42)
const STAMP := Vector3(-5.835,0,-14.42)
const LIFT := Vector3(-1.572,0,-14.42)
const WALL := Vector3(-1.572,0,-9.41)
const VALVE := LIFT+Vector3(1.55,.026,.495)
const LEVER := STAMP+Vector3(1.035,.808,.7)
const HANDLE := Vector3(0,.395,.035)
const HEIGHT := 5.098
const RUST := Color("#774331")
const BRASS := Color("#deb275")
const STEEL := Color("#788387")
const IRON := Color("#263034")
const RIM := Color("#acb3ac")
const ENAMEL := Color("#275b61")
const RED := Color("#be4b30")
const SNOW := Color("#d0dedf")


static func prepare(parent: Node3D, palette: Dictionary) -> void:
	Batch.mount(parent,palette,"StampWorks",works)
	Batch.mount(parent,palette,"DropHammer",head)
	Batch.mount(parent,palette,"HammerTrip",trip)
	Batch.mount(parent,palette,"PlateCarrier",mould)
	Batch.mount(parent,palette,"GantryRunner",trolley)
	Batch.mount(parent,palette,"BlastStove",stove)
	Batch.mount(parent,palette,"Casting",cast)
	Batch.mount(parent,palette,"GatePlates",plates)


static func works(g: Batch) -> void:
	for s in [-1,1]:
		var sill := Vector3(0,.039,s*.203)
		g.beam(DIE+sill-Vector3.RIGHT*.935,LIFT+sill+Vector3.RIGHT*.897,.057,"iron",.057)
	for i in 23:
		var tie := DIE+Vector3(-.861+.477*i,.006,0.)
		g.board(tie,Vector3(.126,.04,.866),"dark")
		for s in [-1,1]:
			var pin := tie+Vector3(0,.014,s*.285)
			g.pole(pin,pin+Vector3.UP*.021,.03,.027,STEEL,5,Batch.METAL)
	# The guides sit outside the track. Only the anvil crosses it.
	for s in [-1,1]:
		var leg := STAMP+Vector3(0,0,.543*s)
		g.board(leg+Vector3.UP*.149,Vector3(1.947,.36,.294),"stone")
		g.board(leg+Vector3.UP*.278,Vector3(1.933,.123,.336),"iron")
		for side in [-1,1]:
			var post := leg+Vector3(.694*side,0,0)
			g.pole(post+Vector3.UP*.282,post+Vector3.UP*2.965,.173,.124,ENAMEL,9,Batch.METAL)
			g.pole(post+Vector3.UP*.252,post+Vector3.UP*.827,.197,.159,IRON,9,Batch.METAL)
			g.pole(post+Vector3.UP*2.636,post+Vector3.UP*2.923,.15,.221,IRON,9,Batch.METAL)
			var rail := post+Vector3(-.074*side,0,.103*s)
			g.pole(rail+Vector3.UP*.694,rail+Vector3.UP*2.65,.042,.042,RIM,8,Batch.METAL)
			for y in [.547,.789,2.77,3.126]:
				var p := post+Vector3(0,y,.151*s)
				g.pole(p,p+Vector3(0,0,.047*s),.051,.051,BRASS,6,Batch.METAL)
		for y in [.095,.224]:
			g.board(leg+Vector3(0,y,.157*s),Vector3(1.414,.056,.076),"iron")
	g.board(STAMP+Vector3.UP*2.994,Vector3(1.901,.381,1.473),"iron")
	g.board(STAMP+Vector3.UP*3.212,Vector3(2.07,.102,1.55),"red_boards")
	g.board(STAMP+Vector3.UP*3.297,Vector3(2.139,.091,1.588),"snow")
	for y in [2.83,3.152]:
		g.pole(STAMP+Vector3(-.799,y,.753),STAMP+Vector3(.799,y,.753),.031,.031,BRASS,7,Batch.METAL)
	g.ring(STAMP+Vector3(0,2.998,.746),Vector3.BACK,.123,.019,BRASS,16)
	g.pole(STAMP+Vector3.UP*2.367,STAMP+Vector3.UP*3.657,.37,.31,ENAMEL,14,Batch.METAL)
	g.pole(STAMP+Vector3.UP*3.649,STAMP+Vector3.UP*3.756,.378,.372,IRON,14,Batch.METAL)
	for y in [2.36,2.53,3.439,3.612]:
		g.ring(STAMP+Vector3.UP*y,Vector3.UP,.364,.047,STEEL,15)
	g.board(LEVER+Vector3(-.04,-.259,-.164),Vector3(.242,1.11,.295),"red_boards")
	g.pole(LEVER+Vector3(0,0,-.076),LEVER+Vector3(0,0,.049),.126,.133,IRON,11,Batch.METAL)
	_quench(g)
	_span(g)


static func _quench(g: Batch) -> void:
	# Two tank straps, a copper stopcock and a perforated header pipe.
	var base := LIFT+Vector3(0,0,-1.286)
	g.board(base+Vector3.UP*.264,Vector3(2.173,.56,.67),"stone")
	for side in [-1,1]:
		var foot := base+Vector3(.862*side,0,0)
		g.board(foot+Vector3.UP*1.214,Vector3(.204,1.562,.236),"dark")
		g.ring(foot+Vector3.UP*1.845,Vector3.RIGHT,.676,.048,IRON,18)
		g.pole(foot+Vector3.UP*1.845,foot+Vector3(.263*side,1.845,0),.61,.585,ENAMEL,15,Batch.METAL)
	g.pole(base+Vector3(-.895,1.845,0),base+Vector3(.895,1.845,0),.649,.649,ENAMEL,18,Batch.METAL)
	g.pole(base+Vector3(-1.078,2.434,0),base+Vector3(1.078,2.434,0),.228,.204,SNOW,10,Batch.SNOW)
	var bend := LIFT+Vector3(1.204,1.381,-1.267)
	var outlet := LIFT+Vector3(1.204,1.381,-.154)
	for p in [bend,outlet]:
		g.pole(p-Vector3.UP*.099,p+Vector3.UP*.099,.093,.092,BRASS,9,Batch.METAL)
	g.pole(bend,outlet,.063,.063,RUST,9,Batch.METAL)
	g.pole(outlet,bend+Vector3.UP*.4,.043,.043,IRON,8,Batch.METAL)
	g.pole(bend,base+Vector3(.717,1.681,0),.065,.065,RUST,9,Batch.METAL)
	g.pole(outlet,LIFT+Vector3(.904,1.381,-.154),.059,.059,RUST,9,Batch.METAL)
	g.pole(outlet,VALVE+Vector3.UP*.767,.05,.05,IRON,9,Batch.METAL)
	g.pole(LIFT+Vector3(.97,.344,-.166),LIFT+Vector3(.97,1.382,-.166),.082,.082,STEEL,9,Batch.METAL)
	for i in 4:
		var spout := LIFT+Vector3(.97,1.104,-.172+.109*i)
		g.pole(spout,spout+Vector3(-.105,-.024,0),.043,.032,BRASS,9,Batch.METAL)


static func _span(g: Batch) -> void:
	for at in [LIFT,WALL]:
		for s in [-1,1]:
			# Posts set back off the rails and outside the rising load.
			var anchor: Vector3 = at+Vector3(1.253*s,0,-.818 if at==LIFT else .331)
			g.board(anchor+Vector3.UP*2.562,Vector3(.196,5.24,.233),"log")
			g.board(anchor+Vector3.UP*.253,Vector3(.354,.534,.369),"stone")
			g.beam(anchor+Vector3.UP*4.137,at+Vector3(.714*s,5.036,0.),.138,"pale")
			g.beam(anchor+Vector3.UP*5.05,at+Vector3(1.271*s,5.05,0.),.179,"wood")
		g.board(at+Vector3.UP*5.057,Vector3(2.967,.175,.273),"wood")
		g.board(at+Vector3.UP*5.179,Vector3(2.995,.081,.312),"snow")
		g.pole(at+Vector3(.89,4.38,.139),at+Vector3(.89,4.688,.139),.097,.097,BRASS,8,Batch.LIGHT)
		g.pole(at+Vector3(.89,4.688,.139),at+Vector3(.89,4.999,.139),.157,.041,IRON,8,Batch.METAL)
	g.beam(LIFT+Vector3(0,HEIGHT-.112,-.357),WALL+Vector3(0,HEIGHT-.112,.253),.157,"iron")
	for s in [-1,1]:
		var clip := Vector3(.842*s,4.89,0.)
		g.cable(LIFT+clip,WALL+clip,.23,.015,IRON)
		g.beam(WALL+Vector3(1.157*s,.176,.283),WALL+Vector3(.567*s,1.19,0.),.136,"dark")
	g.board(WALL+Vector3.UP*1.101,Vector3(2.057,.184,.922),"wood")


static func head(g: Batch) -> void:
	g.board(Vector3.UP*.123,Vector3(1.596,.257,.836),"iron")
	g.board(Vector3.UP*.337,Vector3(.943,.212,.74),"dark")
	g.board(Vector3.UP*.497,Vector3(.849,.122,.805),"iron")
	g.pole(Vector3.UP*.471,Vector3.UP*2.212,.153,.151,RIM,15,Batch.METAL)
	g.ring(Vector3.UP*.628,Vector3.UP,.194,.058,BRASS,16)
	for x in [-.667,-.419,0.,.419,.667]:
		g.pole(Vector3(x,.159,.404),Vector3(x,.159,.457),.054,.05,STEEL,6,Batch.METAL)


static func trip(g: Batch) -> void:
	g.pole(Vector3.ZERO,HANDLE,.039,.037,BRASS,9,Batch.METAL)
	g.pole(HANDLE+Vector3(0,0,-.084),HANDLE+Vector3(0,0,.117),.075,.075,RED,13,Batch.METAL)
	g.pole(HANDLE+Vector3(0,0,.115),HANDLE+Vector3(0,0,.141),.056,.052,BRASS,10,Batch.METAL)


static func mould(g: Batch) -> void:
	g.board(Vector3.UP*.184,Vector3(1.573,.146,.585),"iron")
	g.board(Vector3.UP*.249,Vector3(1.546,.067,.538),"stone")
	for z in [-.256,.256]:
		g.board(Vector3(0,.291,z),Vector3(1.57,.087,.051),"iron")
	for x in [-.781,.781]:
		g.board(Vector3(x,.291,0.),Vector3(.059,.09,.532),"iron")
		for s in [-1,1]:
			var axle := Vector3(.656*sign(x),.119,s*.207)
			g.pole(axle-Vector3.BACK*.041,axle+Vector3.BACK*.041,.091,.091,STEEL,11,Batch.METAL)
			var eye := Vector3(x,.205,.317*s)
			g.ring(eye,Vector3.BACK,.064,.023,BRASS,10)


static func trolley(g: Batch) -> void:
	g.board(Vector3.ZERO,Vector3(1.729,.166,.455),"iron")
	for s in [-1,1]:
		var pin := Vector3(.138*s,.117,0)
		g.pole(pin-Vector3.RIGHT*.063,pin+Vector3.RIGHT*.063,.112,.112,STEEL,12,Batch.METAL)
		g.pole(Vector3(.727*s,-.11,0),Vector3(.727*s,-.019,0),.087,.076,BRASS,8,Batch.METAL)


static func stove(g: Batch) -> void:
	g.pole(Vector3.UP*.011,Vector3.UP*.82,.637,.543,Color("#554647"),14,Batch.STONE)
	# Riveted bands and the fire door break up the round furnace.
	for y in [.107,.395,.742,.822]:
		var radius: float = .645-.094*y
		g.ring(Vector3.UP*y,Vector3.UP,radius,.047,IRON,17)
		for j in 11:
			var dir := Vector3(sin(j*TAU/11.),0,cos(j*TAU/11.))
			g.pole(dir*radius+Vector3.UP*y,dir*(radius+.064)+Vector3.UP*y,.031,.029,STEEL,6,Batch.METAL)
	g.ring(Vector3.UP*.912,Vector3.UP,.489,.073,RUST,17)
	g.board(Vector3(0,.381,.588),Vector3(.504,.431,.135),"iron")
	for i in 6:
		var low := Vector3(.066*(i-2.5),.276,.669)
		g.pole(low,low+Vector3.UP*.212,.015,.013,RUST,6,Batch.METAL)
	# The stack runs up the blind side, clear of the travelling skip.
	var chimney := Vector3(-.72,0,-.55)
	g.board(chimney+Vector3.UP*.465,Vector3(.46,.93,.501),"blue_stone")
	g.pole(chimney+Vector3.UP*.529,chimney+Vector3.UP*4.05,.212,.149,IRON,11,Batch.METAL)
	for y in [.95,1.71,2.4,3.54,3.86]:
		g.ring(chimney+Vector3.UP*y,Vector3.UP,.201-.011*y,.034,STEEL,12)
	g.pole(chimney+Vector3.UP*4.034,chimney+Vector3.UP*4.181,.277,.112,RUST,11,Batch.METAL)
	for s in [-1,1]:
		var start := Vector3(.111*s,.72,.537)
		var end := Vector3(.111*s,.609,1.753)
		g.beam(start,end,.062,"iron",.096)
		g.board(Vector3(.449*s,.224,.438),Vector3(.169,.429,.173),"dark")
	g.beam(Vector3(0,.664,.537),Vector3(0,.556,1.753),.264,"iron",.067)


static func cast(g: Batch) -> void:
	_ingot(g,0.,.212,.042)


static func plates(g: Batch) -> void:
	for s in [-1,1]:
		var z: float = .116*s
		_ingot(g,z,.097,.03)
		for x in [-.601,-.395,.395,.601]:
			var hole := Vector3(x,.043,z)
			g.ring(hole,Vector3.UP,.042,.009,RUST,12)
			g.pole(hole-Vector3.UP*.016,hole,.036,.034,Color("#1a1820"),10)


static func _ingot(g: Batch,z: float,d: float,h: float) -> void:
	var cut := .031
	var frame := PackedVector2Array([Vector2(-.713+cut,-d), Vector2(.713-cut,-d),
		Vector2(.713,-d+cut),Vector2(.713,d-cut),Vector2(.713-cut,d),
		Vector2(-.713+cut,d),Vector2(-.713,d-cut),Vector2(-.713,-d+cut)])
	var top := Vector3(0,h,z)
	for i in frame.size():
		var a := frame[i]
		var b := frame[(i+1)%frame.size()]
		var p := Vector3(a.x,0.,a.y)
		var q := Vector3(b.x,0.,b.y)
		var normal := (q-p).cross(Vector3.UP)
		var l := top+p-Vector3.UP*.014
		var r := top+q-Vector3.UP*.014
		var rim := Vector3(.979,1.,1.-.014/d)
		g.panel(l,l-Vector3.UP*(2.*h-.014),r-Vector3.UP*(2.*h-.014),r,normal,STEEL,Batch.HOT)
		g.panel(l,r,top+q*rim,top+p*rim,normal.normalized()+Vector3.UP,STEEL,Batch.HOT)
		g.tri(top,top+q*rim,top+p*rim,Vector3.UP,STEEL,Batch.HOT)
