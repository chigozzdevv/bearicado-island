extends RefCounted
## A snow survey hut on the granite shelf. Warm windows mark a reclaimed ridge.
const Batch := preload("res://world/scenery/batch.gd")
const FOOT := Vector3(-13.23,0,28.71)
const ROOF := Color("#663734")
const SNOW := Color("#e1ebef")
const RUST := Color("#704637")
const IRON := Color("#333b3d")
const GLAZE := Color("#1b303a")
const GLOW := Color("#ffa955")
const ASH := Color("#593e2f")
const PINE := Color("#b17a50")
const SIGNAL := Color("#cd4b32")


static func install(winter, land: Node3D, palette: Dictionary) -> void:
	var model := Batch.mount(land,palette,"RidgeLookout",_hut)
	model.position = FOOT
	var windows := Batch.mount(model,palette,"Windows",_warmth)
	windows.hide()
	for edge: float in [-1,1]:
		var post := Vector3(1.63*edge,0,-1.62)
		winter._solid(model,post+Vector3.UP*2.39,Vector3(.229,4.84,.231))
	# Skis rest against the fallen tree below the tower.
	var trail := Batch.mount(land,palette,"SurveyStakes",_trail)
	trail.visibility_range_end = 31.


static func _hut(g: Batch) -> void:
	var floor_y := 5.57
	for sx: float in [-1,1]:
		for sz: float in [-1,1]:
			var p := Vector3(sx*1.67,-.16,sz*1.67)
			var q := Vector3(sx*1.27,floor_y-.06,sz*1.27)
			g.beam(p,q,.236,"dark")
			g.pole(p,p+Vector3.UP*1.67,.262,.245,RUST,8,Batch.METAL)
			var cross := p.lerp(q,.667)
			var high := cross+Vector3.UP*1.43
			g.beam(cross,high+Vector3.RIGHT*.69*sx,.122,"log")
			g.beam(cross,high+Vector3.BACK*.69*sz,.122,"log")
			for h: float in [.528,.88]:
				var pin := p.lerp(q,h)
				g.board(pin,Vector3(.27,.151,.277),"iron")
				g.beam(pin,Vector3(-pin.x,pin.y,pin.z),.105,"wood")
				g.beam(pin,Vector3(pin.x,pin.y,-pin.z),.105,"wood")
			var a := p.lerp(q,.524)
			var b := p.lerp(q,.882)
			g.beam(a+Vector3.BACK*sz*.085,Vector3(-b.x,b.y,b.z+sz*.085),.127,"pale",.085)
			g.beam(a+Vector3.RIGHT*sx*.085,Vector3(b.x+sx*.085,b.y,-b.z),.127,"log",.085)
		g.beam(Vector3(1.29*sx,5.21,-2.16),Vector3(1.29*sx,5.21,2.16),.212,"dark",.18)
		g.beam(Vector3(-2.16,5.39,1.57*sx),Vector3(2.16,5.39,1.57*sx),.172,"wood",.177)
	# Deep eaves, hip roof and a rain strip on the gallery.
	g.board(Vector3(0,5.506,0),Vector3(4.366,.122,4.366),"wood")
	g.board(Vector3(0,5.583,0),Vector3(4.39,.071,4.39),"snow")
	g.board(Vector3(0,6.51,0),Vector3(2.743,1.881,2.743),"dark")
	for i in 4:
		var rot := Basis(Vector3.UP,PI*.5*i)
		_side(g,rot)
		var a := rot*Vector3(-1.966,7.757,-1.966)
		var b := rot*Vector3(1.966,7.757,-1.966)
		var apex := Vector3.UP*8.92
		g.tri(a,b,apex,a+b+Vector3.UP*4,ROOF,Batch.WOOD)
		g.tri(a+Vector3.UP*.138,b+Vector3.UP*.138,apex+Vector3.UP*.116,Vector3.UP,SNOW,Batch.SNOW)
		g.beam(a+Vector3.UP*.046,b+Vector3.UP*.046,.133,"red_boards")
		g.beam(a+Vector3.UP*.121,b+Vector3.UP*.121,.095,"snow")
		for n in 9:
			var icicle := a.lerp(b,(n+.3)/9.)
			var drop := .063+.172*pow(cos(3.783*n+1.66*i),2)
			g.pole(icicle,icicle+Vector3.DOWN*drop,.025,.002,Color("#b0d7e5"),5,Batch.ICE,false)
	g.pole(Vector3(.95,7.66,.92),Vector3(.95,8.95,.92),.137,.134,IRON,9,Batch.METAL)
	g.pole(Vector3(.95,8.91,.92),Vector3(.95,9.06,.92),.25,.056,RUST,9,Batch.METAL)
	g.pole(Vector3(0,8.88,0),Vector3(0,10.22,0),.048,.033,PINE,7,Batch.WOOD)
	_flag(g,Vector3.UP*10.191,.96)
	# The lower run of the ladder has been torn away.
	for n in 2:
		var post := Vector3(-1.073+.59*n,1.288-.53*n,-2.249)
		g.pole(post,Vector3(post.x,6.384,-2.208),.045,.043,ASH,7,Batch.WOOD)
	for n in 12:
		var post := Vector3(-1.105,5.396-.321*n,-2.242)
		g.pole(post,post+Vector3.RIGHT*.667,.028,.028,PINE,6,Batch.WOOD)
	g.beam(Vector3(-1.098,1.49,-2.24),Vector3(-.84,1.363,-2.27),.052,"pale")


static func _side(g: Batch, rot: Basis) -> void:
	for row in 5:
		g.board(rot*Vector3(0,5.706+row*.194,-1.412),Vector3(2.91,.191,.096),"red_boards",rot)
	g.board(rot*Vector3(0,7.077,-1.403),Vector3(2.802,.862,.095),"iron",rot)
	for n in 4:
		_pane(g,rot,n,GLAZE,false)
	for n in 5:
		g.board(rot*Vector3(-1.392+n*.696,7.049,-1.46),Vector3(.079,.887,.075),"pale",rot)
	for y in [6.565,7.509]:
		g.board(rot*Vector3(0,y,-1.452),Vector3(2.976,.105,.174),"dark",rot)
	g.board(rot*Vector3(0,6.642,-1.525),Vector3(2.99,.052,.09),"snow",rot)
	g.board(rot*Vector3(0,7.637,-1.448),Vector3(3.17,.184,.198),"red_boards",rot)
	for n in 5:
		var p := rot*Vector3(-2.07+.828*n,6.069,-2.07)
		g.board(p,Vector3(.079,.969,.079),"dark",rot)
		var edge := p+Vector3.UP*.421
		g.beam(edge,edge+rot.x*.828,.076,"wood")
		g.beam(edge+Vector3.UP*.051,edge+rot.x*.829+Vector3.UP*.051,.048,"snow")
		g.cable(p,p+rot.x*.828,.041,.013,IRON,3)


static func _pane(g: Batch, rot: Basis, n: int, tint: Color, lit: bool) -> void:
	var a := rot*Vector3(-1.347+n*.696,6.68,-1.462 if not lit else -1.468)
	var b := a+rot.x*.607
	var sky := Vector3.UP*.742
	g.panel(a,b,b+sky,a+sky,-rot.z,tint,Batch.LIGHT if lit else Batch.PAINT)


static func _warmth(g: Batch) -> void:
	for side in 4:
		var rot := Basis(Vector3.UP,side*PI*.5)
		for n in 4:
			if n!=2: _pane(g,rot,n,GLOW.darkened(.135*n),true)


static func _flag(g: Batch, high: Vector3, size: float) -> void:
	var upper := high
	var lower := high+Vector3.DOWN*.51*size
	for n in 7:
		var t := float(n+1)/7.
		var crest := high+size*Vector3(t*1.42,.09*sin(t*4.33)-.18*t,.18*sin(8.61*t))
		var tail := crest+Vector3.DOWN*size*(.51-.438*t)
		g.panel(upper,lower,tail,crest,Vector3.FORWARD,SIGNAL,Batch.WOOL)
		g.panel(upper,lower,tail,crest,Vector3.BACK,SIGNAL,Batch.WOOL)
		upper = crest
		lower = tail


static func _trail(g: Batch) -> void:
	# Stakes share trunks or fallen branches so the route through the snow stays clear.
	for i in 3:
		var p: Vector3 = [Vector3(-18.27,0,24.27),Vector3(-14.35,0,25.72),Vector3(-6.19,0,18.86)][i]
		var tip := p+Vector3(.159*sin(i*8.),1.79+.29*i,.047)
		g.pole(p,tip,.047,.034,PINE,7,Batch.WOOD)
		for n in 6:
			var band := 1.-(n+1)*.067
			g.pole(p.lerp(tip,band),p.lerp(tip,band+.067),.043,.042,SIGNAL if n%2 else SNOW,7)
		_flag(g,tip,.431)
	var shoe := Vector3(-13.26,.115,25.59)
	for n in 2:
		var end := shoe+Vector3(.592+.337*n,1.241-.197*n,-.291)
		g.beam(shoe,end,.109,"red_boards",.034)
		g.beam(end,end+Vector3(.097,.181,-.078),.109,"pale",.034)
		var toe := shoe.lerp(end,.344)
		g.board(toe,Vector3(.15,.077,.13),"iron")
		shoe += Vector3(.26,0,.097)
