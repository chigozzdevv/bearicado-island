extends RefCounted
## The weathered northwest face, southern escarpment and broken mouth of
## the river share a coastline. The mine sits in a cut between two spurs.
const Batch := preload("res://world/scenery/batch.gd")
const Shore := preload("res://outpost/geography.gd")
const FROST := Color("#d4e4ec")
const FACES := [
	Vector4(-24.4,-12.58,2.44,3.54), Vector4(-20.9,-16.3,3.38,4.2),
	Vector4(-17.88,-23.3,4.14,6.47), Vector4(-13.90,-24.86,4.4,8.35),
	Vector4(-10.52,-24.55,2.91,5.75), Vector4(-7.31,-27.42,4.44,8.87),
	Vector4(-4.27,-27.93,2.82,6.3), Vector4(0.5,-29.4,4.58,4.92),
	Vector4(-4.22,-21.96,1.38,3.21), Vector4(-15.53,-21.74,1.48,3.48)
]
const CREST := [
	Vector4(-18.78,26.95,1.76,1.54),Vector4(-16.82,28.77,2.82,3.21),
	Vector4(-13.5,29.3,3.41,4.85),Vector4(-10.27,29.57,2.87,2.41),
	Vector4(-14.35,27.67,1.33,1.76),Vector4(-4.02,30.84,1.53,1.65)
]


static func build(world: Node3D, palette: Dictionary) -> void:
	var land := world.get_node("Terrain")
	preload("res://world/scenery/lookout.gd").install(world,land,palette)
	# Preserve the actual slope for feet and line of sight.
	for model in [
		Batch.mount(land,palette,"Quarry",_escarpment.bind(FACES,9416)),
		Batch.mount(land,palette,"GraniteCrest",_escarpment.bind(CREST,8224)),
		Batch.mount(land,palette,"Icefall",_icefall),
	]:
		model.create_trimesh_collision()
	var rushes := Batch.mount(land,palette,"ReedBeds",_banks)
	rushes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rushes.visibility_range_end = 48.0


static func _escarpment(g: Batch, faces: Array, seed_value: int) -> void:
	g.rng.seed = seed_value
	for site: Vector4 in faces:
		var at := Vector3(site.x,0,site.y)
		var height := site.w
		var size := site.z
		_outcrop(g,at,height,size)
		for i in 4:
			var foot := Vector3(sin(1.59*i+height),0,cos(1.59*i+height))
			var perch := g.rng.randf_range(.27,.79)*height
			_outcrop(g,at+foot*size*.72,perch,size*g.rng.randf_range(.31,.53))
	if seed_value == 9416: _cut(g)
	else: _fallen_pine(g)


static func _outcrop(g: Batch, at: Vector3, height: float, width: float, ice := false) -> void:
	var side := Batch.ICE if ice else Batch.BASALT
	var rock := Color("#589daf") if ice else Color("#92acba")
	var crest := Color("#a6dae4") if ice else Color("#e6f4f8")
	var lean := Vector3(g.rng.randf_range(-.42,.45),0,g.rng.randf_range(-.39,.24))
	var turn := g.rng.randf_range(-PI,PI)
	var peak := at+Vector3.UP*height+lean*width
	var rings: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array(),PackedVector3Array(),PackedVector3Array(),PackedVector3Array()]
	var count := 12 if width>1.3 else 7
	var skirt := minf(height*.13,.28)
	var drift := Vector3(cos(turn),0,sin(turn))*minf(height/width*.38,.59)
	for i in count:
		var phi := TAU*float(i)/count+turn+g.rng.randf_range(-.13,.13)
		var ray := Vector3(sin(phi),0,cos(phi))*width*g.rng.randf_range(.83,1.05)
		var seam := g.rng.randf_range(.28,.62)
		rings[0].append(at+ray+Vector3.DOWN*2.85)
		rings[1].append(at.lerp(peak,seam)+ray*g.rng.randf_range(.77,1.02))
		var ledge := ray*g.rng.randf_range(.32,.68)
		var lip := peak+ledge-Vector3.UP*(skirt*(1.74+.68*sin(phi*2.7))+drift.dot(ledge))
		rings[2].append(lip)
		var cap := skirt*(.58+.29*cos(phi*3.1))
		rings[3].append(lip+Vector3.UP*cap+ledge*.014)
		rings[4].append(lip.lerp(peak,.31)+Vector3.UP*skirt*.97)
	for i in count:
		var j := (i+1)%count
		var face := (rings[0][i]+rings[0][j])*.5-at
		face.y = 0
		var stain := g.rng.randf_range(.04,.44)
		for n in 4:
			var tint := rock.lerp(crest,clampf(.27*n+stain,0.,1.))
			if n>=2: tint = FROST.darkened(.13 if n==2 else .04)
			g.panel(rings[n][i],rings[n][j],rings[n+1][j],rings[n+1][i],face,tint,side if n<2 else Batch.SNOW)
		g.tri(peak+Vector3.UP*skirt,rings[4][i],rings[4][j],Vector3.UP,FROST,Batch.SNOW)
		if not ice and width>1.3:
			_flake(g,rings[1][i],rings[1][j],rings[2][i],rings[2][j],face.normalized())
		if ice and g.rng.randf() > .38:
			var top := rings[3][i]
			g.pole(top,top+Vector3.DOWN*skirt*g.rng.randf_range(.92,3.59),skirt*.32,.009,crest,4,Batch.ICE,false)


static func _flake(g: Batch, a: Vector3, b: Vector3, c: Vector3, d: Vector3, side: Vector3) -> void:
	# A fractured seam midway up the face catches more snow than the lip.
	var t := g.rng.randf_range(.13,.74)
	var height := minf((a.y-c.y)*-.21,.47)
	if height<.15: return
	var left := a.lerp(c,t)-side*.11
	var right := b.lerp(d,t)-side*.14
	var tip := left.lerp(right,.63)+side*height
	var cap := tip+Vector3.UP*height*.22
	g.tri(left,right,cap,Vector3.UP,FROST,Batch.SNOW)
	g.tri(tip,left,cap,side,Color("#c1d9e8"),Batch.SNOW)
	g.tri(tip,cap,right,side,Color("#bcceda"),Batch.SNOW)
	var low := tip.lerp(a,.65)-side*height
	g.tri(tip,left,low,side,Color("#8b949c"),Batch.BASALT)
	g.tri(tip,low,right,side,Color("#b2bac4"),Batch.BASALT)


static func _cut(g: Batch) -> void:
	const MOUTH := Vector3(-7.29,0,-22.32)
	var lamp := Color("#ffb459")
	for i in 3:
		var frame := MOUTH+Vector3.FORWARD*.73*i
		g.board(frame+Vector3.UP*2.68,Vector3(2.56,.31,.28),"wood")
		for s: float in [-1,1]:
			var foot := frame+Vector3.RIGHT*s*1.11
			g.beam(foot,foot+Vector3(-.14*s,2.54,0),.24,"log")
			g.beam(foot+Vector3.UP*1.76,frame+Vector3(.32*s,2.54,0),.19,"dark")
			g.board(foot+Vector3.UP*.26,Vector3(.46,.59,.56),"rock")
			if i==0:
				g.pole(foot+Vector3(-.31*s,1.94,.04),foot+Vector3(-.31*s,2.13,.04),.057,.042,lamp,6,Batch.LIGHT)
	g.board(MOUTH+Vector3(0,1.26,-1.62),Vector3(2.24,2.97,.23),"iron")
	g.board(MOUTH+Vector3(0,2.94,-.67),Vector3(2.69,.29,1.73),"snow")
	for x: float in [-.35,.35]:
		g.board(MOUTH+Vector3(x,.033,-.81),Vector3(.09,.1,1.77),"iron")
	# Steel lines continue to a second, abandoned tower higher up the pass.
	var head := Vector3(-13.8,10.26,-24.52)
	for x: float in [-.67,.67]:
		var apex := head+Vector3.RIGHT*x
		g.beam(apex,apex+Vector3(x*.74,-4.41,0),.19,"wood")
		g.beam(apex+Vector3.DOWN*1.04,apex+Vector3(-x*2.3,-2.61,0),.11,"dark")
		g.cable(apex,Vector3(-7.29+x*.86,3.99,-21.03),.86,.029,Color("#372c22"))
	g.board(head,Vector3(2.11,.22,.29),"log")
	g.board(head+Vector3.UP*.16,Vector3(2.16,.11,.34),"snow")


static func _fallen_pine(g: Batch) -> void:
	var a := Vector3(-14.73,.26,25.89)
	var b := Vector3(-9.75,.16,27.21)
	g.pole(a,b,.28,.14,Color("#875332"),9,Batch.WOOD)
	g.pole(a+Vector3.UP*.17,b+Vector3.UP*.09,.158,.085,FROST,8,Batch.SNOW)
	for i in 9:
		var start := a.lerp(b,float(i+1)*.097)
		g.pole(start,start+Vector3(.36,.36+.27*cos(i),.5*sin(2.1*i)),.066,.018,Color("#543926"),5,Batch.WOOD)


static func _icefall(g: Batch) -> void:
	g.rng.seed = 88726
	for p: Vector4 in [
			Vector4(9.89,-29.8,3.94,3.87),Vector4(14.04,-30.73,3.63,7.36),
			Vector4(17.39,-28.19,2.24,4.28),Vector4(20.37,-28.81,3.85,5.61),
			Vector4(23.42,-27.31,1.95,2.18),Vector4(27.5,-24.99,2.84,3.88),
			Vector4(26.47,-21.45,2.31,2.31),Vector4(16.33,-25.03,1.52,2.4)
	]:
		var at := Vector3(p.x,-.32,p.y)
		_outcrop(g,at,p.w,p.z,true)
		for i in 4:
			var delta := Vector3(sin(i*1.89),0,cos(i*1.89))
			_outcrop(g,at+delta*p.z*.89,p.w*g.rng.randf_range(.29,.83),p.z*.48,true)


static func _banks(g: Batch) -> void:
	g.rng.seed = 24160
	for wall: float in [-1,1]:
		for z in [-17.2,-11.93,-3.69,-.87,5.44,11.67,14.12,18.3]:
			var start := Shore.river_point(z,wall)
			for i in 8:
				var p := start+Vector3(g.rng.randf_range(-.3,.28),-.044,g.rng.randf_range(-1.28,1.28))
				for j in 6:
					var v := Vector3(g.rng.randf_range(-.26,.19),g.rng.randf_range(.23,.66),g.rng.randf_range(-.16,.16))
					var colour := Color("#9b7342").lerp(Color("#ffe69d"),g.rng.randf_range(.04,.65))
					var r := Vector3(.009,0,.009*wall)
					var tip := p+v
					g.tri(p-r,p+r,tip,Vector3.RIGHT,colour)
					g.tri(p-r,p+r,tip,Vector3.LEFT,colour)
					if j==0: g.pole(tip-v*.2,tip,.02,.027,Color("#72451a"),5,Batch.PAINT,false)
				var ice := p+Vector3.LEFT*wall*g.rng.randf_range(.34,.95)
				var size := g.rng.randf_range(.09,.23)
				var up := Vector3.UP*size*g.rng.randf_range(.26,1.05)
				var a := ice+Vector3.RIGHT*size
				var b := ice+Vector3.LEFT*size
				var c := ice+Vector3.FORWARD*size*2.
				g.tri(a,b,c,Vector3.UP,FROST,Batch.SNOW)
				g.tri(a,b,b+up,Vector3.BACK,Color("#8cc9dc"),Batch.ICE)
				g.tri(a,c,b+up,Vector3.UP,FROST,Batch.SNOW)
				g.tri(b,c,b+up,Vector3.LEFT,Color("#80b6c8"),Batch.ICE)
