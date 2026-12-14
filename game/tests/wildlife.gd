extends SceneTree
## A planted forepaw should stay on the ground while the body travels over it.
const Actor := preload("res://characters/visuals/bear.gd")
var failures := 0
var animal := Actor.new()

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	if value:
		print("PASS ",label)
	else:
		printerr("FAILED ",label)
		failures += 1

func paw(index:=0) -> Vector3:
	return animal._skeleton.to_global(animal._skeleton.get_bone_global_pose(animal._legs[index].paw).origin)

func challenge(rate: int) -> void:
	animal.reset_pose()
	var dt := 1./rate
	for n in rate/5: animal._animate(dt)
	var rear := [paw(2),paw(3)]
	var drift := 0.
	var lifted := 0.
	var highest := 0.
	var set_down := false
	var count := ceili(rate*1.84)
	for n in count:
		var t := float(n+1)/count
		animal.set_pose("challenge",t)
		animal._animate(dt)
		for index in 2:
			drift = maxf(drift,paw(index+2).distance_to(rear[index]))
		lifted = maxf(lifted,minf(paw().y,paw(1).y))
		highest = maxf(highest,animal._skeleton.get_bone_global_pose(animal._head).origin.y)
		if t>.94 and animal._foot_load.x>.98 and animal._foot_load.y>.98: set_down = true
	check(drift<.003,"Hind paws support the rise at %d Hz with %.4f m drift" % [rate,drift])
	check(lifted>1.3 and highest>2.42 and set_down,"Both forelegs plant again before the charge at %d Hz" % rate)
	animal.reset_pose()


func follow_through(rate: int) -> void:
	animal.reset_pose()
	var dt := 1.0/rate
	animal.set_pose("windup")
	for frame in rate/2: animal._animate(dt)
	var lifted := paw().y
	var lowest := lifted
	for frame in ceili(rate*.41):
		animal.set_pose("attack", smoothstep(.02,.355,frame*dt))
		animal._animate(dt)
		if frame*dt < .2: lowest = minf(lowest,paw().y)
	check(lifted-lowest < .065, "The loaded paw stays up through release at %d Hz" % rate)
	var previous := paw().y
	var rise := 0.0
	animal.set_pose("idle")
	for frame in rate/3:
		animal._animate(dt)
		var current := paw().y
		rise = maxf(rise, current-previous)
		previous = current
	check(rise < .01 and previous < lifted-.3, "The paw settles without a second sweep at %d Hz" % rate)

func recoil() -> void:
	animal.scale = Vector3.ONE
	for side: int in [-1,1]:
		var foot := 0 if side > 0 else 1
		var low := 0.0
		for height: float in [.55,1.35]:
			animal.reset_pose()
			var support := paw(1-foot)
			animal.recoil_from(side,height,.5)
			for i in 4: animal._animate(1.0/60)
			var head := animal._skeleton.get_bone_global_pose(animal._head).origin
			check(head.x*side>.10 and paw(foot).y>support.y+.08 and paw(1-foot).distance_to(support)<.01,
				"Contact unloads one paw and braces the other on side %d" % side)
			if height<1.0: low = head.y
			else: check(head.y>low+.04, "A low impact compresses the shoulders more than a high one")

func turning() -> void:
	animal.scale = Vector3.ONE
	for turn: float in [-2.1,2.1]:
		animal.reset_pose()
		var planted := [false,false,false,false]
		var last: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
		var worst := 0.0
		var samples := 0
		for frame in 240:
			animal.rotation.y += turn / 60.0
			animal.position -= animal.basis.z * (3.3/60.0)
			animal.travel(3.3/60.0,1.0/60.0)
			animal._animate(1.0/60.0)
			var run := animal._rush * animal._pace
			for i in 4:
				var phase := animal._phase + (i%2)*lerpf(.5,.14,run)
				if i>=2: phase += lerpf(.19,.55,run)
				var contact := fposmod(phase,1.0) < lerpf(.52,.32,run)*.85 and frame>65
				var foot := paw(i)
				if contact and planted[i]:
					worst = maxf(worst,foot.distance_to(last[i]))
					samples += 1
				last[i] = foot
				planted[i] = contact
		check(samples>180 and worst<.012,"Paws stay on the curved path at %.1f radians/s, peak drift %.4f m" % [turn,worst])

func all_paws() -> void:
	animal.scale = Vector3.ONE
	for speed: float in [1.2, 3.0, 4.6, 5.6]:
		animal.reset_pose()
		animal.set_pose("walk" if speed < 4.0 else "charge")
		var last: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
		var planted := [false,false,false,false]
		var drift := [0.,0.,0.,0.]
		var clearance := INF
		var samples := [0,0,0,0]
		for frame in 300:
			animal.position.z -= speed/60.0
			animal.travel(speed/60.0,1.0/60.0)
			animal._animate(1.0/60.0)
			if frame>65:
				for side in 2:
					var fore := animal._skeleton.get_bone_global_pose(animal._legs[side].paw)
					var hind := animal._skeleton.get_bone_global_pose(animal._legs[side+2].paw)
					var pad := Vector3(0,-.061,-.118)
					var gap := (fore*pad - hind*pad)/Vector3(.289,.244,.421)
					clearance = minf(clearance,gap.length())
			for i in 4:
				var run := animal._rush * animal._pace
				var offset := (i%2)*lerpf(.5,.14,run)
				if i>=2: offset += lerpf(.19,.55,run)
				var phase := fposmod(animal._phase+offset,1.0)
				var stance := phase <= lerpf(.52,.32,run) and frame > 65
				var p := paw(i)
				if stance and planted[i]:
					samples[i] += 1
					drift[i] = maxf(drift[i],p.distance_to(last[i]))
				last[i] = p
				planted[i] = stance
		check(clearance>=1.0, "The hind paws pass inside the forepaws at %.1f m/s" % speed)
		check(samples.min()>32 and drift.max()<.003,"All four paws support the moving body at %.1f m/s, peak per-frame drift %.4f m" % [speed,drift.max()])

func rib_check(body:MeshInstance3D) -> void:
	var arrays:=body.mesh.surface_get_arrays(0)
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var count:=0
	var worst:=0.
	for i in rest.size():
		var p := rest[i]
		if absf(p.x)>.12 or p.y>.56 or p.z<.18 or p.z>.56: continue
		var mass:=0.0
		for j in 4:
			var joint := String(body.skin.get_bind_name(joints[i*4+j]))
			if joint.begins_with("Hind") or joint.begins_with("Fore"):
				mass += weights[i*4+j]
		count+=1
		worst=maxf(worst,mass)
	check(count>12 and worst<.12, "The belly stays on the ribs through a foreleg sweep")


func fall_check() -> void:
	var bear := preload("res://raids/night/pack/ursid.gd").new()
	root.add_child(bear)
	var fur := bear.pelt
	var sockets := fur._eyes.get_child(0) as MeshInstance3D
	check(sockets.mesh.get_surface_count()==1 and fur._eyes.get_child_count()==1,"Both eyes share one fitted surface")
	var lid := sockets.mesh.get_aabb()
	check(lid.size.z>.01 and lid.size.z<.035 and lid.end.z>-1.17,"The eye edges meet the brow behind the corneal bulge")
	fur.dress("old_red",1)
	check(fur._coat.get_shader_parameter("scars")==3.,"Old Red's markings follow the head material")
	fur.dress("grizzly",0)
	check(fur._coat.get_shader_parameter("scars")==0.,"A pooled grizzly has its own coat")
	var mesh: MeshInstance3D = fur._hide_mesh
	var arrays := mesh.mesh.surface_get_arrays(0)
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var unit := PackedInt32Array()
	var skin: Skin = mesh.skin
	for j in skin.get_bind_count():
		unit.append(fur._skeleton.find_bone(skin.get_bind_name(j)))
	var deep := 0.
	var gap := 0.
	for side: float in [-1,1]:
		bear.deploy(0,"grizzly","gate",0,Vector3.UP*.018,Vector3.FORWARD,0)
		bear.plant()
		fur.striking_paw = int(side>0)
		fur.set_pose("attack" if side>0 else "windup")
		for n in 14: fur._animate(1./60.)
		bear.hit(600,Vector3(side,1.,-3.),Vector3(0.,1.,-.53),true)
		bear._fall_velocity = Vector3.ZERO
		for n in 55:
			bear.settle(1./60.)
			if n not in [8,15,19,23,27,34,53]: continue
			var pose: Array[Transform3D] = []
			for j in unit.size():
				pose.append(mesh.global_transform*fur._skeleton.get_bone_global_pose(unit[j])*skin.get_bind_pose(j))
			var low := PackedFloat32Array([INF,INF,INF,INF,INF])
			for i in rest.size():
				var h := 0.
				for k in range(i*4,i*4+4):
					if weights[k]>0.: h += (pose[joints[k]]*rest[i]).y * weights[k]
				var source := rest[i]
				var part := 0
				if source.z<-.9: part = 1
				elif source.y<.45: part = 2 if source.z<0. else 3
				elif source.z>.38: part = 4
				low[part] = minf(low[part],h)
				deep = minf(deep,h)
			if n==53:
				for h in low: gap = maxf(gap,h)
		bear.reset()
	check(deep>-.034,"Neither side sinks into the snow during the roll (%.3f m)" % deep)
	check(gap<.059,"The chest, head, paws and haunches all settle on the snow (%.3f m)" % gap)
	bear.free()


func run() -> void:
	fall_check()
	root.add_child(animal)
	animal.set_process(false)
	animal.scale = Vector3.ONE*1.16
	for rate in [20,30,60]: challenge(rate)
	var mesh := animal.find_child("Grizzly",true,false) as MeshInstance3D
	var hair := animal.find_child("GuardHair",true,false) as MeshInstance3D
	check(mesh and hair and mesh.skin and hair.skin and animal._skeleton.get_bone_count()==20,"Textured grizzly imports with its coat, guard hairs and fitted rig")
	rib_check(mesh)
	var compact := mesh.get_meta("mobile_coat") as ArrayMesh
	check(compact and compact.surface_get_array_len(0) < mesh.mesh.surface_get_array_len(0) * 0.7, "Mobile skinning uses fewer vertices")
	if compact:
		var buffers := compact.surface_get_arrays(0)
		var box := compact.get_aabb()
		var full := mesh.mesh.get_aabb()
		check(box.position.distance_to(full.position)<.005 and box.end.distance_to(full.end)<.005, "The mobile coat retains its full silhouette bounds")
		check(buffers[Mesh.ARRAY_BONES].size()==4*buffers[Mesh.ARRAY_VERTEX].size() and buffers[Mesh.ARRAY_WEIGHTS].size()==buffers[Mesh.ARRAY_BONES].size(), "Every compact vertex retains four bone weights")
		mesh.mesh = compact
	animal._phase = .27
	animal._pace = 1.0
	animal.travel(.02,1.0/60)
	animal._animate(1.0/60)
	var planted := paw()
	for frame in 6:
		animal.position.z -= .02
		animal.travel(.02,1.0/60)
		animal._animate(1.0/60)
	check(paw().distance_to(planted)<.033,"Contact paw stays planted over twelve centimetres of travel")
	var stopped := animal._phase
	for frame in 12:
		animal.travel(0,1.0/60)
		animal._animate(1.0/60)
	check(animal._phase==stopped,"Blocked movement cannot advance the stride")
	animal.reset_pose()
	var shape := preload("res://raids/night/pack/shape.gd").new()
	shape.fit(animal._skeleton)
	var rest := paw()
	animal.set_pose("windup",1.0)
	for frame in 30:
		animal._animate(1.0/60)
	check(animal._gape>.38 and animal._ear_fold>.55,"A warning opens the jaw and lays the ears back")
	check(animal._skeleton.get_bone_parent(animal._jaw)==animal._head,"The jaw follows the head through the turn")
	var raised := paw()
	check(raised.y>rest.y+.24,"The threat display visibly lifts a forepaw")
	animal.set_pose("attack",1.0)
	for frame in 12:
		animal._animate(1.0/60)
	check(paw().z<raised.z-.38,"The raised forepaw sweeps forward on release")
	var touch := animal._skeleton.get_bone_global_pose(animal._legs[0].paw).origin + Vector3.LEFT*.5
	check(shape.entry(touch, Vector3.RIGHT, .6) < .5, "Contact follows the outstretched paw")
	animal.reset_pose()
	shape.dirty = true
	check(is_inf(shape.entry(touch, Vector3.RIGHT, .6)), "No phantom paw remains after the swipe")
	check(animal._gape==0 and animal._ear_fold==0,"A reused bear starts relaxed")
	animal.striking_paw=1
	var planted_left := paw()
	var resting_right := paw(1)
	animal.set_pose("windup",1.0)
	for frame in 30: animal._animate(1.0/60)
	check(paw(1).y>resting_right.y+.24 and paw().distance_to(planted_left)<.035,"The opposite shoulder can wind up without sliding its support paw")
	var start:=paw(1)
	for frame in 25:
		animal.set_pose("attack",smoothstep(.02,.355,float(frame)/60.0))
		animal._animate(1.0/60)
	check(paw(1).z<start.z-.38 and animal._swipe>.94,"The extended paw and the collision frame coincide")
	follow_through(30)
	follow_through(60)
	recoil()
	all_paws()
	turning()
	animal.queue_free()
	await process_frame
	quit(1 if failures else 0)
