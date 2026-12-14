extends Node3D
## A wind pump feeds the evaporators. The crank and piston share a phase.
const Batch := preload("res://world/scenery/batch.gd")
const SCALE := Color("#ebd8a1")
const RED := Color("#993e28")
const TIN := Color("#96aaa8")
const STEM := Color("#414a4a")
const BRASS := Color("#d39243")
const SHAFT := Vector3(0,4.36,-.37)
var _fan: MeshInstance3D
var _lift: MeshInstance3D
var _angle := 0.0
var _direction := 1.0


static func install(w, site: Node3D, pans: Array, kiln: Vector3) -> void:
	for i in 2:
		var pump := new() as Node3D
		site.add_child(pump)
		var side := 1. if i==1 else -1.
		pump.position = pans[i]+Vector3(1.89*side,0,1.3)
		pump._assemble(w,side)
		w._solid(site,pump.position+Vector3.UP*1.72,Vector3(1.055,3.54,1.12))
		Batch.mount(site,w._materials,"SaltBanks",_banks).position = pans[i]
	Batch.mount(site,w._materials,"Evaporator",_hearth).position = kiln


func _assemble(w, direction: float) -> void:
	_direction = direction
	_angle = direction*1.81
	Batch.mount(self,w._materials,"SaltPump",_base)
	_fan = Batch.mount(self,w._materials,"WindRose",_rotor)
	_lift = Batch.mount(self,w._materials,"Piston",_piston)
	_fan.position = SHAFT+Vector3.FORWARD*.34
	var conduit := Batch.mount(self,w._materials,"BrineDownpipe",_pipe)
	if direction>0: conduit.rotation.y = PI
	_process(0.)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _fan: return
	_angle = fposmod(_angle+delta*(1.17+.28*_direction+.11*sin(_angle)),TAU)
	_fan.rotation.z = _angle
	_lift.position.y = cos(_angle)*.144


static func _base(g: Batch) -> void:
	var top := Vector3.UP*4.22
	for dx in [-1.,1.]:
		for dz in [-1.,1.]:
			var corner := Vector3(dx,0,dz)
			g.beam(corner*.54,top+corner*.148,.115,"dark")
			g.board(corner*.54+Vector3.UP*.18,Vector3(.28,.387,.28),"stone")
			g.beam(corner*.44+Vector3.UP*.93,Vector3(-dx*.331,2.18,dz*.331),.062,"pale")
			g.beam(corner*.325+Vector3.UP*2.18,Vector3(.192*dx,3.76,-.192*dz),.065,"pale")
	for i in 3:
		var pos := Vector3(0,.92+i*1.38,0)
		var side := 1.075-i*.242
		for s in [-.5,.5]:
			g.board(pos+Vector3.RIGHT*side*s,Vector3(.078,.132,side+.12),"blue_boards")
			g.board(pos+Vector3.BACK*side*s,Vector3(side+.12,.132,.078),"blue_boards")
	g.board(Vector3(0,4.22,0),Vector3(.58,.42,.52),"red_boards")
	g.board(Vector3(0,4.48,0),Vector3(.684,.11,.73),"snow")
	g.pole(SHAFT+Vector3.BACK*1.76,SHAFT+Vector3.FORWARD*.42,.056,.121,STEM,10)
	for side in [-1.,1.]:
		var end: Vector3 = SHAFT+Vector3.BACK*1.84+Vector3.RIGHT*side*.03
		g.panel(end+Vector3(0,.043,-.79),end+Vector3(0,.36,0),end-Vector3.UP*.372,end+Vector3(0,-.071,-.79),Vector3.RIGHT*side,RED)
	g.pole(Vector3.UP*.083,Vector3.UP*1.48,.235,.145,RED,12)
	for y in [.29,1.18,1.44]: g.ring(Vector3.UP*y,Vector3.UP,.23-.05*y,.035,STEM,14)


static func _pipe(g: Batch) -> void:
	var a := Vector3.UP*.65
	var b := Vector3(.915,.65,0)
	g.pole(a,b,.115,.115,TIN,10)
	g.pole(b,Vector3(.915,.108,0),.115,.115,TIN,10)
	g.pole(Vector3(.915,.108,0),Vector3(1.28,.108,0),.115,.115,STEM,10)
	for x in [.253,.734,.868]:
		g.ring(Vector3(x,.65,0),Vector3.RIGHT,.12,.021,BRASS,10)


static func _piston(g: Batch) -> void:
	g.pole(Vector3.UP*1.08,Vector3.UP*3.97,.055,.055,TIN,9)
	g.pole(Vector3.UP*1.75,Vector3.UP*2.02,.089,.089,BRASS,9)
	g.pole(Vector3.UP*3.82,Vector3.UP*4.22,.082,.082,STEM,9)


static func _rotor(g: Batch) -> void:
	g.pole(Vector3.BACK*.18,Vector3.FORWARD*.216,.212,.12,BRASS,14)
	g.ring(Vector3.ZERO,Vector3.BACK,1.19,.031,STEM,30)
	g.ring(Vector3.ZERO,Vector3.BACK,.635,.019,STEM,18)
	for i in 16:
		var axis := Basis(Vector3.BACK,TAU*i/16.)
		var color := TIN if i%4>0 else RED
		var point := axis*Vector3(0,.41,0)
		var outer := axis*Vector3(0,1.412,0)
		g.pole(axis.y*.161,axis.y*1.244,.023,.015,STEM,5)
		for s in [-1.,1.]:
			var normal := axis*Vector3(.41,.0,1.)*float(s)
			g.panel(point+axis*Vector3(-.052,0,.03),outer+axis*Vector3(-.174,0,.081),
				outer+axis*Vector3(.19,0,-.094),point+axis*Vector3(.073,0,-.03),normal,color)
			g.panel(outer+axis*Vector3(-.176,0,.082),outer+axis*Vector3(.191,0,-.095),
				outer+axis*Vector3(.20,.126,-.099),outer+axis*Vector3(-.183,.126,.086),normal,SCALE)


static func _hearth(g: Batch) -> void:
	for s in [-1.,1.]:
		var corner := Vector3(s*.775,.68,.447)
		for n in 6:
			var width := .36+cos(n*3.14)*.04
			g.board(corner+Vector3(.0,n*.187-.502,-.453),Vector3(width,.175,.365),"blue_stone" if n%2 else "stone")
		g.beam(Vector3(.8*s,.077,-.16),Vector3(.8*s,1.76,-.16),.116,"iron")
		g.pole(Vector3(.93*s,.31,.76),Vector3(2.07*s,.31,.76),.094,.094,BRASS,12)
		g.pole(Vector3(2.07*s,.31,.76),Vector3(2.07*s,0.,-.56),.096,.096,STEM,10)
		for i in 3:
			g.pole(Vector3(.63*s,3.11+i*.32,1.13),Vector3(.63*s,3.212+i*.32,1.13),.44,.446,RED,9)
		g.board(Vector3(.588*s,1.74,.01),Vector3(.92,.151,.22),"dark")
	g.board(Vector3(0,1.77,-.052),Vector3(2.21,.154,.266),"iron")
	g.board(Vector3(0,1.9,-.08),Vector3(2.24,.106,.29),"snow")
	g.ring(Vector3(0,1.76,-.219),Vector3.FORWARD,.157,.028,BRASS,12)
	g.pole(Vector3(0,1.76,-.201),Vector3(0,1.76,-.227),.125,.125,Color("#88cac8"),12,Batch.ICE)


static func _banks(g: Batch) -> void:
	for i in 23:
		var p := Vector3(cos(i*2.27)*.85,.13,2.0*sin(i*2.81))
		var scale := .071+absf(.066*sin(i*2.424))
		_crystal(g,p,scale,i)
	for s in [-1.,1.]:
		for i in 5:
			var cluster := Vector3(1.105*s,.26,-1.13+i*.752)
			for j in 4:
				var p := cluster+Vector3(.047*sin(j*6.+i),-.054,.074*j)
				_crystal(g,p,.085+.088*g.rng.randf(),j+i)


static func _crystal(g: Batch,p: Vector3,r: float,id: int) -> void:
	var tilt := Basis(Vector3.RIGHT,.4*sin(id))*Basis(Vector3.BACK,.61*cos(id*1.81))
	var tip := p+tilt.y*r*(1.6+.5*sin(id*2.343))
	var base := p-tilt.y*.05
	for k in 5:
		var n := tilt.x.rotated(tilt.y,k*TAU/5.)
		var m := tilt.x.rotated(tilt.y,(k+1)*TAU/5.)
		var top := tip-tilt.y*r*.64
		var col := Color("#63b7b0") if k%2 else Color("#a8d7ce")
		g.panel(base+n*r*.56,base+m*r*.56,top+m*r*.43,top+n*r*.43,n+m,col,Batch.ICE)
		g.tri(top+n*r*.43,top+m*r*.43,tip,n+m,Color("#deece3"),Batch.ICE)
