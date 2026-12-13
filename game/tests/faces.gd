extends SceneTree
## Check baked geometry and expressions in the same crew used on the island.
const Crew := preload("res://characters/visuals/crew.gd")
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
	for id: String in Watch.VILLAGERS:
		for role: String in ["wall","runner"]:
			var actor := Crew.new()
			actor.identity = id
			actor.role = role
			root.add_child(actor)
			var mesh: ArrayMesh = actor._face.mesh
			var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var signature := hash(points.to_byte_array())
			var tint: Texture2D = actor._skin.get_shader_parameter("pigment")
			var shape: Texture2D = actor._skin.get_shader_parameter("relief")
			var pigment_data := hash(tint.get_image().get_data())
			var normal_data := hash(shape.get_image().get_data())
			if role == "wall":
				check(points.size()>4000 and signature not in people.values(), id + " has individual geometry")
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
			actor.free()
	check(people.size()==12, "All twelve winter villagers accounted for")
	quit(1 if failed else 0)
