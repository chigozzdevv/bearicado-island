extends RefCounted
## Build once on the same terrain as the village. Route replays need both the
## buildings and the collision volumes to retreat from the original trail.

const Architecture := preload("res://outpost/architecture.gd")
const Trails := preload("res://outpost/settlement.gd")
const Scenery := preload("res://outpost/mobile_scenery.gd")
static var _trail_material: ShaderMaterial
const Territories := preload("res://world/territories.gd")


static func show_sites(world, secured: Array[String], replay: String) -> void:
	var villages := world.get_node_or_null("Settlements") as Node3D
	if not villages:
		if secured.is_empty():
			return
		villages = world._branch(world, "Settlements")
	for id: String in secured:
		if villages.has_node(id):
			continue
		var site: Node3D = world._branch(villages, id)
		match id:
			Territories.RIVER: _timber_yard(world, site)
			Territories.RIDGE: _trappers(world, site)
			Territories.HARBOUR: _harbour(world, site)
			Territories.PASS: _ironworks(world, site)
			_: _frontier(world, site, id)
		if world._mobile: Scenery.fittings(site,world._materials,"fittings/"+id)
		for body: StaticBody3D in site.find_children("*", "StaticBody3D", true, false):
			body.set_meta("settled_layer", body.collision_layer)
	for site: Node3D in villages.get_children():
		var shared_trail := replay == Territories.RIDGE and site.name == Territories.HARBOUR
		var active := String(site.name) in secured and site.name != replay and not shared_trail
		if active == site.visible:
			continue
		site.visible = active
		for body: StaticBody3D in site.find_children("*", "StaticBody3D", true, false):
			body.set_deferred("collision_layer", body.get_meta("settled_layer") if active else 0)
	world.snow_shade.update(villages)


static func _trail(parent: Node3D, points: Array[Vector2]) -> void:
	var path := Trails.new()
	path._parent = parent
	path._paths.begin(Mesh.PRIMITIVE_TRIANGLES)
	path._path(points, 0.62, false)
	if not _trail_material:
		_trail_material = ShaderMaterial.new()
		_trail_material.shader = Shader.new()
		_trail_material.shader.code = Trails.TRACK_SHADER
		_trail_material.set_shader_parameter("snow_scan", Trails.SNOW_SCAN)
	path._finish(path._paths, "CartTrack", _trail_material, false)


static func _cabin(world, site: Node3D, title: String, at: Vector3, yaw: float, red: bool) -> void:
	var style := "Watchkeepers" if red else "NetMenders"
	var house := Architecture.cabin(site, style, at, yaw, "red_boards" if red else "blue_boards", 0.86, world._materials)
	house.name = title
	if not world._mobile:
		world._chimney_smoke(house, Vector3(0.90 if red else -1.05, 4.86 if red else 4.31, -0.66))
		# Spread the plume across its full lifetime before the map can see it.
		var plume := house.get_node("ChimneySmoke") as CPUParticles3D
		plume.preprocess = plume.lifetime
		plume.amount = 13
		plume.mesh.material.albedo_color.a = 0.28
		plume.mesh.size = Vector2(1.48,1.19)


static func _frontier(world, site: Node3D, id: String) -> void:
	preload("res://world/workshops.gd").build(world,site,id)
	match id:
		"pine": _trail(site,[Vector2(-13.3,-3.65),Vector2(-18.8,-3.26),Vector2(-19.93,-5.4)])
		"cove": _trail(site,[Vector2(23.5,1.6),Vector2(24.35,-4.8),Vector2(25.7,-8.45)])
		"flats": _trail(site,[Vector2(0,13),Vector2(2.8,17.7),Vector2(4.8,20),Vector2(4.8,26)])
		"wharf": _trail(site,[Vector2(-20,19.5),Vector2(-22.6,13.1),Vector2(-24.35,9.05)])


static func _timber_yard(world, site: Node3D) -> void:
	_cabin(world, site, "MillHouse", Vector3(26.0,-0.015,5.9), -2.38, true)
	_trail(site, [Vector2(22,2), Vector2(23.8,2.4), Vector2(24.7,4.45)])
	var lumber: Node3D = world._branch(site, "Sawhorses", Vector3(28.55,0.0,-0.32))
	var batch := Architecture.MeshBatch.new(world._materials,world._mobile)
	for x: float in [-0.86, 0.86]:
		for z: float in [-0.4,0.4]:
			batch.beam(Vector3(x,0,z), Vector3(x,0.87,-z*0.44), Vector2(0.09,0.12), "dark")
		batch.box(Transform3D.IDENTITY,Vector3(x,0.72,0),Vector3(0.17,0.12,0.74),"cut")
	for layer in 4:
		batch.box(Transform3D.IDENTITY, Vector3(0.046*sin(layer*4),0.82+layer*0.075,0),
			Vector3(2.62,0.068,0.54),"wood" if layer%2 else "pale")
	batch.box(Transform3D.IDENTITY, Vector3(-0.18,1.10,-0.06),Vector3(2.20,0.06,0.38),"snow")
	batch.bake(lumber)
	world._solid(lumber,Vector3(0,0.54,0),Vector3(2.58,1.08,0.71))


static func _trappers(world, site: Node3D) -> void:
	_cabin(world, site, "TrappersLodge", Vector3(-12.35,0,20.1), 2.30, false)
	_trail(site, [Vector2(-6,13.25), Vector2(-8.4,15), Vector2(-10.1,16.6), Vector2(-10.75,18.8)])
	var rack: Node3D = world._branch(site,"DryingRack",Vector3(-12.75,0.0,16.1))
	var batch := Architecture.MeshBatch.new(world._materials,world._mobile)
	for x: float in [-1.1,1.1]:
		batch.beam(Vector3(x,0,0),Vector3(x,2.18,0),Vector2(0.11,0.11),"wood")
		batch.beam(Vector3(x,1.35,0),Vector3(x*0.50,2.05,0),Vector2(0.075,0.08),"wood")
	batch.box(Transform3D.IDENTITY,Vector3(0,1.84,0),Vector3(2.45,0.1,0.1),"iron")
	batch.box(Transform3D.IDENTITY,Vector3(0,2.21,0),Vector3(2.66,0.12,0.86),"dark")
	batch.box(Transform3D.IDENTITY,Vector3(0,2.30,0),Vector3(2.61,0.092,0.82),"snow")
	for i in 6:
		var x := -0.82 + i*0.32
		var h := 0.49 + 0.09*sin(i*3.7)
		batch.beam(Vector3(x,1.82,0),Vector3(x,1.64,0),Vector2(0.025,0.025),"iron")
		world._sphere(rack,Vector3(x,1.66-h*0.5,0),Vector3(0.15,h,0.11),"red_boards").rotation.z = 0.13*sin(i)
	batch.bake(rack)
	world._solid(rack,Vector3(0,1.10,0),Vector3(2.27,2.2,0.36))


static func _harbour(world, site: Node3D) -> void:
	_cabin(world, site, "FreightOffice", Vector3(-19.9,-0.03,16.88), -0.33, true)
	_trail(site,[Vector2(-13.6,12.5),Vector2(-16.0,14.2),Vector2(-17.8,18.5),Vector2(-20.1,19.3),Vector2(-21.35,21.3)])
	# A timber derrick facing the existing OldJetty. The load line hangs from
	# the sheave and fans out to a crate sling.
	var yard: Node3D = world._branch(site, "JettyCrane", Vector3(-19.8,-0.035,21.55))
	yard.rotation.y = 0.42
	var beam := Architecture.MeshBatch.new(world._materials,world._mobile)
	for sign_x: float in [-1.0,1.0]:
		beam.beam(Vector3(sign_x*0.51,0,0),Vector3(0,2.63,0),Vector2(0.14,0.14),"log")
	beam.box(Transform3D.IDENTITY,Vector3(0,2.22,0),Vector3(0.23,4.55,0.23),"wood")
	beam.box(Transform3D.IDENTITY,Vector3(0,0.19,0),Vector3(1.27,0.45,0.91),"stone")
	beam.beam(Vector3(0.2,1.67,0),Vector3(-2.38,3.43,0),Vector2(0.17,0.18),"pale")
	beam.beam(Vector3(0,4.29,0),Vector3(-2.31,3.45,0),Vector2(0.045,0.045),"iron")
	beam.beam(Vector3(0,3.38,0),Vector3(-2.31,3.45,0),Vector2(0.085,0.085),"dark")
	beam.beam(Vector3(-2.31,3.45,0),Vector3(-2.31,1.48,0),Vector2(0.036,0.036),"iron")
	for x: float in [-0.34,0.34]:
		for z: float in [-0.34,0.34]:
			beam.beam(Vector3(-2.31,1.48,0),Vector3(-2.31+x,1.01,z),Vector2(0.035,0.035),"dark")
	beam.bake(yard)
	world._solid(yard,Vector3(0,1.52,0),Vector3(0.94,3.15,0.63))
	world._pennant(yard,Vector3(0,4.45,0),0.83)
	world._lantern(yard,Vector3(-0.16,2.50,0.21))
	world._crate(yard,Vector3(-2.31,0.29,0),0.72)
	for i in 3:
		world._crate(yard,Vector3(0.93+0.70*(i%2),0.63*(i/2),-0.31),0.61)


static func _ironworks(world, site: Node3D) -> void:
	_cabin(world, site, "Forge", Vector3(-11.70,-0.058,-19.35), 0.62, false)
	_trail(site, [Vector2(-4.40,-8.5), Vector2(-4.3,-11.9), Vector2(-6.55,-15.6),
		Vector2(-7.38,-17.25), Vector2(-9.33,-18.1)])
	var lift: Node3D = world._branch(site,"OreLift",Vector3(-7.29,0,-20.65))
	var batch := Architecture.MeshBatch.new(world._materials,world._mobile)
	for side: float in [-1.0,1.0]:
		var x := side*1.04
		batch.box(Transform3D.IDENTITY,Vector3(x,1.8,-0.4),Vector3(0.23,3.9,0.23),"dark")
		batch.beam(Vector3(x,0,1.39),Vector3(x,3.66,-0.40),Vector2(0.16,0.16),"log")
		batch.box(Transform3D.IDENTITY,Vector3(x,0.26,0.42),Vector3(0.49,0.59,2.26),"stone")
		world._solid(lift,Vector3(x,1.10,0.28),Vector3(0.44,2.34,2.03))
		batch.box(Transform3D.IDENTITY,Vector3(side*0.35,0.09,1.05),Vector3(0.072,0.08,4.77),"iron")
	for i in 12:
		batch.box(Transform3D.IDENTITY,Vector3(0,0.03,-1.13+0.4*i),Vector3(1.10,0.061,0.12),"dark")
	for height: float in [2.90,3.65]:
		batch.box(Transform3D.IDENTITY,Vector3(0,height,-0.4),Vector3(2.62,0.18,0.23),"wood")
	batch.box(Transform3D.IDENTITY,Vector3(0,3.89,-0.4),Vector3(2.9,0.20,1.67),"wood")
	batch.box(Transform3D.IDENTITY,Vector3(0,4.04,-0.4),Vector3(2.84,0.12,1.63),"snow")
	batch.beam(Vector3(0,3.65,-0.4),Vector3(0,1.43,1.49),Vector2(0.04,0.04),"iron")
	batch.box(Transform3D.IDENTITY,Vector3(0,0.57,1.49),Vector3(0.89,0.59,1.38),"iron")
	for y: float in [0.36,0.55,0.74]:
		batch.box(Transform3D.IDENTITY,Vector3(0,y,1.49),Vector3(0.93,0.16,1.41),"wood")
	for x: float in [-0.42,0.42]:
		batch.box(Transform3D.IDENTITY,Vector3(x,0.56,1.49),Vector3(0.072,0.61,1.45),"iron")
	batch.bake(lift)
	world._lantern(lift,Vector3(0.72,2.65,0.05))
	world._solid(lift,Vector3(0,0.54,1.49),Vector3(0.9,1.08,1.4))
	for side: float in [-1.0,1.0]:
		for z: float in [1.07,1.91]:
			world._cylinder(lift,Vector3(side*0.41,0.22,z),0.15,0.15,0.09,"iron",10).rotation.z = PI/2
		world._beam(lift,Vector3(0,1.43,1.49),Vector3(side*0.39,0.85,1.49),0.027,"iron")
	for n in 7:
		world._sphere(lift, Vector3(0.22*cos(n*3.2),0.84,1.0+n*0.16),Vector3(0.4,0.34,0.39),"rock")
