extends RefCounted
## Work sites live in world coordinates so the market, trails, AI and the
## playable machines agree. Moving parts belong to a single night's scene.
const Batch := preload("res://outpost/architecture.gd").MeshBatch
const RAIL := Vector3(-19.93,0,-5.45)
const MILL := Vector3(-19.93,0,-11.15)
const SMOKER := Vector3(26.1,0,-8.45)
const PANS := [Vector3(1.8,0,23.8),Vector3(7.8,0,23.8)]
const VALVES := [Vector3(3.06,0,21.35),Vector3(6.54,0,21.35)]
const KILN := Vector3(4.8,0,26.25)
const LOAD := Vector3(-28.05,0.095,6.65)
const DROP := Vector3(-22.85,0.095,6.65)

static func build(w, site: Node3D, id: String) -> void:
	var batch := Batch.new(w._materials,w._mobile)
	match id:
		"pine": _sawmill(w,site,batch)
		"cove": _smokehouse(w,site,batch)
		"flats": _salt_works(w,site,batch)
		"wharf": _gantry(w,site,batch)
	batch.bake(site)

static func _post(w, site, batch, foot: Vector3, height: float, width := 0.18) -> void:
	var axis := foot+Vector3.UP*height*0.5
	batch.box(Transform3D.IDENTITY,axis,Vector3(width,height,width),"log")
	batch.box(Transform3D.IDENTITY,foot+Vector3.UP*0.19,Vector3(width+0.1,0.41,width+0.1),"iron")
	batch.box(Transform3D.IDENTITY,foot+Vector3.UP*height,Vector3(width+0.08,0.085,width+0.08),"snow")
	w._solid(site,axis,Vector3(width,height,width))

static func _sawmill(w, site, batch) -> void:
	preload("res://world/scenery/mill.gd").install(w,site,MILL)
	preload("res://world/scenery/sawmill.gd").install(w,site)
	for sign_x in [-1.0,1.0]:
		var side: Vector3 = Vector3.RIGHT*sign_x
		batch.box(Transform3D.IDENTITY,RAIL.lerp(MILL,0.5)+side*0.54+Vector3.UP*0.062,Vector3(0.08,0.075,7.28),"iron")
		for z in [-0.78,0.78]:
			var base: Vector3 = MILL+side*1.54+Vector3.BACK*z
			_post(w,site,batch,base,3.52,0.245)
			batch.beam(base+Vector3.UP*2.02,base+Vector3.UP*3.31-side,Vector2(0.14,0.14),"pale")
		batch.box(Transform3D.IDENTITY,MILL+side*1.54+Vector3.UP*3.4,Vector3(0.26,0.21,2.4),"dark")
	for i in 15:
		batch.box(Transform3D.IDENTITY,RAIL+Vector3(0,0.012,0.60-i*0.49),Vector3(1.49,0.074,0.175),"dark")
	for z in [-0.8,0.8]:
		batch.box(Transform3D.IDENTITY,MILL+Vector3(0,3.25,z),Vector3(3.7,0.225,0.17),"wood")
	for i in 16:
		var edge := MILL+Vector3(-1.93+i*0.256,3.59,0)
		batch.box(Transform3D.IDENTITY,edge,Vector3(0.25,0.105,2.3),"red_boards")
		batch.box(Transform3D.IDENTITY,edge+Vector3.UP*0.09,Vector3(0.26,0.095,2.25),"snow")
	w._lantern(site,MILL+Vector3(1.18,2.81,0.92))
	w._pennant(site,MILL+Vector3(-1.49,3.68,0.7),0.87)
	# Stagger the bark, end-grain, and snow caps along one flank.
	for i in 6:
		var pos := MILL+Vector3(-3.1+0.38*(i%3)+0.1*(i/3),0.19+(i/3)*0.352,1.0+0.19*sin(i))
		w._beam(site,pos-Vector3.BACK*1.68,pos+Vector3.BACK*1.68,0.19,"log")
		w._cylinder(site,pos+Vector3.BACK*1.69,0.165,0.165,0.024,"cut",11).rotation.x=PI*0.5
		if i>=3: w._sphere(site,pos+Vector3.UP*0.16,Vector3(0.36,0.17,3.26),"snow")
	w._solid(site,MILL+Vector3(-2.66,0.38,1.0),Vector3(1.1,0.76,3.3))

static func _smokehouse(w, site, batch) -> void:
	# The salt box sits under a cedar drying shelter, open toward the ice.
	preload("res://world/scenery/smoker.gd").install(w,site,SMOKER)
	var roof := SMOKER+Vector3(1.0,2.94,0)
	for x in [-0.58,2.58]:
		for z in [-1.71,1.71]:
			var foot: Vector3 = SMOKER+Vector3(x,0,z)
			_post(w,site,batch,foot,2.9)
			batch.beam(foot+Vector3.UP*1.8,foot+Vector3.UP*2.77-Vector3.BACK*signf(z)*0.84,Vector2(0.12,0.12),"cut")
		batch.box(Transform3D.IDENTITY,SMOKER+Vector3(x,2.75,0),Vector3(0.16,0.18,3.89),"dark")
	for i in 10:
		batch.box(Transform3D.IDENTITY,SMOKER+Vector3(2.57,0.13+i*0.222,0),Vector3(0.105,0.216,3.37),"blue_boards")
	w._solid(site,SMOKER+Vector3(2.57,1.1,0),Vector3(0.105,2.2,3.37))
	for sign_z in [-1.0,1.0]:
		var frame := Transform3D(Basis(Vector3.RIGHT,sign_z*0.4),roof)
		for i in 14:
			var pos := Vector3(-1.95+i*0.30,0.38,sign_z*1.12)
			batch.box(frame,pos,Vector3(0.294,0.11,2.29),"blue_boards")
			batch.box(frame,pos+Vector3.UP*0.092,Vector3(0.305,0.11,2.25),"snow")
	batch.box(Transform3D.IDENTITY,roof+Vector3.UP*0.47,Vector3(4.26,0.16,0.23),"dark")
	batch.box(Transform3D.IDENTITY,SMOKER+Vector3(1.66,2.14,0),Vector3(0.08,0.08,3.25),"iron")
	var rack := preload("res://world/scenery/batch.gd").mount(site,w._materials,"DryingRack",preload("res://world/scenery/catch.gd").rack)
	rack.position = SMOKER
	w._lantern(site,SMOKER+Vector3(-0.56,2.13,1.48))
	w._crate(site,SMOKER+Vector3.RIGHT*0.42,0.93)
	w._crate(site,SMOKER+Vector3(0.38,0,-0.85),0.69)

# A boot climbs the stone edge and lands on the inset bed. The
# bevels keep a grounded capsule from snagging on either vertical face.
static func _pan_bed() -> ConcavePolygonShape3D:
	var triangles := PackedVector3Array()
	var last := PackedVector3Array()
	for band: Vector2 in [Vector2(.44,-.035),Vector2(.03,.284),Vector2(-.14,.284),Vector2(-.48,.084)]:
		var x := 1.22+band.x
		var z := 2.425+band.x
		var y := band.y
		var rim := PackedVector3Array([Vector3(-x,y,-z),Vector3(x,y,-z),Vector3(x,y,z),Vector3(-x,y,z)])
		if not last.is_empty():
			for i in 4:
				var j := (i+1)%4
				triangles.append_array([last[i],last[j],rim[j],last[i],rim[j],rim[i]])
		last=rim
	triangles.append_array([last[0],last[1],last[2],last[0],last[2],last[3]])
	var surface := ConcavePolygonShape3D.new()
	surface.set_faces(triangles)
	return surface


static func _salt_works(w,site,batch) -> void:
	preload("res://world/scenery/brine.gd").install(w,site,PANS,KILN)
	preload("res://world/scenery/spillway.gd").install(w,site)
	var surface := _pan_bed()
	for pan: Vector3 in PANS:
		# Raised masonry edges and an inset crust keep working brine distinct
		# from the flat snow, even in a whiteout.
		for side in [-1.0,1.0]:
			var kerb: Vector3 = pan+Vector3(1.15*side,0.132,0)
			var sill: Vector3 = pan+Vector3(0,0.132,2.35*side)
			batch.box(Transform3D.IDENTITY,kerb,Vector3(0.18,0.31,4.82),"blue_stone")
			batch.box(Transform3D.IDENTITY,sill,Vector3(2.22,0.31,0.15),"stone")
			for j in 6:
				batch.box(Transform3D.IDENTITY,kerb+Vector3(0,0.169,-2.02+j*0.81),Vector3(0.213,0.055,0.781),"snow")
		var bed := StaticBody3D.new()
		bed.collision_layer = preload("res://world/footing.gd").STEP
		bed.collision_mask = 0
		bed.set_meta("footing","ice")
		bed.position = pan
		var collider := CollisionShape3D.new()
		collider.shape = surface
		bed.add_child(collider)
		site.add_child(bed)
		batch.box(Transform3D.IDENTITY,pan+Vector3.UP*0.045,Vector3(2.18,0.078,4.67),"rime")
	# Slatted evaporator and wide chimney framed by a pair of tapered stacks.
	for i in 2:
		var chimney := KILN+Vector3(-0.59+i*1.18,0,1.12)
		w._cylinder(site,chimney+Vector3.UP*1.78,0.384,0.615,3.68,"stone",9)
		w._solid(site,chimney+Vector3.UP*1.76,Vector3(0.926,3.64,0.926))
		for y in [2.96,3.52,3.69]:
			w._cylinder(site,chimney+Vector3.UP*y,0.44,0.44,0.13,"iron",9)
		batch.box(Transform3D.IDENTITY,KILN+Vector3(-0.61+i*1.22,0.63,0.57),Vector3(0.32,1.38,0.94),"stone")
	w._lantern(site,KILN+Vector3(0.76,1.58,0.37))
	for i in 7:
		batch.box(Transform3D.IDENTITY,KILN+Vector3(0,1.3,0.08+i*0.16),Vector3(1.77,0.12,0.135),"iron")

static func _gantry(w,site,batch) -> void:
	preload("res://world/scenery/shipping.gd").alongside(site,w._materials)
	preload("res://world/scenery/gangway.gd").install(w,site)
	# A flush, walkable board deck. Keep the inshore lane open to the yard.
	var center := LOAD.lerp(DROP,0.5)
	for i in 36:
		var plank := center+Vector3(-4.375+i*0.25,-0.059,0)
		batch.box(Transform3D.IDENTITY,plank,Vector3(0.244,0.112,5.15+0.06*sin(i)),"wood" if i%4 else "pale")
		for z in [-2.27,2.27]:
			batch.box(Transform3D.IDENTITY,plank+Vector3(0,0.057,z),Vector3(0.046,0.009,0.044),"iron")
	var deck: StaticBody3D = w._solid(site,center-Vector3.UP*0.092,Vector3(9,0.18,5.16))
	deck.set_meta("footing","boards")
	# The shelving bank falls away around the hoist. Bridge the deck lip so
	# a slow approach reaches the controls without snagging on the planks.
	for edge in [-1,1]:
		var basis := Basis(Vector3.RIGHT, 0.18*edge)
		var frame := Transform3D(basis,center+Vector3(0,-0.149,3.083*edge))
		var apron: StaticBody3D = w._solid(site,frame.origin,Vector3(8.99,0.10,1.10))
		apron.basis = basis
		apron.set_meta("footing","boards")
		for i in 30:
			var slat := Vector3((i-14.5)*0.3,0,0)
			batch.box(frame,slat,Vector3(0.294,0.1,1.10),"wood" if i%4 else "pale")
			batch.box(frame,slat+Vector3(0,0.05,0.38*edge),Vector3(0.043,0.013,0.04),"iron")
	for x in [-3.66,3.66]:
		for z in [-1.48,1.48]:
			var foot: Vector3 = center+Vector3(x,-0.26,z)
			_post(w,site,batch,foot,4.82,0.236)
			batch.beam(foot+Vector3.UP*2.94,foot+Vector3.UP*4.49-Vector3.BACK*signf(z)*1.26,Vector2(0.175,0.21),"wood")
			batch.beam(foot+Vector3.UP*3.17,foot+Vector3.UP*4.45-Vector3.RIGHT*signf(x)*1.44,Vector2(0.12,0.15),"pale")
		var top: Vector3 = center+Vector3(x,4.15,0)
		batch.box(Transform3D.IDENTITY,top,Vector3(0.24,0.27,3.66),"dark")
		w._lantern(site,top+Vector3.DOWN*0.5)
		w._pennant(site,top+Vector3(0,0.33,-1.48),1.1)
	batch.box(Transform3D.IDENTITY,center+Vector3.UP*4.41,Vector3(8.93,0.24,0.256),"iron")
	batch.box(Transform3D.IDENTITY,center+Vector3.UP*4.59,Vector3(8.83,0.122,0.269),"snow")
	for end in [LOAD,DROP]:
		for z in [-0.71,0.71]:
			batch.box(Transform3D.IDENTITY,end+Vector3.BACK*z,Vector3(1.48,0.05,0.07),"cloth")
	w._crate(site,center+Vector3(-1.59,0,-2.914),0.74)
	w._crate(site,center+Vector3(1.21,0,-2.04),0.8)
