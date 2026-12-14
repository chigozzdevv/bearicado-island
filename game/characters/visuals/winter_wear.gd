extends RefCounted
## Pieces sewn to each character's existing animated head and coat joints.
const Workwear := preload("res://characters/visuals/workwear.gd")
const Cut := preload("res://characters/visuals/mesh.gd")
const WOOL := Cut.Surface.WOOL
const KNIT := Cut.Surface.KNIT
const HIDE := Cut.Surface.LEATHER
const METAL := Cut.Surface.METAL

# Continuous tapered panels. Keep both radii and the rear silhouette
# smooth between the seat and the knee, with the gather at the boot.
static func trousers(s: Cut, leg: Node3D, fabric: Color, thigh: float) -> void:
	s.tailored(leg, Vector3(0,-thigh,0), [
		Vector4(-.265,.055,.060,.002), Vector4(-.222,.064,.068,.004),
		Vector4(-.207,.070,.074,.006), Vector4(-.196,.073,.076,.006),
		Vector4(-.180,.071,.073,.007), Vector4(-.160,.071,.074,.008),
		Vector4(-.136,.071,.074,.007), Vector4(-.114,.070,.073,.005),
		Vector4(-.091,.069,.072,.002), Vector4(-.071,.069,.071,.000),
		Vector4(-.053,.070,.071,-.002), Vector4(-.036,.071,.073,-.004),
		Vector4(-.026,.0715,.075,-.005), Vector4(-.017,.072,.078,-.007),
		Vector4(-.009,.0725,.080,-.008), Vector4(.000,.073,.081,-.009),
		Vector4(.009,.0735,.081,-.009), Vector4(.017,.074,.081,-.008),
		Vector4(.026,.0745,.080,-.007), Vector4(.036,.075,.079,-.005),
		Vector4(.053,.076,.079,-.004), Vector4(.071,.077,.079,-.003),
		Vector4(.091,.078,.080,-.002), Vector4(.114,.079,.081,-.001),
		Vector4(.139,.081,.083,.000), Vector4(.166,.083,.086,.001),
		Vector4(.194,.085,.089,.002), Vector4(.223,.087,.092,.003),
		Vector4(.252,.089,.095,.004), Vector4(.282,.091,.098,.005),
		Vector4(.320,.094,.101,.006), Vector4(.364,.096,.104,.007),
		Vector4(.420,.097,.105,.008), Vector4(.475,.096,.101,.008)
	], fabric, WOOL, .012, .98, 24)

static func laces(s: Cut, shin: Node3D, cord: Color) -> void:
	# Follow the narrowing leather shaft around the ankle.
	var rows := [Vector2(-.249,-.081),Vector2(-.274,-.082),Vector2(-.299,-.071),Vector2(-.324,-.067)]
	for i in rows.size():
		var row: Vector2 = rows[i]
		for side: float in [-1.0,1.0]:
			var eye := Vector3(side*.039, row.x, row.y+.011)
			s.taper(shin, eye+Vector3.BACK*.007, eye, .007, .006, cord.darkened(.3), 6)
			if i == 0: continue
			var prev: Vector2 = rows[i-1]
			var knot := Vector3(0, (row.x+prev.x)*.5, (row.y+prev.y)*.5-.004+side*.003)
			var end := Vector3(-eye.x, prev.x, prev.y+.011)
			s.strand(shin, [eye, knot, end], .0033, cord.lightened(.11))

static func hood(s: Cut, head: Node3D, coat: Color, who: String = "") -> void:
	# Cap rests inside the hood. The hood is lofted from the face out to the nape.
	s.tailored(head, Vector3.ZERO, [
		Vector4(0.134,0.095,0.108,0.002),Vector4(0.148,0.098,0.116,0.004),
		Vector4(0.176,0.092,0.111,0.008),Vector4(0.222,0.065,0.087,0.012),
		Vector4(0.242,0.015,0.026,0.012)], Color("#3b3027"),KNIT,0.04,0.96,26)
	var hood := Cut.joint(head,Vector3(0,0.102,0),"StormHood")
	hood.rotation.x = PI/2
	s.tailored(hood,Vector3.ZERO,[
		Vector4(-0.083,0.089,0.104,0.012),Vector4(-0.126,0.111,0.134,0.009),
		Vector4(-0.107,0.138,0.152,0.007),Vector4(-0.042,0.142,0.16,0.009),
		Vector4(0.02,0.145,0.168,0.012),Vector4(0.08,0.14,0.162,0.013),
		Vector4(0.121,0.123,0.151,0.022),Vector4(0.157,0.091,0.113,0.008),
		Vector4(0.178,0.046,0.063,0.01),Vector4(0.186,0.001,0.001,0.02)
	],coat,WOOL,0.05,0.95,32)
	s.tailored(hood,Vector3.ZERO,[
		Vector4(-0.108,0.077,0.096,0.01),Vector4(-0.137,0.095,0.12,0.01),
		Vector4(-0.135,0.121,0.145,0.005),Vector4(-0.109,0.14,0.154,0.008),
		Vector4(-0.092,0.134,0.148,0.009)],Color("#b39873"),WOOL,0.07,0.93,40)
	# Uneven guard hairs along the edge break the perfectly round silhouette.
	s.tailored(hood,Vector3.ZERO,[
		Vector4(0.006,0.052,0.087,0.006),Vector4(-0.071,0.071,0.095,0.009),
		Vector4(-0.109,0.075,0.095,0.01),Vector4(-0.121,0.089,0.111,0.01)],Color("#352c26"),WOOL,0.01,0.94,30)
	var rng:=RandomNumberGenerator.new()
	rng.seed=581 + who.hash()
	if s.prepared: return
	var trim := s._batch(head)
	# Two overlapping rows of soft guard hairs. A curved lock ends in a
	# fine tip so there are no hard cylinders around the silhouette.
	for i in 590:
		var angle := TAU*i/590
		var normal := Vector3(cos(angle),sin(angle),0)
		var tangent := Vector3(-sin(angle),cos(angle),0)
		var p := Vector3(normal.x*0.111,normal.y*0.132+0.091,-0.134)
		var clump := .5+.5*cos(17.*angle+2.*sin(angle*7.))
		var tip_tone := Color("#b8ac94") if who == "Mara" else Color("#cfb68c")
		var tone := Color("#453835").lerp(tip_tone,rng.randf_range(.12,.68)+.19*clump)
		var origin := p+normal*rng.randf_range(-0.018,0.017)
		var flow := (normal*.67+tangent*(.15+.44*clump)+Vector3.DOWN*.54)*rng.randf_range(.014,.030)
		var change := Vector3.FORWARD*rng.randf_range(0.006,0.014)
		_tuft(trim,[origin,origin+change+flow*0.41,origin+flow+change*0.71],
			[.0022,.0017,.00006],Vector3.FORWARD,tone)
		if i%2==0:
			var tip := origin+flow*1.32+change*1.25
			var whorl := origin+flow*.68+change*1.65+tangent*.002
			_tuft(trim,[origin,whorl,tip],[.00066,.00072,.00006],Vector3.FORWARD,tone.lightened(.18))

static func _tuft(batch: Cut.Batch, knots: PackedVector3Array, widths: Array[float], normal: Vector3, tone: Color) -> void:
	# A ribbon curves along each lock. The smooth ridge lights its raised centre.
	var offset := batch.vertices.size()
	for j in knots.size():
		var dir := knots[mini(knots.size()-1,j+1)]-knots[maxi(0,j-1)]
		var tangent := dir.cross(normal).normalized()
		for k:int in [-1,0,1]:
			var tint := tone.lightened(0.025) if k == 0 else tone.darkened(0.10)
			var at := knots[j]+(tangent*k+normal*(0.5 if k==0 else 0.0))*widths[j]
			batch.record(at,(normal+tangent*k*0.75).normalized(),tint,Cut.FINISH[WOOL])
		if j>0:
			for j2 in 2:
				var a := offset+3*(j-1)+j2
				batch.indices.append_array(PackedInt32Array([a,a+3,a+1,a+1,a+3,a+4]))

static func beard(s: Cut, head:Node3D, dark:=false) -> void:
	var salt := Color("#67554b") if dark else Color("#968975")
	var pepper := Color("#241e1c") if dark else Color("#51473f")
	var rng := RandomNumberGenerator.new()
	rng.seed=2147
	if s.prepared: return
	var batch := s._batch(head)
	for side: float in [-1,1]:
		for layer in 2:
			for i in 104:
				var u := (i+rng.randf())/104.0
				var x := sin(u*1.52)
				var depth := cos(u*1.52)
				var n := Vector3(side*x,0,-depth)
				var ridge := 0.012+0.038*smoothstep(0.12,0.81,u)+0.066*smoothstep(0.79,1,u)
				var a := Vector3(side*x*0.077,ridge+rng.randf_range(-0.005,0.004),-0.091*depth-0.014*x)
				var b := Vector3(side*x*0.082,0.038*u*u,-0.10*depth-0.014*x)
				var c := Vector3(side*x*0.070,-0.031+0.047*u*u,-0.112*depth-0.01*x)
				var d := c+Vector3(-side*0.008*x,rng.randf_range(-0.029,-0.01),-0.019*depth+0.004*x)
				b.x += rng.randf_range(-0.003,0.003)
				c.y += rng.randf_range(-0.006,0.004)
				d.x += rng.randf_range(-0.005,0.005)
				var shade:=pepper.lerp(salt,rng.randf_range(0.07,0.95))
				if layer==1:
					b += n*0.005
					c += n*0.006
					d += n*0.009
					c.x += rng.randf_range(-0.005,0.005)
					_tuft(batch,[a,b,c,d],[0.0006,0.0014,0.0019,0.0002],n,shade)
				else:
					_tuft(batch,[a,b,c,d],[0.003,0.005,0.005,0.0006],n,shade.darkened(0.14))
		for i in 42:
			var u := (i+rng.randf())/42.0
			var start:=Vector3(side*(0.001+0.020*u),0.042+rng.randf_range(-0.004,0.003),-0.098+u*0.003)
			var mid:=Vector3(side*(0.012+0.021*u),0.033+0.006*u,-0.108+0.014*u*u)
			var end:=Vector3(side*(0.015+0.030*u),0.030-0.019*u+rng.randf_range(-0.003,0.003),-0.106+0.014*u)
			_tuft(batch,[start,mid,end],[0.001,0.002,0.0002],Vector3(side*0.25,0,-1),pepper.lerp(salt,rng.randf_range(0.12,0.93)))

# Three locks follow a figure-eight cross section around a common centre.
# Rising and falling out of phase makes each lock cross the other two in turn.
static func _plait_axis(u:float, side:float) -> Vector3:
	# Round the scarf first, then fall vertically against the chest.
	var out := .073 + .057*smoothstep(-.01,.56,u) - .047*smoothstep(.53,1.06,u)
	var drop := .23*u + .119*pow(maxf(0.,u),2.85)
	var front := .035 - .201*smoothstep(0.,.86,u)
	return Vector3(side*out, .117-drop, front)

static func _plait_point(u:float, side:float, phase:float) -> Vector3:
	var theta := TAU*(u*2.36+1.08*u*u)+phase
	var width := .017-.007*u
	return _plait_axis(u,side)+Vector3(side*width*sin(theta),.002*cos(theta),.57*width*sin(2.*theta))

static func braids(s:Cut,head:Node3D,nut:Color) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=6841
	var locks := Cut.joint(head, Vector3.ZERO,"Plaits")
	if s.prepared: return
	var batch := s._batch(locks)
	s.oval(head,Vector3(0,.092,.055),Vector3(.18,.16,.131),nut,Vector3.ZERO,WOOL)
	for side:float in [-1.,1.]:
		var outward := Vector3(side*.75,0,-.65)
		# Hair sweeps behind the cheek into the nape, with loose temple strands.
		s.oval(head,Vector3(side*.074,.111,.026),Vector3(.049,.116,.152),nut,Vector3(.14,0,0),WOOL)
		for i in 82:
			var fraction := i/82.
			var a := Vector3(side*(.059+.026*sin(2.1*fraction)),.148,-.069+.105*fraction)
			var b := Vector3(side*(.075+.023*sin(2.2*fraction)),.104,-.065+.108*fraction)
			var c := Vector3(side*(.088+.009*sin(2.4*fraction)),.068,-.027+.067*fraction)
			var d := _plait_axis(rng.randf_range(.19,.32),side)
			if i<9: d = c+Vector3(side*.002,-.019,-.004)
			b.y += rng.randf_range(-.01,.006)
			c.z += rng.randf_range(-.006,.003)
			_tuft(batch,[a,b,c,d],[.0016,.0029,.0018,.00007],outward,nut.lightened(.048*rng.randf()))
		for strand in 3:
			var phase := TAU*strand/3.
			var tone := nut.lightened(.016*strand)
			var first := batch.vertices.size()
			const STEPS := 56
			const SIDES := 9
			for row in STEPS+1:
				var u := float(row)/STEPS
				var center := _plait_point(u,side,phase)
				var tangent := (_plait_point(u+.004,side,phase)-_plait_point(u-.004,side,phase)).normalized()
				var across := tangent.cross(Vector3.FORWARD).normalized()
				var back := across.cross(tangent)
				var radius := (.0132-.006*u)*(1.-.74*smoothstep(.934,1.,u))
				for k in SIDES:
					var a := TAU*k/SIDES
					var n := across*cos(a)+back*sin(a)
					var sheen := .04*(1.+sin(5.*a+u*19.))
					batch.record(center+n*radius,n,tone.lightened(sheen),Cut.FINISH[WOOL])
			Cut._ring_faces(batch,first,STEPS+1,SIDES)
			# Flyaways follow the completed lock without breaking its ring indices.
			for row in range(0,STEPS-4,3):
				var u := float(row)/STEPS
				var center := _plait_point(u,side,phase)
				var radius := .0132-.006*u
				var middle := _plait_point(u+.024,side,phase)
				var last := _plait_point(u+.052,side,phase)
				_tuft(batch,[center+outward*radius,middle+outward*radius*1.13,last+outward*radius*.88],
					[.0002,.00081,.00009],outward,tone.lightened(rng.randf_range(.04,.17)))
		var tip := _plait_axis(1.,side)
		s.taper(locks,_plait_axis(.939,side),tip,.017,.013,Color("#694333"),14)
		s.taper(locks,_plait_axis(.956,side),_plait_axis(.971,side),.0168,.0167,Color("#b08c59"),14)
		for i in 53:
			var a := TAU*i/53.
			var n := Vector3(cos(a),0,sin(a))
			var root := tip+n*.009
			var mid := tip+n*.014+Vector3(.002*side,-.016,-.004)
			var end := tip+n*.018+Vector3(-.004*side,rng.randf_range(-.048,-.023),.002)
			_tuft(batch,[root,mid,end],[.002,.0024,.00016],n,nut.lightened(.09*rng.randf()))

static func watch_cap(s:Cut, head:Node3D, scout:bool, has_beard:=true, color:=Color.TRANSPARENT, identity:="") -> void:
	var wool:=Color("#97462e") if scout else Color("#343537")
	if color.a > 0: wool=color
	var trim:=Color("#cc8e4b") if scout else Color("#675f56")
	var cap:=Cut.joint(head,Vector3(0,0.118,0.010),"WatchCap")
	cap.rotation.x=0.17
	cap.rotation.z=0.047*sin(float(identity.hash()%37))
	cap.scale=Vector3(1.016,1.0,1.058)
	s.tailored(cap,Vector3.ZERO,[
		Vector4(-0.008,0.089,0.113,0.001),Vector4(0.028,0.096,0.123,0.002),
		Vector4(0.071,0.099,0.119,0.004),Vector4(0.105,0.089,0.108,0.01),
		Vector4(0.123,0.066,0.087,0.021),Vector4(0.138,0.041,0.063,0.033),
		Vector4(0.144,0.001,0.001,0.043)],wool,KNIT,0.066,0.96,40)
	s.tailored(cap,Vector3.ZERO,[
		Vector4(0.003,0.087,0.105,0),Vector4(0.009,0.101,0.124,0),
		Vector4(0.047,0.105,0.125,0),Vector4(0.054,0.094,0.119,0)],wool.darkened(0.14),KNIT,0.028,0.92,32)
	s.tailored(cap,Vector3.ZERO,[
		Vector4(0.035,0.105,0.126,0),Vector4(0.041,0.106,0.127,0)],trim,KNIT,0.028,0.92,32)
	s.box(cap,Vector3(-0.044,0.02,-0.117),Vector3(0.03,0.039,0.007),Color("#926441"),Vector3(0,0.46,-0.04),HIDE)
	s.oval(cap,Vector3(-0.047,0.028,-0.121),Vector3(0.009,0.009,0.006),Color("#e3bd77"),Vector3.ZERO,METAL)
	if scout:
		if s.prepared:
			Cut.joint(head, Vector3.ZERO, "Plaits")
			return
		var pom := Vector3(0,.146,.045)
		s.oval(cap,pom,Vector3(.067,.064,.069),trim,Vector3.ZERO,KNIT)
		var tufted := s._batch(cap)
		for i in 142:
			var y := -1.+i/71.
			var radius := sqrt(1.-y*y)
			var direction := Vector3(cos(i*2.4)*radius,y,sin(i*2.4)*radius)
			var mid := pom+direction*.035
			var tip := pom+direction*(.041+.003*cos(i*4.1))
			_tuft(tufted,[pom+direction*.022,mid,tip],[.004,.003,.0002],Vector3.FORWARD,trim.darkened(.07+.07*cos(i*1.3)))
		braids(s,head,Color({"Tova":"392620","Edda":"271e20","Kari":"6a4128"}.get(identity,"30211d")))
	elif has_beard:
		beard(s,head,identity=="Oskar")
	else:
		var tone:=Color({"Liv":"946444","Nils":"47362d","Signe":"2b2224"}.get(identity,"392718"))
		temples(s,head,tone,identity!="Nils")

static func temples(s:Cut,head:Node3D,tone:Color,long_hair:bool) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=841
	if s.prepared: return
	var batch := s._batch(head)
	for side:float in [-1,1]:
		for i in 65:
			var u:=float(i)/65.0
			var root:=Vector3(side*(0.059+0.028*sin(1.50*u)),0.146,-0.078+0.112*u)
			var length:=rng.randf_range(0.041,0.085)
			if long_hair: length += 0.054 + 0.062*u
			var mid:=root+Vector3(side*0.009,-length*0.44,-0.012)
			var tail:=root+Vector3(side*rng.randf_range(-0.004,0.009),-length,0.006-0.022*sin(7*u))
			_tuft(batch,[root,mid,tail],[0.0031,0.0037,0.00021],Vector3(side*0.67,0,-0.83),tone.lightened(rng.randf_range(0.0,0.095)))

# Loft a continuous shell. The reinforced yoke is cut diagonally across the
# shoulders. Cloth gathers at the belt and inside the elbows, with the open
# sides relaxing into the straight grain of the canvas.
static func _panel(s:Cut, parent:Node3D, pattern:Array[Vector4], tint:Color, patch:Color,
		sides:int,side:float,forearm:bool,style:int,trim:Color) -> void:
	if s.prepared: return
	var batch := s._batch(parent)
	var start := batch.vertices.size()
	var torso := side == 0.
	var row_count := 0
	for section in range(pattern.size()-1):
		var a := pattern[section]
		var b := pattern[section+1]
		var steps := maxi(1, ceili((b.x-a.x)/(.018 if torso else .011)))
		for i in steps+int(section == pattern.size()-2):
			var u := float(i)/steps
			var p := a.lerp(b,u)
			var y := p.x
			for k in sides:
				var angle := TAU * k/sides
				var x := cos(angle)
				var z := sin(angle)
				var lateral := absf(x)
				var sag := .011*sin(2.*angle+y*8.)+.008*cos(angle*3.-y*14.)
				var height := y
				var wrinkle := 0.
				var seam := 0.
				var color := tint
				if torso:
					# The belt pulls the cloth into vertical creases, with a
					# reverse fold at the waist where the placket is held.
					var waist := 1.-smoothstep(.015,.19,absf(y-.16))
					var hem := 1.-smoothstep(-.12,.055,y)
					var gather := sin(14.*angle+cos(22.*y+angle*3.)*.61)
					wrinkle = (.0045*waist+.0026*hem)*gather+.0019*sin(angle*8.+y*9.)
					wrinkle += .0048*sin(59.*y+angle*3.+z*2.)*waist*lateral
					wrinkle += .004*sin(40.*y+x*4.7+z)*smoothstep(.22,.31,y)*(1.-smoothstep(.34,.5,y))
					wrinkle *= smoothstep(.02,.13,lateral)*(1.-smoothstep(.52,.61,y))
					height += sag*smoothstep(.1,.22,absf(.15-y))*smoothstep(-.123,.002,y)
					var cut := y+.052*lateral+.011*x
					var yoke := smoothstep(.452,.468,cut)
					color = tint.lerp(patch,yoke*.82)
					if style == Workwear.ANORAK or style == Workwear.MEDIC:
						var tape := 1.0-smoothstep(.011,.026,absf(cut-.444))
						color = color.lerp(trim,.81*tape)
					elif style == Workwear.FIELD:
						color = tint.lerp(trim,smoothstep(.418,.436,cut)*.86)
					elif style == Workwear.PEACOAT:
						color = tint.lerp(patch,.29*yoke)
					seam = 1.-smoothstep(.0,.014,absf(cut-.461))
					seam = maxf(seam,.86*(1.-smoothstep(.0,.11,absf(z-.27))))
				else:
					var bend := smoothstep(.12,.244,-y) if not forearm else 1.-smoothstep(.032,.19,absf(y))
					var cap := 1.-smoothstep(-.03,.08,y)
					var damp := cap*smoothstep(.001,.037,p.y)
					height += damp*(.007*cos(angle*2.-y*14.)-.011*side*x)
					var bias := 37.*y + x*2.1 + side*z*1.68
					var pinch := sin(1.99*bias+.9*cos(angle*3.+y*15.))
					wrinkle = .0031*sin(bias)+.0019*cos(6.*angle-15.*y)
					wrinkle += bend*(.0052*pinch-.0027*cos(angle*3.-46.*y))
					wrinkle *= damp
					var cut := y+.046*x*side+.008*z
					if not forearm:
						color = tint.lerp(patch,smoothstep(-.128,-.091,cut)*.84)
						if style in [Workwear.ANORAK,Workwear.MEDIC]:
							color = color.lerp(trim,(1.-smoothstep(.019,.028,absf(cut+.14)))*.81)
						elif style == Workwear.PEACOAT:
							color = tint.lerp(patch,.5*smoothstep(-.105,-.082,cut))
						seam = 1.-smoothstep(.0,.011,absf(cut+.11))
					else:
						if style == Workwear.APRON or style == Workwear.FIELD:
							color = tint.lerp(trim,smoothstep(.072,.086,-y))
						elif style == Workwear.PEACOAT:
							color = tint.lerp(patch, .82*smoothstep(.147,.164,-y))
					seam = maxf(seam,.79*(1.-smoothstep(.0,.19,absf(z-.38)))*damp)
				var rx := signf(x)*pow(absf(x),.9)
				var rz := signf(z)*pow(absf(z),.9)
				var loft := wrinkle-.0017*seam
				var point := Vector3(rx*(p.y+loft),height,p.w+rz*(p.z+loft))
				var shade := .13*seam + clampf(-wrinkle*15.,0.,.115)
				if torso:
					# The belt, shoulder straps and collar shade the folds below them.
					shade += .26*(1.-smoothstep(.0,.052,absf(y-.143)))
					shade += .22*smoothstep(.454,.535,y)
					shade += .16*(1.-smoothstep(-.19,-.09,y))
					shade += .13*smoothstep(.81,1.,lateral)
					shade += .15*(1.-smoothstep(.0,.22,lateral))*smoothstep(.78,.97,-z)
				else:
					shade += .14*smoothstep(.18,.24,-y)
					shade += .22*smoothstep(.38,.93,-side*x)
				var pigment := color.darkened(shade)
				batch.record(point, Vector3(x,0,z),pigment,Vector4(1,0,0,-.1-.9*seam))
			row_count+=1
	# Normals follow the compressed shell, including the sleeve head.
	for row in row_count:
		var below := maxi(0,row-1)
		var above := mini(row_count-1,row+1)
		for k in sides:
			var a := start+row*sides
			var around := batch.vertices[a+(k+1)%sides]-batch.vertices[a+(k+sides-1)%sides]
			var along := batch.vertices[start+above*sides+k]-batch.vertices[start+below*sides+k]
			batch.normals[a+k] = along.cross(around).normalized()
	Cut._ring_faces(batch,start,row_count,sides)

static func sleeve(s:Cut, arm:Node3D, elbow:Node3D, coat:Color,patch:Color,side:float,style:int,wool:Color) -> void:
	var trim := Workwear.shoulder(style,wool,patch)
	_panel(s,arm,[
		Vector4(-.339,.019,.022,-.002),Vector4(-.32,.056,.061,-.005),
		Vector4(-.288,.074,.079,-.004),Vector4(-.234,.079,.083,.002),
		Vector4(-.185,.077,.08,.002),Vector4(-.135,.088,.092,.004),
		Vector4(-.071,.092,.098,.008),Vector4(-.018,.098,.104,.008),
		Vector4(.012,.092,.098,.008),Vector4(.039,.078,.084,.008),
		Vector4(.058,.059,.068,.007),Vector4(.069,.038,.049,.009),
		Vector4(.074,.021,.026,.009),Vector4(.076,.001,.002,.009)
	],coat,patch,24,side,false,style,trim)
	_panel(s,elbow,[
		Vector4(-.25,.047,.048,.003),Vector4(-.224,.057,.06,.004),
		Vector4(-.197,.063,.064,.004),Vector4(-.143,.061,.068,.007),
		Vector4(-.096,.066,.074,.006),Vector4(-.043,.075,.078,.004),
		Vector4(-.01,.080,.084,.003),Vector4(.021,.074,.079,.002),
		Vector4(.048,.055,.063,.002),Vector4(.065,.033,.036,.002),
		Vector4(.071,.001,.001,.002)
	],coat,patch,22,side,true,style,trim)
	# Rolled canvas cuff, worn leather cinch and its snap.
	s.tailored(elbow,Vector3.ZERO,[
		Vector4(-.258,.054,.057,.003),Vector4(-.252,.062,.063,.003),
		Vector4(-.244,.063,.065,.003),Vector4(-.216,.061,.064,.003),
		Vector4(-.209,.058,.061,.003)],patch,WOOL,.023,.92,24)
	s.tailored(elbow,Vector3.ZERO,[
		Vector4(-.244,.064,.065,.003),Vector4(-.241,.065,.067,.003),
		Vector4(-.226,.064,.067,.003),Vector4(-.223,.063,.065,.003)],
		Color("#614835"),HIDE,.018,.92,24)
	s.oval(elbow,Vector3(.049*side,-.233,-.044),Vector3(.013,.014,.012),Color("#ac8654"),Vector3.ZERO,METAL)

static func parka(s:Cut, body:Node3D, role:String,coat:Color,patch:Color,wool:Color,style:int) -> void:
	var shoulder:=patch.lerp(coat,0.42)
	var band:=Color("#94744a") if role=="runner" else Color("#a49a7e")
	var start := -.149 if role=="wall" else -.201
	_panel(s,body,[
		Vector4(start,.239,.201,.004),Vector4(start+.018,.244,.207,.004),Vector4(start+.033,.249,.212,.004),
		Vector4(-.084,.236,.200,.008),Vector4(-.012,.229,.189,.008),
		Vector4(.067,.215,.17,.009),Vector4(.120,.202,.162,.010),
		Vector4(.15,.188,.15,.009),Vector4(.18,.188,.146,.009),
		Vector4(.203,.204,.160,.008),Vector4(.248,.209,.157,.008),
		Vector4(.324,.216,.16,.008),Vector4(.423,.232,.165,.010),
		Vector4(.528,.253,.165,.011),Vector4(.555,.248,.16,.009),
		Vector4(.585,.225,.141,.008),Vector4(.609,.175,.123,.006),
		Vector4(.622,.099,.086,.004)
	],coat,patch,48,0.,false,style,Workwear.shoulder(style,wool,patch))
	# The inner collar reaches the neck behind the knit. The lower turn
	# settles into the quilted chest instead of jutting past the shoulders.
	s.tailored(body,Vector3.ZERO,[
		Vector4(0.543,0.15,0.123,0.009),Vector4(0.595,0.121,0.107,0.009),
		Vector4(0.637,0.095,0.090,0.005),Vector4(0.662,0.079,0.076,0.006),
		Vector4(0.656,0.045,0.045,0.005)
	],wool.darkened(0.52),KNIT,0.032,0.97,32)
	var wrap:=Cut.joint(body,Vector3(0,0.571,-0.021),"Gaiter")
	wrap.rotation=Vector3(0.006,-0.15,0.088 if role=="wall" else -0.073)
	s.tailored(wrap,Vector3.ZERO,[
		Vector4(-0.044,0.129,0.142,-0.009),Vector4(-0.040,0.155,0.151,-0.012),
		Vector4(-0.032,0.163,0.158,-0.012),Vector4(-0.020,0.164,0.157,-0.008),
		Vector4(-0.009,0.158,0.153,-0.008),Vector4(0.006,0.150,0.146,-0.004),
		Vector4(0.015,0.139,0.139,-0.008),Vector4(0.027,0.128,0.130,-0.009),
		Vector4(0.033,0.101,0.098,0.0)
	],wool.darkened(0.31),KNIT,0.055,0.95,40)
	var roll:=Cut.joint(body,Vector3(0,0.607,-0.014),"ScarfRoll")
	roll.rotation=Vector3(-0.09,0.21,-wrap.rotation.z*1.18)
	s.tailored(roll,Vector3.ZERO,[
		Vector4(-0.041,0.122,0.112,-0.008),Vector4(-0.033,0.144,0.138,-0.008),
		Vector4(-0.021,0.153,0.143,-0.011),Vector4(-0.010,0.158,0.145,-0.01),
		Vector4(0.001,0.155,0.139,-0.009),Vector4(0.011,0.15,0.135,-0.009),
		Vector4(0.023,0.143,0.128,-0.008),Vector4(0.034,0.132,0.12,-0.006),
		Vector4(0.039,0.119,0.105,0.001),Vector4(0.041,0.108,0.094,0.002),
		Vector4(0.037,0.068,0.063,0.004)
	],wool.darkened(0.16),KNIT,0.056,0.97,40)
	if role=="runner":
		for side:float in [-1,1]:
			var x:=side*0.126
			var hide:=Color("#5c3c28")
			var strap:Array[Vector3]=[Vector3(x,0.259,-0.158),Vector3(x,0.433,-0.143),
				Vector3(x*1.17,0.551,-0.129),Vector3(x*1.19,0.608,-0.036),
				Vector3(x*1.18,0.609,0.078),Vector3(x,0.535,0.225)]
			for i in strap.size()-1:
				var dir:=strap[i+1]-strap[i]
				s.box(body, (strap[i]+strap[i+1])*0.5,Vector3(0.046,dir.length()+0.009,0.014),hide,
					Vector3(atan2(dir.z,dir.y),0,-dir.x/dir.length()),HIDE)
			for edge: float in [-.016,.016]:
				var line := Vector3(edge,0,-.009)
				s.strand(body,[strap[0]+line,strap[1]+line,strap[2]+line],.0018, Color("#947654"))
			s.box(body,Vector3(x,0.286,-0.168),Vector3(0.063,0.038,0.01),band,Vector3.ZERO,METAL)
			s.box(body,Vector3(x,0.285,-0.175),Vector3(0.039,0.025,0.01),hide,Vector3.ZERO,HIDE)
			s.strand(body,[Vector3(x,0.263,-0.158),Vector3(x,0.221,-0.145),Vector3(side*0.161,0.157,-0.108)],0.016,hide)
	elif role=="wall" and style == Workwear.DUFFLE:
		for side:float in [-1,1]:
			var pocket:=Cut.joint(body,Vector3(side*0.123,0.302,-0.126),"ChestPocketL" if side < 0 else "ChestPocketR")
			pocket.rotation.y = -side*0.42
			s.tailored(pocket,Vector3.ZERO,[
				Vector4(-0.068,0.048,0.018,0),Vector4(-0.056,0.062,0.026,-0.001),
				Vector4(0.051,0.063,0.026,0),Vector4(0.065,0.059,0.022,0)],coat.lightened(0.065),WOOL,0.026,0.58,20)
			s.box(pocket,Vector3(0,0.043,-0.024),Vector3(0.134,0.039,0.014),shoulder,Vector3(0,0,-side*0.055),WOOL)
			s.oval(pocket,Vector3(0,0.038,-0.032),Vector3(0.017,0.017,0.007),band,Vector3.ZERO,METAL)
	elif role=="traps":
		var shoulder_badge:=Cut.joint(body,Vector3(0.135,0.491,-0.14),"Patrol")
		shoulder_badge.rotation.y=-0.31
		for i in range(2):
			for side:float in [-1,1]:
				s.box(shoulder_badge,Vector3(side*0.013,i*0.014,0),Vector3(0.033,0.008,0.007),band,Vector3(0,0,-side*0.45),KNIT)
