extends Node3D
## The ferryman keeps the ship alongside until the last carrier is clear.
## The mooring loop, boarding ramp and deck are independent moving parts.
const Gang := preload("res://world/scenery/gangway.gd")
const Ship := preload("res://world/scenery/shipping.gd")
const Batch := preload("res://world/scenery/batch.gd")
const TOP := Vector3(0,.596,0)
const BOW := Vector3(2.07,1.888,2.95)
var ramp: MeshInstance3D
var latch: MeshInstance3D
var loop: MeshInstance3D
var boat: Ship
var _ropes: Node3D
var _water: ShaderMaterial
var _elapsed := 0.
var _drag := 1.
var _departing := false
var _horn := false
var _ramp_base: StaticBody3D
var _rails: Array[Node3D] = []
var _barrier: StaticBody3D
var _deck: Node3D
var _aisle := PhysicsShapeQueryParameters3D.new()


func build(site, conditions: String) -> void:
	var w = site.world
	_water = w._materials.ocean
	_drag = float({"storm":.71,"red":.8,"frost":.89,"thaw":1.18}.get(conditions,1.))
	latch = Batch.mount(self,w._materials,"RampLatch",Gang.lever)
	latch.position = Gang.CATCH + Gang.WHEEL
	loop = Batch.mount(self,w._materials,"SlipRope",Gang.loop)
	loop.position = Gang.POST+TOP
	ramp = Batch.mount(self,w._materials,"DockRamp",Gang.ramp)
	ramp.position = Gang.HINGE
	ramp.rotation.z = -1.414
	_ramp_base = w._solid(ramp,Vector3(-Gang.SPAN*.5,-.043,0),Vector3(Gang.SPAN+.11,.111,1.42))
	_ramp_base.set_meta("footing","boards")
	for s in [-1,1]:
		_rails.append(w._solid(ramp,Vector3(-Gang.SPAN*.5,.414,.666*s),Vector3(Gang.SPAN,.85,.085)))
	_barrier = w._solid(self,Gang.HINGE+Vector3.UP*.535,Vector3(.1,1.11,1.41))
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(7.21,2.52,3.8)
	_aisle.shape = bounds
	_aisle.collision_mask = 8
	_aisle.transform = Transform3D(Basis.IDENTITY,Gang.HINGE+Vector3(-3.59,.66,-.185))


func secure(site) -> void:
	if boat: return
	var berth := site.world.get_node_or_null("Settlements/wharf") as Node3D
	if not berth: return
	boat = berth.get_node("Coaster")
	_ropes = berth.get_node("MooringLines")
	_ropes.show()
	boat.voyage = 0.
	# Deck rails and the covered hatch leave a clear aisle to turn back.
	var deck := Node3D.new()
	add_child(deck)
	_deck = deck
	deck.name = "Foredeck"
	deck.global_transform = boat.global_transform
	var w = site.world
	var floor_body: StaticBody3D = w._solid(deck,Vector3(0,1.759,2.72),Vector3(4.76,.21,3.8))
	floor_body.set_meta("footing","boards")
	w._solid(deck,Vector3(-2.082,2.24,2.799),Vector3(.168,.87,3.4))
	for z in [1.051,4.271]:
		w._solid(deck,Vector3(0,2.346,z),Vector3(4.79,1.14,.176))
	w._solid(deck,Vector3(2.202,2.254,1.538),Vector3(.167,.799,1.044))
	w._solid(deck,Vector3(2.014,2.387,4.139),Vector3(.212,.842,.525))


func intruder() -> Vector3:
	var overlap := get_world_3d().direct_space_state.intersect_shape(_aisle,1)
	return Vector3.INF if overlap.is_empty() else overlap.front().collider.global_position


func open(amount: float) -> void:
	if _deck and boat: _deck.global_transform = boat.global_transform
	latch.rotation.z = -1.302*smoothstep(.04,.54,amount)
	var angle := atan2(Gang.HINGE.y-boat.to_global(BOW).y,Gang.SPAN) if boat else .11
	ramp.rotation.z = lerpf(-1.414,angle,smoothstep(.314,1.,amount))
	_barrier.collision_layer = 0 if amount>.993 else 1


func unhook(amount: float) -> void:
	var raise := smoothstep(.08,.845,amount)
	var slip := smoothstep(.83,1.,amount)
	loop.position = Gang.POST + TOP + Vector3(-.107*slip,.559*raise,.016*slip)
	loop.rotation.z = .083*raise+.13*slip


func hold(lowering: bool) -> Vector3:
	if lowering: return latch.global_transform * Gang.PIN
	return loop.global_transform * Vector3(.207,.124,.03)


func cast_off() -> void:
	_departing = true
	_ropes.hide()
	_barrier.collision_layer = 1
	_ramp_base.collision_layer = 0
	for rail in _rails: rail.collision_layer = 0


func sail(site,dt: float) -> bool:
	_elapsed += dt
	ramp.rotation.z = lerpf(.134,-1.414,smoothstep(.02,1.246,_elapsed))
	if loop.visible:
		loop.position += Vector3(-1.87,.661-8.73*_elapsed,.12)*dt
		loop.rotation.z += 2.67*dt
		loop.visible = _elapsed<.924
	if _elapsed<1.:
		if _deck and boat: _deck.global_transform = boat.global_transform
		return false
	if not _horn:
		_horn = true
		if _deck: _deck.queue_free()
		site.cue.call("ferry_horn",boat.position,-4.,.78)
		site.cue.call("skiff",boat.position,-7.,.791)
	boat.voyage = minf(13.5,(_elapsed-1.)*_drag)
	var vessel := Vector2(boat.position.x,boat.position.z)
	var bearing := Vector2(boat.basis.z.x,boat.basis.z.z).normalized()
	_water.set_shader_parameter("vessel",vessel-bearing*3.9)
	_water.set_shader_parameter("bow",bearing)
	_water.set_shader_parameter("headway",smoothstep(.0,1.9,boat.voyage))
	return boat.voyage>4.72


func _exit_tree() -> void:
	if is_instance_valid(boat):
		boat.voyage = 0.
		boat.position = Ship.BERTH
		boat.rotation.y = .058
	if is_instance_valid(_ropes): _ropes.show()
	if _departing and _water: _water.set_shader_parameter("headway",0.)
