extends RefCounted
## Slotted wood cribs and the cast iron signal baskets along the ridge.
const Batch := preload("res://world/scenery/batch.gd")
const SLATE := Color("#a8a39c")
const SOOT := Color("#2a2221")
const IRON := Color("#35302f")
const BRASS := Color("#bb7c42")
const ROPE := Color("#d3af75")
const PALE := Color("#e0eef4")
const TINDER := Color("#ab7449")


static func prepare(parent: Node3D, palette: Dictionary) -> void:
	Batch.mount(parent,palette,"StormLamp",lantern)
	Batch.mount(parent,palette,"WoodCrib",crib)
	Batch.mount(parent,palette,"SignalBasket",basket)
	Batch.mount(parent,palette,"Coals",coals)
	Batch.mount(parent,palette,"LogWall",wall)


static func crib(g: Batch) -> void:
	# Two bays, with the lift handles clear of the end frames.
	for side: float in [-1,1]:
		var edge := Vector3.RIGHT*.393*side
		g.board(edge+Vector3.UP*.172,Vector3(.158,.322,1.05),"rock")
		g.board(edge+Vector3.UP*.329,Vector3(.18,.105,1.026),"log")
		for rear: float in [-1,1]:
			var p := edge+Vector3.BACK*rear*.438
			g.board(p+Vector3.UP*.66,Vector3(.095,.884,.1),"dark")
			g.board(p+Vector3.UP*1.039,Vector3(.108,.077,.11),"iron")
			g.board(p+Vector3.UP*1.11,Vector3(.113,.044,.126),"snow")
			g.beam(p+Vector3.UP*.379,p+Vector3.UP*.93-Vector3.BACK*.411*rear,.056,"wood")
		g.board(edge+Vector3.UP*.925,Vector3(.084,.082,.905),"red_boards")
		g.board(edge+Vector3.UP*.975,Vector3(.079,.025,.862),"snow")
		g.pole(edge+Vector3.UP*.39,edge+Vector3.UP*.98,.032,.029,IRON,6,Batch.METAL)
	for n in 5:
		g.board(Vector3(0,.345,.148*(n-2)),Vector3(.99,.068,.142),"pale")
	for side: float in [-1,1]:
		var edge := Vector3.BACK*.428*side
		g.board(edge+Vector3.UP*.438,Vector3(.836,.15,.058),"red_boards")
		g.board(edge+Vector3.UP*.522,Vector3(.872,.038,.079),"snow")
		for s: float in [-1,1]:
			var at := edge+Vector3(.274*s,.44,.03*side)
			g.pole(at,at+Vector3.BACK*.02*side,.019,.016,BRASS,6)


static func wall(g: Batch) -> void:
	for i in 4:
		var y := .125+.245*i
		var p := Vector3(-1.54-.09*sin(i*2.1),y,0.)
		var q := Vector3(1.54+.088*cos(i*3.4),y,0.)
		g.pole(p,q,.128,.122,TINDER.darkened(.19+.11*sin(i*7.)),10,Batch.WOOD,false)
		for edge: Vector3 in [p,q]:
			var grain := Vector3.RIGHT*signf(edge.x)
			g.pole(edge,edge+grain*.006,.112,.112,ROPE,10)
			g.pole(edge+grain*.006,edge+grain*.008,.081,.072,TINDER,10)
	for side: float in [-1,1]:
		var post := Vector3(side*1.25,0,-.157)
		g.board(post+Vector3.UP*.539,Vector3(.148,1.132,.112),"dark")
		g.board(post+Vector3.UP*1.104,Vector3(.169,.048,.118),"iron")
		g.board(post+Vector3.UP*1.149,Vector3(.157,.07,.124),"snow")
		for n in 3:
			g.ring(post+Vector3.UP*(.899+.032*n),Vector3.UP,.115,.016,ROPE,8)
	g.pole(Vector3(-1.55,1.003,0),Vector3(1.571,1.003,0),.126,.113,PALE,8,Batch.SNOW)


static func basket(g: Batch) -> void:
	# Stone pier with broken edges. Rotate each layer to offset the joints.
	for row in 3:
		var rad := .493-.063*row
		var base := Vector3.UP*(row*.142-.079)
		for n in 9:
			var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*(n+row*.43)/9.)
			var outward := dir.rotated(Vector3.UP,.333)
			var next := dir.rotated(Vector3.UP,.665)
			var tint := SLATE.lightened(.11+.11*cos(n*4.3+row*5.2))
			var a := base+dir*rad
			var b := base+next*rad
			var c := base+dir*(rad-.013)+Vector3.UP*.139
			var d := base+next*(rad-.013)+Vector3.UP*.139
			g.panel(a,b,d,c,outward,tint,Batch.BASALT)
			g.panel(c,d,d-next*.182,c-dir*.182,Vector3.UP,tint.lightened(.15),Batch.BASALT)
			g.panel(a,a-dir*.12,c-dir*.12,c,dir.cross(Vector3.UP)*-1.,tint.darkened(.38),Batch.BASALT)
	g.pole(Vector3.UP*.015,Vector3.UP*.328,.406,.328,IRON,11,Batch.BASALT)
	g.pole(Vector3.UP*.332,Vector3.UP*.71,.192,.125,IRON,14,Batch.METAL)
	g.pole(Vector3.UP*.676,Vector3.UP*.754,.138,.222,BRASS.darkened(.25),16,Batch.METAL)
	g.pole(Vector3.UP*.727,Vector3.UP*1.012,.192,.421,IRON,22,Batch.METAL)
	for n in 8:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*n/8.)
		var foot := dir*.31+Vector3.UP*.336
		var shoulder := dir*.185+Vector3.UP*.699
		g.pole(foot,shoulder,.028,.023,IRON,5,Batch.METAL,false)
		g.pole(shoulder,dir*.436+Vector3.UP*1.023,.024,.021,BRASS.darkened(.23),5,Batch.METAL,false)
		g.pole(dir*.38+Vector3.UP*.919,dir*.407+Vector3.UP*.919,.024,.017,BRASS,6)
	g.ring(Vector3.UP*.997,Vector3.UP,.411,.028,BRASS,24)
	g.ring(Vector3.UP*.905,Vector3.UP,.339,.017,IRON,24)
	g.ring(Vector3.UP*.394,Vector3.UP,.302,.027,IRON,18)
	g.pole(Vector3.UP*1.013,Vector3.UP*1.016,.402,.386,SOOT,17)
	for n in 11:
		var angle := TAU*n/11.
		var dir := Vector3.RIGHT.rotated(Vector3.UP,angle)
		var a := dir*.31+Vector3.UP*1.055
		var b := dir.rotated(Vector3.UP,.32)*-.105+Vector3.UP*(1.164+.074*cos(7.5*n))
		g.pole(a,b,.032,.046,TINDER.darkened(.16+.24*sin(n*6.8)),6,Batch.WOOD,false)
		g.pole(a,a+dir*.002,.033,.026,ROPE,6)
		g.pole(a.lerp(b,.55),b,.047,.048,SOOT,6,Batch.BASALT)


static func coals(g: Batch) -> void:
	for i in 17:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/17.)
		var at := dir*.257
		var tilt := Vector3.UP*(.047+.051*cos(4.4*i))
		g.pole(at*1.286,at*.754+tilt,.031,.051,Color("#ff6222"),5,Batch.LIGHT)
	g.pole(Vector3.UP*.025,Vector3.UP*.067,.232,.159,Color("#ff9831"),10,Batch.LIGHT)


static func lantern(g: Batch) -> void:
	# The top bar is the pivot. The lamp swings below the mitten.
	g.pole(Vector3.LEFT*.098,Vector3.RIGHT*.098,.014,.014,TINDER,7,Batch.WOOD)
	for s: float in [-1,1]:
		var grip := Vector3.RIGHT*s*.099
		g.pole(grip,grip+Vector3.DOWN*.195,.007,.008,IRON,5)
		g.pole(grip+Vector3.DOWN*.191,Vector3(.048*s,-.191,0),.014,.016,BRASS,6)
	g.pole(Vector3.DOWN*.138,Vector3.DOWN*.189,.039,.083,IRON,10,Batch.METAL)
	g.pole(Vector3.DOWN*.187,Vector3.DOWN*.201,.083,.086,BRASS,12)
	g.pole(Vector3.DOWN*.181,Vector3.DOWN*.315,.043,.059,Color("#ffc45c"),9,Batch.LIGHT)
	g.pole(Vector3.DOWN*.314,Vector3.DOWN*.359,.088,.076,IRON,11,Batch.METAL)
	g.pole(Vector3.DOWN*.317,Vector3.DOWN*.331,.091,.092,BRASS,11)
	for n in 4:
		var at := Vector3.RIGHT.rotated(Vector3.UP,PI*(.25+.5*n))*.069
		g.pole(at+Vector3.DOWN*.193,at+Vector3.DOWN*.317,.006,.007,IRON,5)
	g.ring(Vector3.DOWN*.279,Vector3.UP,.071,.003,BRASS,10)
