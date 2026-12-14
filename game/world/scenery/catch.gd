extends RefCounted

const Batch := preload("res://world/scenery/batch.gd")
const CORD := Color("#916634")
const OAK := Color("#84512a")
const TWINE := Color("#d69a4f")
const DARK := Color("#2c3c40")


static func rack(g: Batch) -> void:
	for i in 9:
		var knot := Vector3(1.65,2.1,i*.34-1.36)
		var length := .64+.088*sin(i*3.7)
		var yaw := 1.26+.54*cos(i*2.7)+PI*float(i%2)
		var axes := Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,PI/2.+.1*sin(i*2.14))
		var tail := knot-Vector3.UP*(.33+.068*sin(i*3.1))
		var tie := tail-axes.x*length*.17
		g.cable(knot,tie,.0,.009,CORD,1)
		g.ring(tie,axes.x,.043,.007,TWINE,10)
		_trout(g,tail-axes.x*.5*length,axes,length,i)
	g.cable(Vector3(1.67,2.18,-1.62),Vector3(1.67,2.18,1.62),.095,.019,CORD)
	for i in 3:
		var z := 1.4-i*.38
		var point := Vector3(2.26,.298-i*.027,z)
		g.ring(point,Vector3.LEFT,.298-i*.027,.038,CORD,20)
		g.ring(point+Vector3.RIGHT*.041,Vector3.LEFT,.245-i*.027,.036,TWINE,20)


static func basket(g: Batch) -> void:
	g.pole(Vector3.DOWN*.19,Vector3.UP*.14,.249,.284,Color("#4f3926"),16,Batch.WOOD)
	for i in 16:
		var direction := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/16.)
		var spoke := direction*.25-Vector3.UP*.205
		g.pole(spoke,direction*.303+Vector3.UP*.208,.017,.024,CORD,5)
	for j in 9:
		var y := -.171+j*.042
		var last: Vector3
		for i in 17:
			var r := .274 + .132*y + .012*cos((i+j)*PI)
			var point := Vector3.UP*y+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/16.)*r
			if i>0: g.pole(last,point,.022,.021,TWINE.darkened(.17*float((i+j)%3)),4,Batch.PAINT,false)
			last=point
	for side in [-1,1]:
		g.ring(Vector3.UP*side*.19,Vector3.UP,.277+side*.025,.021,OAK,16)
		g.cable(Vector3(.0,.13,.28*side),Vector3.UP*.52,.016,.018,TWINE,4)
	for j in 4:
		var axes := Basis(Vector3.UP,PI*float(j%2)+.18*cos(j*2.7))*Basis(Vector3.RIGHT,1.29+.42*sin(j))
		_trout(g,Vector3(.028*cos(j),.203+.018*sin(j),j*.106-.157),axes,.443+.062*sin(j),j)
	g.pole(Vector3(0,.52,-.074),Vector3(0,.52,.074),.036,.036,TWINE,9,Batch.WOOD)
	for i in [-1,1]: g.ring(Vector3(0,.52,.057*i),Vector3.BACK,.04,.008,OAK,10)


# Sections run from mouth to tail root. The upper and lower halves of the
# body have different profiles. A silver flank separates the dorsal spots.
static func _trout(g: Batch, at: Vector3, basis: Basis, size: float, index: int) -> void:
	var pose := Transform3D(basis.scaled_local(Vector3.ONE*size),at)
	var back: Color = [Color("335c5c"),Color("28434e"),Color("4e665f")][index%3]
	var flank: Color = [Color("bd7764"),Color("86a9ae"),Color("c39169")][index%3]
	var pale := Color("ded1b1")
	var fin := back.lerp(flank,.46)
	var last := PackedVector3Array()
	for section: Vector4 in [Vector4(-.50,-.026,.018,.012),Vector4(-.414,0,.074,.054),
			Vector4(-.31,.003,.114,.073),Vector4(-.06,.008,.127,.078),
			Vector4(.16,.003,.078,.051),Vector4(.338,.014,.032,.024)]:
		var ring := PackedVector3Array()
		for j in 10:
			var angle := TAU*j/10.
			ring.append(pose*Vector3(section.x,section.y+section.z*cos(angle),section.w*sin(angle)))
		if not last.is_empty():
			for j in 10:
				var next := (j+1)%10
				var t := cos((j+.5)*TAU/10.)
				var dye := pale.lerp(flank,smoothstep(-.86,-.05,t)).lerp(back,smoothstep(.04,.77,t))
				var axis := basis*Vector3(0,t,sin((j+.5)*TAU/10.))
				g.panel(last[j],last[next],ring[next],ring[j],axis,dye)
		last = ring
	# Forked tail, dorsal and pelvic fins.
	for side: float in [-1.,1.]:
		var outward := basis.z*side
		for positions: Array in [[Vector2(.296,.023),Vector2(.50,.147),Vector2(.457,.01),Vector2(.50,-.096),Vector2(.296,-.006)],
				[Vector2(-.15,.10),Vector2(.015,.204),Vector2(.071,.115),Vector2(.116,.08)],
				[Vector2(-.15,-.078),Vector2(.056,-.152),Vector2(-.004,-.077)]]:
			for j in range(1,positions.size()-1):
				g.tri(pose*Vector3(positions[0].x,positions[0].y,0),pose*Vector3(positions[j].x,positions[j].y,0),
					pose*Vector3(positions[j+1].x,positions[j+1].y,0),outward,fin)
		var eye := pose*Vector3(-.413,.022,.048*side)
		g.pole(eye,eye+outward*size*.012,.025*size,.019*size,Color("d4b366"),7)
		g.pole(eye+outward*.011*size,eye+outward*.016*size,.015*size,.013*size,Color("111820"),7)
		g.tri(pose*Vector3(-.301,0,.073*side),pose*Vector3(-.161,-.089,.097*side),
			pose*Vector3(-.294,-.045,.073*side),outward,fin)
		for j in 7:
			var p := Vector3(-.29+.07*j,.055+.025*cos(j*2.73),.073-.012*cos(j))
			p.z *= side
			g.tri(pose*(p-Vector3.RIGHT*.009),pose*(p+Vector3.UP*.012),pose*(p+Vector3.RIGHT*.01),outward,DARK)


static func prepare(parent: Node3D, palette: Dictionary) -> void:
	Batch.mount(parent,palette,"IceHole",net)
	Batch.mount(parent,palette,"FishCreel",basket)
	Batch.mount(parent,palette,"Salmon",salmon)


static func salmon(g: Batch) -> void:
	_trout(g,Vector3.ZERO,Basis.IDENTITY,.693,0)


static func net(g: Batch) -> void:
	for side in [-1,1]:
		var a := Vector3(-.33,-.055,side*.57)
		var b := Vector3(-.22,1.82,0)
		g.pole(a,b,.052,.044,Color("765138"),8,Batch.WOOD)
		g.pole(a,b.lerp(a,.79),.054,.05,Color("476373"),7)
	g.pole(Vector3(-.29,1.68,0),Vector3(.35,1.68,0),.052,.049,Color("9e7042"),9,Batch.WOOD)
	g.ring(Vector3(.04,1.62,0),Vector3.BACK,.073,.018,Color("243537"),12)
	for i in 5:
		g.ring(Vector3(-.22,1.59+i*.029,0),Vector3.UP,.099,.017,TWINE,10)
	g.pole(Vector3(0,-.013,0),Vector3(0,.026,0),.429,.416,Color("0c3341"),27)
	var previous := Vector3.ZERO
	var inside := Vector3.ZERO
	for i in 25:
		var theta := TAU*float(i)/24.
		var dir := Vector3.RIGHT.rotated(Vector3.UP,theta)
		var inner := dir*(.417+.018*sin(theta*9.))+Vector3.UP*.062
		var crust := dir*(.798+.093*sin(theta*11.)) - Vector3.UP*.018
		if i>0:
			g.panel(previous,inside,inner,crust,Vector3.UP,Color("9fbcca"),Batch.ICE)
			g.panel(inner,inside,inside-Vector3.UP*.063,inner-Vector3.UP*.063,-dir,Color("226777"),Batch.ICE)
		inside=inner
		previous=crust
		if i%2:
			var size := g.rng.randf_range(.04,.137)
			g.board(inner+dir*.081,Vector3(size,.048,.095),"snow",Basis(Vector3.UP,theta)*Basis(Vector3.BACK,.36))
