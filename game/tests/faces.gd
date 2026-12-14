extends SceneTree
## Check baked geometry and expressions in the same crew used on the island.
const Crew := preload("res://characters/visuals/crew.gd")
const Workwear := preload("res://characters/visuals/workwear.gd")
const Watch := preload("res://outpost/winter_watch.gd")
var failed := false

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok: failed = true
	print(("PASS " if ok else "FAIL ") + label)

func run() -> void:
	var people := {}
	var pigments := {}
	var reliefs := {}
	var patterns := {}
	for id: String in Watch.VILLAGERS:
		for role: String in ["wall","runner"]:
			var actor := Crew.new()
			actor.identity = id
			actor.role = role
			root.add_child(actor)
			var pieces := 0
			for cloth in actor.find_children("Mesh","MeshInstance3D",true,false):
				if cloth.mesh: pieces += cloth.mesh.get_surface_count()
			check(pieces in range(10,16) and actor._body.get_node_or_null("Mesh") != null, id + " has sewn clothing on the moving frame")
			var cut := Workwear.pattern(id,role)
			if role == "wall": patterns[id] = cut
			else: check(patterns[id]==cut, id + " keeps the same coat pattern when reassigned")
			var mesh: ArrayMesh = actor._face.mesh
			var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var signature := hash(points.to_byte_array())
			var tint: Texture2D = actor._skin.get_shader_parameter("pigment")
			var shape: Texture2D = actor._skin.get_shader_parameter("relief")
			var pigment_data := hash(tint.get_image().get_data())
			var normal_data := hash(shape.get_image().get_data())
			if role == "wall":
				check(points.size()>4000 and signature not in people.values(), id + " has individual geometry")
				expression(id,mesh)
				people[id] = signature
				check(pigment_data not in pigments.values() and normal_data not in reliefs.values(), id + " has independent skin pigment and relief")
				pigments[id] = pigment_data
				reliefs[id] = normal_data
			else:
				check(people[id] == signature and pigments[id] == pigment_data and reliefs[id] == normal_data, id + " keeps the same face during job reassignment")
			actor.set_pose("alarm")
			for i in 24: actor._process(1.0/60)
			check(actor._eyes and actor._skin and actor._blink_index>=0 and actor._strain>0.7, id + " has working eyes and expression")
			check(actor._eyes.position == Vector3.ZERO and actor._cornea.get_shader_parameter("focus") != Vector2.ZERO, id + " looks around without displacing the eye mesh")
			if actor._hair and role == "wall":
				const Wear := preload("res://characters/visuals/winter_wear.gd")
				var tip := Wear._plait_axis(1.,1.)
				var drape: Basis = actor._hair.get_shader_parameter("drape")
				var pull: Vector3 = actor._hair.get_shader_parameter("plait_pull")
				var end: Vector3 = actor._head.basis.orthonormalized() * (drape * tip + pull)
				check(end.distance_to(tip)<.055 and end.z>-.222 and end.y<-.181,
					id+" keeps braid ends against the coat during a sudden turn")
				var before: Vector3 = actor._hang
				actor.set_motion(3.2)
				for i in 12: actor._process(1.0/60)
				check(before.distance_to(actor._hang)>.002, id+" has moving braid tips while running")
				actor.set_motion(0.)
			if role=="wall":
				actor.set_pose("idle")
				for i in 190: actor._process(1.0/60)
				actor._since_breath = 1.5
				actor._exhale = .63
				for i in 23: actor._process(1.0/60)
				var rest: float = actor._skin.get_shader_parameter("air")
				for i in 24: actor._process(1.0/60)
				var released: float = actor._skin.get_shader_parameter("air")
				check(rest<.06 and released>rest+.10, id + " breathes out with the mist")
			actor.free()
	check(people.size()==12, "All twelve winter villagers accounted for")
	for style in 6:
		check(style in patterns.values(), "The crew wears pattern %d" % style)
	reunion()
	quit(1 if failed else 0)

func reunion() -> void:
	var keeper := Node3D.new()
	root.add_child(keeper)
	keeper.add_to_group(&"island_defenders")
	var view := Camera3D.new()
	keeper.add_child(view)
	view.position = Vector3(0,1.67,-.08)
	view.make_current()
	for side in [-1.,1.]:
		var actor := Crew.new()
		actor.role = "traps"
		actor.identity = "Tova"
		keeper.position = Vector3(0,0,-6.)
		root.add_child(actor)
		actor.set_pose("injured")
		for i in 58: actor._process(1.0/60)
		keeper.position = Vector3(side*.74,0.,-1.11)
		actor.offer_wrist(true)
		actor._head.rotation = Vector3.ZERO
		for i in 4: actor._process(1.0/60)
		check(actor._focus.x * side > .13 and actor._focus.y > .05, "Her eyes find the keeper before she turns")
		for i in 65: actor._process(1.0/60)
		var target := actor._head.to_local(view.global_position) - Vector3(0,.104,-.069)
		var direction := Vector3(tan(actor._focus.x),tan(actor._focus.y),-1.)
		check(actor._notice>.94 and direction.angle_to(target)<.09, "She meets the keeper's eyes while offering her wrist")
		keeper.position.z = 2.
		actor.offer_wrist(false)
		for i in 80: actor._process(1.0/60)
		check(actor._notice < .01, "She lets go when the keeper steps away")
		actor.free()
	keeper.free()

func expression(id: String, mesh: ArrayMesh) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var mask: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	if mask.size()!=points.size():
		check(false, id + " has facial weights")
		return
	var seams := {}
	var split := 0.
	var upper := 0
	var lower := 0
	var shaded := 0
	for i in points.size():
		var w := mask[i]
		var point := points[i]
		if seams.has(point): split = maxf(split,absf(w.x-seams[point]))
		seams[point] = w.x
		if point.z<-.06 and w.y<.8: shaded += 1
		if absf(point.x)>.007 or absf(uv[i].y-.51)>.006: continue
		if uv[i].x>.901 and uv[i].x<.909 and w.x <.06: upper += 1
		if uv[i].x>.916 and uv[i].x<.924 and w.x >.94: lower += 1
	check(split<.001 and upper>=2 and lower>=2, id+" parts both lip loops without splitting UV seams")
	check(shaded>28, id+" has local shading in skin folds")
