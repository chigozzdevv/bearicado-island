extends RefCounted
## Ash poles, lashed canvas, quilted cover and webbing straps.
const Batch := preload("res://world/scenery/batch.gd")
const GRIP := 1.215
const WIDTH := .321
const TOP := .996
const PILLOW := Vector3(.738,.225,0)
const GOLD := Color("#d0a570")
const RAW := Color("#ecd7ba")
const HIDE := Color("#5d4637")
const COTTON := Color("#a3ae9a")
const WOOL := Color("#9b4332")
const LINING := Color("#542927")


static func handle(end: float, arm: int) -> Vector3:
	return Vector3(GRIP*end,0,WIDTH if arm==0 else -WIDTH)


static func frame(g: Batch) -> void:
	for s: float in [-1,1]:
		var a := Vector3(0,0,s*WIDTH)
		g.pole(a-Vector3.RIGHT*1.41,a+Vector3.RIGHT*1.41,.03,.03,GOLD,8,Batch.WOOD)
		g.pole(a-Vector3.RIGHT*.98,a+Vector3.RIGHT*.98,.045,.045,HIDE,8)
		for end: float in [-1.,1.]:
			var at := a+Vector3.RIGHT*GRIP*end
			g.pole(at-Vector3.RIGHT*.122,at+Vector3.RIGHT*.122,.037,.039,HIDE,8)
			for i: float in [-1,1]:
				var stop := at+Vector3.RIGHT*.151*i
				g.ring(stop,Vector3.RIGHT,.038,.007,RAW,9)
		for i in 12:
			var eye := a+Vector3.RIGHT*(i*.164-.907)
			g.ring(eye,Vector3.RIGHT,.049,.008,COTTON,8)
		for x: float in [-.869,.825]:
			var peg := a+Vector3.RIGHT*x
			g.pole(peg-Vector3.UP*.135,peg,.035,.038,HIDE,7)
	g.board(Vector3(0,-.045,0),Vector3(1.919,.089,.621),"wood")
	g.board(Vector3(.755,.053,0),Vector3(.357,.144,.461),"pale")
	for i in 25:
		var x := -.935 + .061*i
		_strip(g,x,x+.061,.0,WOOL if i%7 else LINING)
	for x in [-.55,.379]:
		_strip(g,x,x+.063,.014,HIDE)
		_strip(g,x+.012,x+.017,.018,GOLD)
		_strip(g,x+.047,x+.052,.018,GOLD)
		var clip := _fold(x+.03,0.,.024)
		g.board(clip,Vector3(.084,.024,.122),"iron")
		g.board(clip+Vector3.UP*.017,Vector3(.044,.014,.101),"dark")
	for x in [-.883,-.841,.529,.557]:
		_strip(g,x,x+.018,.01,RAW)
	for s in [-1.,1.]:
		var mid := Vector3(.569,.173,s*.147)
		g.pole(mid,Vector3(.845,.184,s*.133),.087,.069,COTTON,8)
		g.pole(Vector3(-.84,.12,s*.096),Vector3(-.952,.127,s*.104),.098,.089,HIDE,9)


static func _strip(g: Batch, start: float, end: float, lift: float, shade: Color) -> void:
	for j in 10:
		var left := j*.2-1.
		var a := _fold(start,left,lift)
		var b := _fold(start,left+.2,lift)
		var c := _fold(end,left+.2,lift)
		var d := _fold(end,left,lift)
		var normal := Vector3(0,.451,left+.1)
		g.panel(a,b,c,d,normal,shade.lerp(LINING,.12+.12*sin(43.*start+left*4.)),Batch.WOOL)


static func _fold(x: float, s: float, seam: float) -> Vector3:
	var hips := smoothstep(-1.,-.092,x)
	var y := .181+.129*hips+.048*cos(9.25*x+.42)
	var wave := sin(47.*x-absf(s)*3.1)
	y += wave*.013+.008*cos(x*21.+5.*s)
	var p := s*PI*.573
	return Vector3(x,maxf(0.,cos(p)*y)+seam,(.188+hips*.095+wave*.006+seam)*sin(p))
