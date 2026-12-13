extends Node3D
## Soundings, storm granite and the former north light station. The rendered faces are the rock colliders.
const Sculpt := preload("res://characters/visuals/mesh.gd")
const Forest := preload("res://outpost/landscape.gd")
const SEA := -2.06
const OCHRE := Color("#b38d43")
const IRON := Color("#3f4948")
const RED := Color("#a64636")
const IVORY := Color("#d4d4c7")
var _stone:=ShaderMaterial.new()
var _normals:Dictionary[Vector3,Vector3]={}
var _reference:=Vector3(0,-1,0)
var _trees:Array[Transform3D]=[]
var _rng:=RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed=3721
	_stone.shader=preload("res://story/pilot/granite.gdshader")
	_stone.set_shader_parameter("granite",preload("res://assets/textures/masonry.jpg"))
	_stone.set_shader_parameter("powder",preload("res://assets/textures/snow.jpg"))
	var s:=Sculpt.new()
	var sites:=[
		[Vector2(-48,74),Vector3(4.1,1.35,3.2),0],
		[Vector2(-64,82),Vector3(7.6,3.77,4.2),4],
		[Vector2(-93,128),Vector3(4.5,1.77,3.5),0],
		[Vector2(-151,124),Vector3(3.7,1.36,2.2),0],
		[Vector2(-139,167),Vector3(12.5,4.25,6.8),4],
		[Vector2(-105,180),Vector3(13.5,6.83,7.8),9],
		[Vector2(-180,135),Vector3(12.8,6.7,9.4),7],
		[Vector2(-189,72),Vector3(16,7.5,11),9],
		[Vector2(-84,53),Vector3(8.9,3.6,3.5),3],
		[Vector2(-109,78),Vector3(4.1,1.75,2.5),0],
		[Vector2(-110,64),Vector3(5.6,2.0,2.8),0],
		[Vector2(-163,89),Vector3(3.6,1.18,2.4),0]]
	for i in sites.size():
		var a:Array=sites[i]
		_outcrop(s,a[0],a[1],a[2],i)
	for mark in [[Vector2(-48,74),1.24],[Vector2(-93,128),1.63],[Vector2(-151,124),1.31],[Vector2(-109,78),1.65]]:
		var marker:=Sculpt.joint(self,Vector3(mark[0].x,SEA+float(mark[1]),mark[0].y),"ShoalDaymark")
		s.taper(marker,Vector3.DOWN*.23,Vector3.UP*1.90,.072,.052,IRON)
		s.taper(marker,Vector3.UP*.72,Vector3.UP*1.35,.079,.070,OCHRE)
		s.taper(marker,Vector3.UP*1.49,Vector3.UP*1.86,.22,.012,IRON,5)
		s.taper(marker,Vector3.UP*1.87,Vector3.UP*2.21,.22,.012,IRON,5)
	_station(s)
	s.bake()
	if not _trees.is_empty():
		var forest:=MultiMesh.new()
		forest.transform_format=MultiMesh.TRANSFORM_3D
		forest.mesh=Forest.pine(751,3)
		forest.instance_count=_trees.size()
		for i in _trees.size(): forest.set_instance_transform(i,_trees[i])
		var pines:=MultiMeshInstance3D.new()
		pines.multimesh=forest
		add_child(pines)

func _outcrop(s:Sculpt,centre:Vector2,size:Vector3,count:int,site:int) -> void:
	var base:=Vector3(centre.x,SEA,centre.y)
	var node:=Sculpt.joint(self,base,"Granite%02d"%site)
	var rocks:=SurfaceTool.new()
	var snow:=SurfaceTool.new()
	rocks.begin(Mesh.PRIMITIVE_TRIANGLES)
	snow.begin(Mesh.PRIMITIVE_TRIANGLES)
	rocks.set_material(_stone)
	snow.set_material(_stone)
	var faces:=PackedVector3Array()
	var loops:Array[PackedVector3Array]=[]
	var n:=35
	var phase:=_rng.randf_range(0,TAU)
	var outline:=PackedFloat32Array()
	var ridge:=PackedFloat32Array()
	for i in n:
		var theta:=TAU*float(i)/n
		outline.append(1.0+.095*sin(theta*3.0+phase)+.061*cos(theta*5.0-phase)+_rng.randf_range(-.066,.066))
		ridge.append(.14*sin(theta*2.0+phase)+.087*cos(theta*3.0-phase)+_rng.randf_range(-.068,.068))
	for k in 5:
		var ring:=PackedVector3Array()
		for i in n:
			var a:=TAU*float(i)/n
			var f:float=[1.10,1.0,.86,.61,.26][k]
			if k>1: f+=.076*sin(3.0*a+phase+k*.63)+.035*cos(7.0*a-k)
			var h:float=[-.65,.035,size.y*.34,size.y*.66,size.y*.96][k]
			var shift:=Vector2(.23,-.09)*size.x*(1.0-f)
			var xyz:=Vector3(cos(a)*outline[i]*f*size.x+shift.x,h+ridge[i]*minf(k*.6,1.4)*size.y,sin(a)*outline[i]*f*size.z+shift.y)
			ring.append(xyz)
		loops.append(ring)
	_normals.clear()
	_reference=Vector3(0,-1,0)
	for k in loops.size():
		for i in n:
			var tangent:=loops[k][(i+1)%n]-loops[k][(i+n-1)%n]
			var gradient:=loops[mini(k+1,4)][i]-loops[maxi(k-1,0)][i]
			var softened:=gradient.cross(tangent).normalized()
			if softened.dot(loops[k][i]-_reference)<0: softened=-softened
			_normals[loops[k][i]]=softened
	for k in loops.size()-1:
		for i in n:
			var j:=(i+1)%n
			var a:=loops[k][i]
			var b:=loops[k][j]
			var c:=loops[k+1][j]
			var d:=loops[k+1][i]
			var frost:=k==3 or (k==2 and (i+site)%5!=0)
			var surface:=snow if frost else rocks
			var tint:=Color("#d6dde0") if frost else Color("#b0b0ad") if k>=1 else Color("#656f70")
			_face(surface,faces,a,b,c,tint)
			_face(surface,faces,a,c,d,tint)
	for i in n:
		_face(snow,faces,loops[4][i],loops[4][(i+1)%n],Vector3(0,size.y*1.025,0),Color("#dae0e2"))
	# Loose glacial blocks overlap the foot of each bluff and break the tide line into coves.
	for i in range(0,n,4):
		var v:=loops[1][i]
		var spread:=clampf(size.x*.15,.60,1.70)*_rng.randf_range(.74,1.17)
		var center:=Vector3(v.x*.97,.16,v.z*.96)
		_reference=center-Vector3.UP*.33
		var rings:Array[PackedVector3Array]=[]
		var count_verts:=9
		for k in 3:
			var ring:=PackedVector3Array()
			for j in count_verts:
				var a:=TAU*j/count_verts+phase
				var scale_r:float=[.88,1.0,.58][k]
				var rr:=spread*scale_r*(1.0+.15*sin(a*3.0+i))
				ring.append(center+Vector3(rr*cos(a),[-.37,.13,.53][k]*spread+.10*sin(a*2.0)*k,rr*sin(a)*.77))
			rings.append(ring)
		for k in 2:
			for j in count_verts:
				var e:=(j+1)%count_verts
				_face(rocks,faces,rings[k][j],rings[k][e],rings[k+1][j],Color.WHITE)
				_face(rocks,faces,rings[k+1][j],rings[k][e],rings[k+1][e],Color.WHITE)
		for j in count_verts:
			_face(rocks,faces,rings[2][j],rings[2][(j+1)%count_verts],center+Vector3(.11*spread,.66*spread,-.1),Color.WHITE)
	for st in [rocks,snow]:
		var g:=MeshInstance3D.new()
		g.mesh=st.commit()
		node.add_child(g)
	var body:=StaticBody3D.new()
	body.collision_layer=1
	body.collision_mask=0
	var c:=CollisionShape3D.new()
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(faces)
	c.shape=shape
	body.add_child(c)
	node.add_child(body)
	for i in count:
		var angle:=_rng.randf_range(0,TAU)
		var r:=_rng.randf_range(.18,.61)
		var at:=Vector3(cos(angle)*r*size.x, (1.02-maxf(0,r-.25)*.85)*size.y-.20,sin(angle)*r*size.z)
		if site==4: at.x=-absf(at.x)-3
		var tree_height:=_rng.randf_range(2.4,5.3)
		var basis:=Basis(Vector3.UP,angle).scaled_local(Vector3(tree_height*.90,tree_height,tree_height*.90))
		_trees.append(Transform3D(basis,base+at))
		s.taper(node,at-Vector3.UP*.34,at+Vector3.UP*.27*tree_height,tree_height*.024,tree_height*.012,Color("#65594a"))

func _face(surface:SurfaceTool,faces:PackedVector3Array,a:Vector3,b:Vector3,c:Vector3,tint:Color) -> void:
	var normal:=(b-a).cross(c-a).normalized()
	var outward:=(a+b+c)/3-_reference
	if normal.dot(outward)<0: normal=-normal
	var tri:=[a,c,b] if (b-a).cross(c-a).dot(normal)>0 else [a,b,c]
	for pt:Vector3 in tri:
		surface.set_normal(normal.lerp(_normals.get(pt,normal),.78).normalized())
		surface.set_color(tint.srgb_to_linear())
		surface.set_uv(Vector2(pt.x*.29,pt.z*.29) if normal.y>.65 else Vector2((pt.x*.70+pt.z*.70)*.24,pt.y*.29))
		surface.add_vertex(pt)
		faces.append(pt)

func _station(s:Sculpt) -> void:
	var shack:=Sculpt.joint(self,Vector3(-138,SEA+4.30,166.7),"OuterWatch")
	shack.rotation.y=-0.38
	var green:=Color("#53736c")
	s.box(shack,Vector3(0,.08,0),Vector3(3.0,.36,2.4),IRON)
	s.box(shack,Vector3(0,1.05,0),Vector3(2.70,1.92,2.14),green)
	for i in 12:
		s.box(shack,Vector3(0,.23+i*.155,-1.085),Vector3(2.76,.143,.060),green.lightened(float(i%3)*.032))
		for side:float in [-1,1]:
			s.box(shack,Vector3(side*1.36,.23+i*.155,0),Vector3(.060,.143,2.12),green.lightened(float(i%3)*.032))
	for side:float in [-1,1]:
		s.box(shack,Vector3(side*.74,2.12,0),Vector3(1.66,.123,2.54),IVORY,Vector3(0,0,-side*.36))
		s.box(shack,Vector3(side*1.31,1.01,-1.12),Vector3(.12,1.94,.10),IVORY)
	s.box(shack,Vector3(-.69,1.015,-1.13),Vector3(.65,1.62,.085),Color("#805e42"))
	s.box(shack,Vector3(.54,1.27,-1.135),Vector3(.91,.72,.099),IVORY)
	s.glow(shack,Vector3(.54,1.27,-1.201),Vector3(.73,.54,.025),Color("#e5bf82"))
	s.box(shack,Vector3(.54,1.27,-1.230),Vector3(.054,.63,.04),green)
	s.box(shack,Vector3(.54,1.27,-1.229),Vector3(.74,.045,.04),green)
	s.taper(shack,Vector3(1.05,1.87,.56),Vector3(1.05,3.03,.56),.11,.11,IRON,8)
	s.taper(shack,Vector3(1.05,3.02,.56),Vector3(1.05,3.09,.56),.16,.15,IRON)
	# The light keeper carried oil up this trestle from the narrow service berth.
	var quay:=Sculpt.joint(self,Vector3(-137.4,SEA,157.4),"LampLanding")
	quay.rotation.y=-.16
	for i in 19:
		var d:=float(i)*.48
		var height:=.64+maxf(0,d-2.1)*.47
		s.box(quay,Vector3(0,height,d),Vector3(1.06,.090,.45),Color("#84694e").lightened((i%3)*.028))
		if i%3!=0: continue
		for side:float in [-1,1]:
			var foot:=Vector3(.54*side,-.37,d)
			var tip:=Vector3(.54*side,height+.79,d)
			s.taper(quay,foot,tip,.060,.050,Color("#756454"),7)
			if i<18:
				var nd:=d+1.44
				s.taper(quay,tip,Vector3(.54*side,1.43+maxf(0,nd-2.1)*.47,nd),.027,.027,Color("#aaa48a"))
			if i==0:
				s.taper(quay,Vector3(.54*side,1.17,0),tip,.061,.057,IVORY)
	for i in 2:
		var pile:=StaticBody3D.new()
		pile.collision_layer=1
		pile.collision_mask=0
		var c:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=Vector3(.13,1.60,1.53)
		c.shape=shape
		pile.add_child(c)
		pile.position=Vector3(-.54+1.08*i,.30,.68)
		quay.add_child(pile)
	var post:=Sculpt.joint(shack,Vector3(2.50,-.55,-1.27),"LeadingLight")
	for i in 6:
		s.taper(post,Vector3.UP*float(i)*.79,Vector3.UP*float(i+1)*.79,.40-i*.028,.374-i*.028,RED if i%2==0 else IVORY,12)
	s.taper(post,Vector3.UP*4.74,Vector3.UP*4.82,.49,.47,IRON,12)
	s.glow(post,Vector3.UP*5.05,Vector3(.42,.51,.42),Color("#ffdea0"))
	for i in 6:
		var a:=TAU*i/6
		var p:=Vector3(.25*cos(a),4.77,.25*sin(a))
		s.taper(post,p,p+Vector3.UP*.55,.030,.027,IRON)
	s.taper(post,Vector3.UP*5.32,Vector3.UP*5.63,.43,.018,RED,12)
	var lantern:=OmniLight3D.new()
	lantern.position=Vector3.UP*5.08
	lantern.omni_range=8
	lantern.light_color=Color("#ffe6a3")
	lantern.light_energy=1.45
	post.add_child(lantern)
