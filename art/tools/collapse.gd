extends SceneTree
## Record timber striking the actual bridge approach and snow. The phone
## replays these rigid body tracks without simulating the pile every night.

const Winter := preload("res://outpost/winter.gd")
const Posts := preload("res://raids/night/posts.gd")
const HZ := 120
const DEBRIS := 1 << 19
var winter: Winter
var posts: Posts
var rng := RandomNumberGenerator.new()
var bodies: Array[RigidBody3D] = []
var offsets: Array[Transform3D] = []
var data := Resource.new()


func _initialize() -> void:
	Engine.physics_ticks_per_second = HZ
	build.call_deferred()


func build() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	rng.seed = 32168
	winter = Winter.new()
	root.add_child(winter)
	posts = Posts.new()
	winter.add_child(posts)
	posts.configure(winter)
	for body in posts._gate_bodies: body.collision_layer = 0
	posts._river_body.collision_layer = 0
	await physics_frame
	await simulate("gate",posts._gate_parts)
	await simulate("river",posts._slats + posts._crossrails)
	var args := OS.get_cmdline_user_args()
	var path := args[0] if not args.is_empty() else "res://raids/night/timber.res"
	var result := ResourceSaver.save(data,path,ResourceSaver.FLAG_COMPRESS)
	winter.queue_free()
	await process_frame
	quit(result)


func broken(piece: Node3D, index: int, east: bool) -> void:
	var size: Vector3
	var origin := Vector3.ZERO
	var axis := piece.transform
	if east:
		if index<9:
			size = Vector3(.296,1.10+cos(index*2.2)*.042,.172)
			origin = Vector3.UP*size.y*.5
		else:
			size = piece.get_node("Mesh").mesh.get_aabb().size
	else:
		if piece.mesh is SphereMesh:
			var bar := index - (index-12)%5
			bodies.append(bodies[bar])
			offsets.append(posts._gate_parts[bar].transform.affine_inverse()*axis)
			return
		size = piece.mesh.size
	var beam := size.x>size.y
	var impact := 1.-absf(axis.origin.x)*.21
	var body := RigidBody3D.new()
	body.collision_layer = DEBRIS
	body.collision_mask = DEBRIS | 1 | 4
	body.transform = axis.translated_local(origin)
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size - Vector3(.012,.008,.01)
	box.margin = .005
	collider.shape = box
	body.add_child(collider)
	body.mass = maxf(1.,size.x*size.y*size.z*380.)
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.bounce = .18
	body.physics_material_override.friction = .56
	body.angular_damp = .58
	body.linear_damp = .24
	body.linear_velocity = Vector3(rng.randf_range(-.31,.31),
			rng.randf_range(.04,.44),-rng.randf_range(2.04,3.04)*impact)
	body.angular_velocity = Vector3(-rng.randf_range(3.13,4.72)*impact,
			rng.randf_range(-.35,.35),rng.randf_range(-.23,.23))
	if beam:
		body.linear_velocity.z -= (.98 if east else 1.93) if axis.origin.z<0. else -.84
		body.angular_velocity.x = rng.randf_range(-6.,-3.)
	else:
		# The middle boards take the first shock. Those beside them
		# break loose as the rails pull the fasteners out.
		var shock := exp(-pow((axis.origin.x-.17)*1.82,2.))
		body.linear_velocity.z -= shock*2.52
		body.linear_velocity.x += .37*axis.origin.x
		body.linear_velocity.y += shock*rng.randf_range(.27,1.04)
		body.angular_velocity.y += rng.randf_range(-2.87,2.87)
		body.angular_velocity.z += rng.randf_range(-.99,.99)
	var frame := (piece.get_parent() as Node3D).global_basis.orthonormalized()
	body.linear_velocity = frame*body.linear_velocity
	body.angular_velocity = frame*body.angular_velocity
	piece.get_parent().add_child(body)
	bodies.append(body)
	offsets.append(Transform3D(Basis.IDENTITY,-origin))


func simulate(post: String,pieces: Array[Node3D]) -> void:
	bodies.clear()
	offsets.clear()
	for i in pieces.size():
		broken(pieces[i],i,post=="river")
	var track: Array[Transform3D] = []
	for frame in range(HZ*2+1):
		if frame % 4 == 0:
			for i in bodies.size():
				track.append(bodies[i].transform * offsets[i])
		if frame < HZ*2: await physics_frame
	data.set_meta(post,track)
	data.set_meta(post+"_floor",footing(pieces[0].get_parent()))
	for body in bodies:
		if not body.is_queued_for_deletion(): body.queue_free()
	await process_frame


# Sample the top of the settled pile. Bridge over the narrow seams between
# timbers and ease the edges back into the snow so a foot can roll across.
func footing(base: Node3D) -> ConcavePolygonShape3D:
	const GRID := 25
	const PITCH := .205
	const CELL := [1,-1,GRID,-GRID]
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = DEBRIS
	var space := base.get_world_3d().direct_space_state
	var points := PackedVector3Array()
	var level := -base.global_position.y
	for z in GRID:
		for x in GRID:
			var at := Vector3((x-12)*PITCH,level,(z-21)*PITCH)
			query.from = base.to_global(at+Vector3.UP*2.)
			query.to = base.to_global(at-Vector3.UP*.1)
			var hit := space.intersect_ray(query)
			at.y += maxf(-.025,hit.position.y-.008) if not hit.is_empty() else -.025
			points.append(at)
	for repeat in 2:
		var old := points.duplicate()
		for i in points.size():
			if i%GRID in [0,GRID-1] or i<GRID or i>=GRID*(GRID-1):
				points[i].y = level-.025
				continue
			var sum := old[i].y*4.
			for n: int in CELL: sum += old[i+n].y
			points[i].y = sum*.125
	for repeat in 4:
		for i in range(GRID,GRID*(GRID-1)):
			for n: int in CELL:
				points[i].y = minf(points[i].y,points[i+n].y+PITCH*.49)
	var faces := PackedVector3Array()
	for i in range(GRID*(GRID-1)):
		if (i+1)%GRID==0: continue
		var b := i+GRID
		if maxf(maxf(points[i].y,points[i+1].y),maxf(points[b].y,points[b+1].y))<=level: continue
		faces.append_array([points[i],points[i+1],points[b],points[i+1],points[b+1],points[b]])
	var floor_shape := ConcavePolygonShape3D.new()
	floor_shape.set_faces(faces)
	return floor_shape
