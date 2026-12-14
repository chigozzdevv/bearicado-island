extends RefCounted
## The work surface is also the reference point for the courier's hands.
const Batch := preload("res://world/scenery/batch.gd")
const Lantern := preload("res://world/scenery/watchfire.gd")
const TOP := Vector3(-1.525,1.01,.406)
const ENAMEL := Color("#3d5147")
const COPPER := Color("#a46934")
const LINEN := Color("#c3b598")
const BAND := Color("#8a4231")

static func mount(wall: Node3D, palette: Dictionary) -> Node3D:
	var bench := Batch.mount(wall,palette,"Dressings",shelf)
	bench.position = TOP
	var lamp := Batch.mount(bench,palette,"StormLamp",Lantern.lantern)
	lamp.position = Vector3(.012,.902,.67)
	lamp.rotation.y = PI*.5
	var glow := OmniLight3D.new()
	glow.position = Vector3(.025,-.256,-.064)
	glow.light_color = Color("#ffc079")
	glow.light_energy = .84
	glow.omni_range = 2.26
	glow.omni_attenuation = 1.14
	lamp.add_child(glow)
	bench.visibility_range_end = 24.
	lamp.visibility_range_end = 27.
	return bench

static func shelf(g: Batch) -> void:
	for i in 3:
		g.board(Vector3(-.111+.114*i,-.029,.146),Vector3(.111,.058,1.065),"pale" if i==0 else "wood")
	for z: float in [-.3,.57]:
		g.board(Vector3(.139,-.186,z),Vector3(.067,.443,.104),"dark")
		g.board(Vector3(-.003,-.08,z),Vector3(.332,.048,.077),"dark")
		g.beam(Vector3(-.134,-.103,z),Vector3(.128,-.36,z),.052,"wood")
		for height: float in [-.36,-.038]:
			g.pole(Vector3(.111,height,z),Vector3(.098,height,z),.013,.011,COPPER,7,Batch.METAL)
	g.beam(Vector3(.205,.93,.67),Vector3(-.044,.93,.67),.046,"iron")
	g.beam(Vector3(.207,.708,.67),Vector3(.025,.928,.67),.02,"iron")
	g.ring(Vector3(.012,.912,.67),Vector3.FORWARD,.028,.006,COPPER,10)
	# Rolled linen tied with a narrow red band.
	for i in 3:
		var at := Vector3(-.018+.099*(i%2)+.052*(i/2),.054+.089*(i/2),.48)
		g.pole(at-Vector3.BACK*.104,at+Vector3.BACK*.11,.05,.052,LINEN,12,Batch.WOOL)
		g.pole(at-Vector3.BACK*.009,at+Vector3.BACK*.022,.052,.054,BAND,12)
		for s: float in [-1,1]:
			g.pole(at+Vector3.BACK*(s*.105),at+Vector3.BACK*(s*.112),.019,.02,ENAMEL,8)
	# Enamel cup, chipped rim and handle.
	var cup := Vector3(-.061,0.,-.265)
	g.pole(cup,cup+Vector3.UP*.098,.04,.047,ENAMEL,15,Batch.METAL)
	g.ring(cup+Vector3.UP*.098,Vector3.UP,.047,.004,LINEN,16)
	g.ring(cup+Vector3(-.052,.051,0.),Vector3.BACK,.028,.005,ENAMEL,12)
