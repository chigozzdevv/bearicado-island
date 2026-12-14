extends RefCounted
## Patterns stay with the owner. Packs and tools change with the assignment.
const Cut := preload("res://characters/visuals/mesh.gd")
const WOOL := Cut.Surface.WOOL
const KNIT := Cut.Surface.KNIT
const LEATHER := Cut.Surface.LEATHER
const METAL := Cut.Surface.METAL
const HIDE := Color("#543929")
const TRIM := Color("#96734e")
const HORN := Color("#312921")
const BRASS := Color("#ae8755")
enum { ANORAK, PEACOAT, FIELD, MEDIC, APRON, DUFFLE }

static func pattern(who: String, role: String) -> int:
	match who:
		"Mara", "Signe": return ANORAK
		"Iven", "Liv": return PEACOAT
		"Edda": return MEDIC
		"Tova", "Kari": return FIELD
		"Nils", "Oskar": return APRON
		"Runa", "Astrid", "Soren": return DUFFLE
	return DUFFLE if role == "wall" else FIELD

static func shoulder(style: int, wool: Color, patch: Color) -> Color:
	match style:
		ANORAK: return wool.darkened(.11)
		MEDIC: return Color("873f33")
		FIELD: return patch.lerp(Color("584331"),.22)
		APRON: return Color("6b4330")
	return patch

# A fold is a rolled strip between corresponding rows, from hem to neck.
# The outer stitches catch the light while the underside falls into shadow.
static func _fold(s:Cut,body:Node3D,side:float,inner:Array[Vector3],outer:Array[Vector3],dye:Color,puff:float) -> void:
	var batch := s._batch(body)
	const CURVE := [0.,.09,.34,.74,.92,1.]
	const LIFT := [-.55,.27,.87,1.,.51,-.52]
	for i in inner.size():
		var a := inner[i]
		var b := outer[i]
		var tangent := ((inner[mini(inner.size()-1,i+1)]+outer[mini(inner.size()-1,i+1)])-
			(inner[maxi(0,i-1)]+outer[maxi(0,i-1)])).normalized()
		for j in CURVE.size():
			var u:float = CURVE[j]
			var point := a.lerp(b,u)
			point.z -= puff*LIFT[j]
			var along: Vector3 = b-a
			var prev := maxi(0,j-1)
			var next := mini(CURVE.size()-1,j+1)
			along.z -= puff*(LIFT[next]-LIFT[prev])/(CURVE[next]-CURVE[prev])
			var normal := tangent.cross(along).normalized()
			point.x *= side
			normal.x *= side
			var thread := dye.darkened(.23 if j==0 or j==5 else 0.)
			if j==4: thread = thread.lightened(.048)
			batch.record(point,normal,thread,Cut.FINISH[WOOL])
			if i==0 or j==0: continue
			var d := batch.vertices.size()-1
			var c := d-1
			var lead := d-CURVE.size()
			var back := lead-1
			if side > 0.:
				batch.indices.append_array(PackedInt32Array([back,lead,c,lead,d,c]))
			else:
				batch.indices.append_array(PackedInt32Array([c,lead,back,c,d,lead]))

static func tow_rope(s: Cut, pack: Node3D) -> void:
	if s.prepared: return
	var coil := s._batch(pack)
	var start := coil.vertices.size()
	# Lay one continuous coil over the bag and bind it under the top flap.
	for i in 106:
		var t := float(i)/105.0
		var phi := TAU*5.*t
		var up := Vector3(cos(phi),sin(phi),0.)
		var center := Vector3(.070*up.x,-.075+.117*up.y,.149+.061*t-.028*up.y)
		for j in 6:
			var a := TAU*float(j)/6.
			var normal := up*cos(a) + Vector3.BACK*sin(a)
			var yarn := Color("a28355").lerp(Color("69513b"),.32+.25*sin(2.4*i+2.*a))
			coil.record(center+normal*.0073,normal,yarn,Cut.FINISH[KNIT])
			if i==0: continue
			var p := start+6*i+j
			var q := start+6*i+(j+1)%6
			coil.indices.append_array(PackedInt32Array([p-6,q-6,p,q-6,q,p]))
	for side:float in [-1,1]:
		var at := Vector3(side*.036,.018,.19)
		s.box(pack,at,Vector3(.034,.059,.02),HIDE,Vector3(-.2,0,side*.4),LEATHER)
		s.taper(pack,at,at+Vector3.BACK*.015,.006,.007,TRIM,7)

static func _welt(s:Cut,body:Node3D,side:float,color:Color) -> void:
	var edge: Array[Vector3] = [Vector3(.080,-.121,-.197),Vector3(.098,-.075,-.19),
		Vector3(.12,-.036,-.179),Vector3(.142,.002,-.159),Vector3(.151,.021,-.146)]
	var lip: Array[Vector3]=[]
	for p in edge:
		lip.append(p+Vector3(.024,-.014,.009))
	_fold(s,body,side,edge,lip,color,.007)
	_button(s,body,Vector3(side*.103,-.113,-.200),.005,TRIM)

static func _button(s:Cut,body:Node3D,p:Vector3,r:float,tone:Color) -> void:
	s.taper(body,p,p+Vector3.FORWARD*.006,r,r*.91,tone,10)
	s.taper(body,p+Vector3.FORWARD*.006,p+Vector3.FORWARD*.007,r*.68,r*.61,tone.darkened(.32),8)

static func _lapels(s:Cut,body:Node3D,coat:Color,patch:Color) -> void:
	for side:float in [-1,1]:
		_fold(s,body,side,
			[Vector3(.012,.311,-.163),Vector3(.037,.384,-.161),Vector3(.066,.445,-.165),Vector3(.078,.472,-.164)],
			[Vector3(.016,.313,-.164),Vector3(.092,.382,-.165),Vector3(.16,.447,-.143),Vector3(.191,.487,-.12)],
			patch.lerp(coat,.6), .016)
		_fold(s,body,side,
			[Vector3(.071,.451,-.17),Vector3(.069,.497,-.168),Vector3(.081,.548,-.149),Vector3(.096,.599,-.121)],
			[Vector3(.075,.455,-.17),Vector3(.166,.502,-.143),Vector3(.187,.545,-.115),Vector3(.138,.592,-.103)],
			patch,.013)
		for row in 3:
			var y := .232 + row*.066
			_button(s,body,Vector3(side*(.079+row*.003),y,-.147-.005*row),.012,TRIM)
	s.strand(body,[Vector3(-.084,.188,-.142),Vector3(-.087,.298,-.145),Vector3(-.091,.403,-.146)],.003,patch)

static func _bib(s:Cut,body:Node3D) -> void:
	# Split hide overalls. Top corners tuck under the two shoulder straps.
	s.tailored(body,Vector3.ZERO,[
		Vector4(.188,.176,.035,-.126),Vector4(.244,.166,.04,-.131),
		Vector4(.325,.134,.027,-.143),Vector4(.411,.133,.029,-.141),
		Vector4(.427,.126,.026,-.141)
	],HIDE,LEATHER,.039,.71,18)
	for side:float in [-1,1]:
		var x := side*.112
		s.box(body,Vector3(x,.494,-.131),Vector3(.048,.206,.023),HIDE,Vector3(.13,-side*.38,-side*.18),LEATHER)
		_button(s,body,Vector3(x,.419,-.157),.011,TRIM)
	s.box(body,Vector3(.031,.307,-.174),Vector3(.133,.087,.015),HIDE.darkened(.19),Vector3(0,-.12,-.07),LEATHER)
	s.strand(body,[Vector3(-.036,.35,-.181),Vector3(.094,.342,-.17)],.004,TRIM)

static func front(s:Cut,body:Node3D,style:int,coat:Color,patch:Color) -> void:
	if s.prepared: return
	if style == PEACOAT: _lapels(s,body,coat,patch)
	elif style == APRON: _bib(s,body)
	elif style == DUFFLE:
		for i in 3:
			var y := .254+i*.092
			var z := -.164 - .005*i
			for side:float in [-1,1]:
				s.oval(body,Vector3(.060*side,y,z+.006),Vector3(.061,.039,.012),HIDE,Vector3.ZERO,LEATHER)
			s.strand(body,[Vector3(-.057,y,z),Vector3(.009,y-.003,z-.012),Vector3(.053,y,z)],.0058,TRIM)
			s.taper(body,Vector3(.007,y-.022,z-.013),Vector3(.022,y+.025,z-.013),.009,.007,Color("977650"),8)
	else:
		# A folded storm flap, dark snaps and a pull tab.
		for i in 4:
			_button(s,body,Vector3(.003,.232+i*.084,-.167-.005*minf(i,2.0)),.009,HORN)
		s.box(body,Vector3(0,.485,-.177),Vector3(.013,.014,.009),TRIM,Vector3.ZERO,METAL)
		s.strand(body,[Vector3(0,.484,-.182),Vector3(.007,.456,-.181),
			Vector3(.013,.452,-.179),Vector3(.006,.484,-.182)],.003,HIDE)
	if style == MEDIC:
		var x := -.088
		s.box(body,Vector3(x,.368,-.164),Vector3(.103,.112,.012),Color("1f5051"),Vector3(0,.27,0),KNIT)
		for spoke in 3:
			var tilt := PI * (float(spoke) / 3. + .5)
			s.box(body,Vector3(x,.368,-.172 - spoke*.0006),Vector3(.081,.015,.004),Color("ebe2c6"),Vector3(0,.27,tilt),KNIT)
	if style == FIELD:
		# Angled map case, low enough to clear the binoculars.
		var at := Vector3(-.133,.054,-.171)
		for link:float in [0.0, .076]:
			s.box(body,Vector3(-.057-link,.128,-.174+link*.37),Vector3(.029,.119,.022),HIDE,Vector3(-.23,.29,.15),LEATHER)
			_button(s,body,Vector3(-.061-link,.113,-.188+link*.37),.007,TRIM)
		s.tailored(body,at,[
			Vector4(-.098,.079,.014,.006),Vector4(-.088,.095,.044,.008),
			Vector4(.011,.09,.045,.009),Vector4(.064,.091,.042,.016)
		],HIDE,LEATHER,.022,.55,16)
		s.tailored(body,at+Vector3(0,.024,-.008),[
			Vector4(-.036,.068,.035,.01),Vector4(-.025,.092,.049,.008),
			Vector4(.044,.094,.049,.01),Vector4(.052,.085,.044,.014)
		],HIDE.darkened(.21),LEATHER,.018,.54,16)
		s.strand(body,[at+Vector3(-.068,.011,-.038),at+Vector3(-.007,-.009,-.05),
			at+Vector3(.065,.003,-.041)],.0024,TRIM)
		s.box(body,at+Vector3(.009,-.026,-.053),Vector3(.033,.077,.016),TRIM,Vector3(0,.28,-.04),LEATHER)
		_button(s,body,at+Vector3(.009,-.034,-.062),.012,BRASS)
	for side:float in [-1,1]:
		if style != FIELD or side>0:
			_welt(s,body,side,patch)
