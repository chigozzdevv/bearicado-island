extends Node3D
## The two night obstacles sit in the openings of the existing winter palisade.

const Geometry := preload("res://world/geometry.gd")
const Sculpt := preload("res://characters/visuals/mesh.gd")
const GATE := Vector3(0, 0, 10.05)
const RIVER := Vector3(12.6, 0.10, 2.03)
const WIDTH := {"gate": 3.73, "river": 2.92}
const OAK := Color("#705342")
const CUT := Color("#b19268")
const IRON := Color("#3e484a")
const SNOW := Color("#d6dfdf")

var _winter: Node3D
var _hp := {"gate": -1, "river": -1}
var _gate_bodies: Dictionary = {}
var _gate_parts: Array[Node3D] = []
var _falls: Dictionary = {}
var _river: Node3D
var _river_body: StaticBody3D
var wicket: Node3D
var _intact: MeshInstance3D
var _slats: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _crossrails: Node3D
var _cracks := {}
var _bar := {}
var _markers_enabled := true
var _dust: CPUParticles3D
var _active := false
var maximum := {"gate": 100, "river": 100}

func configure(winter: Node3D) -> void:
	if _river != null:
		assert(_winter == winter, "Night posts belong to their original village.")
		for body: StaticBody3D in _gate_bodies:
			body.set_meta("night_post", "gate")
		for body in find_children("*", "StaticBody3D", true, false):
			body.collision_layer = 1
		_hp = {"gate": -1, "river": -1}
		_active = true
		show()
		sync({"gate": 100, "river": 100})
		return
	_winter = winter
	global_transform = winter.global_transform
	var gate := winter.get_node("GateFront") as Node3D
	for child in gate.get_children():
		if child is MeshInstance3D and child.mesh is PrimitiveMesh:
			_gate_parts.append(child)
		if child is StaticBody3D:
			_gate_bodies[child] = child.collision_layer
			child.set_meta("night_post", "gate")
	_cracks["gate"] = _make_gate_splits(gate)
	_river = Sculpt.joint(self, RIVER, "RiverBarricade")
	_river.rotation.y = PI / 2.0
	_make_river()
	_make_bar("gate", GATE + Vector3.UP * 3.73)
	_make_bar("river", RIVER + Vector3.UP * 2.37)
	_active = true
	sync({"gate": 100, "river": 100})

func position_for(post: String) -> Vector3:
	return to_global(RIVER if post == "river" else GATE)

func outward(post: String) -> Vector3:
	return global_basis * (Vector3.RIGHT if post == "river" else Vector3.BACK)

func hand_position(post: String, at: Vector3) -> Vector3:
	var offset := to_local(at) - (GATE if post=="gate" else RIVER)
	if _hp[post]<=0:
		# A collapsed panel lies outside the yard. Work at its surviving sill.
		return position_for(post)-outward(post)*0.07+Vector3.UP*0.32
	if post=="gate":
		var slat := clampi(roundi((offset.x+1.65)/0.366),3,6)
		return to_global(GATE+Vector3(-1.65+0.366*slat,1.13+0.035*(slat%2),0.0))
	var plank := 4
	var h := 1.08 + cos(plank*2.2)*0.042
	return _slats[plank].to_global(Vector3(0.043,h+0.026,0))

func closest(at: Vector3, max_distance := 2.4) -> String:
	var point := to_local(at)
	var nearest := ""
	var range_squared := max_distance * max_distance
	for post: String in WIDTH:
		var local := point - (RIVER if post == "river" else GATE)
		var along := local.z if post == "river" else local.x
		var depth := local.x if post == "river" else local.z
		var edge := maxf(0.0, absf(along) - float(WIDTH[post]) * 0.5)
		var distance := edge * edge + depth * depth
		if absf(local.y) <= 2.5 and distance < range_squared:
			nearest = post
			range_squared = distance
	return nearest

func can_restore(post: String) -> bool:
	if not _active or not _hp.has(post):
		return false
	if _hp[post] > 0:
		return true
	var shape := BoxShape3D.new()
	shape.size = Vector3(float(WIDTH[post]), 1.98, 0.48)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(Vector3.UP, PI / 2.0 if post == "river" else 0.0), position_for(post) + Vector3.UP * 0.97)
	query.collision_mask = 2 | 8
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _stop_fall(post: String) -> void:
	if _falls.has(post):
		_falls[post].kill()
		_falls.erase(post)

func _fall(parts: Array[Node3D], starts: Array[Transform3D], post: String) -> void:
	var tumble := create_tween().set_parallel(true)
	_falls[post] = tumble
	for index in parts.size():
		var piece := parts[index]
		var landed := piece.transform
		piece.transform = starts[index]
		tumble.tween_method(_tumble_piece.bind(piece, starts[index], landed, index), 0.0, 1.0, 0.48 + (index % 4) * 0.054)

func _tumble_piece(weight: float, piece: Node3D, start: Transform3D, rest: Transform3D, index: int) -> void:
	var drop := weight * weight
	piece.transform = start.interpolate_with(rest, drop)
	piece.position.y += sin(PI * weight) * (0.12 + (index % 3) * 0.11)
	piece.rotation.y += sin(PI * weight) * (0.35 - (index % 4) * 0.18)

func sync(health: Dictionary) -> void:
	if not _active:
		return
	for post: String in WIDTH:
		var hp := clampi(int(health.get(post, 100)), 0, int(maximum[post]))
		var old := int(_hp[post])
		if hp == old:
			continue
		_stop_fall(post)
		var pieces: Array[Node3D] = []
		var starts: Array[Transform3D] = []
		if hp == 0 and old > 0:
			if post == "gate":
				pieces.assign(_gate_parts)
			else:
				pieces.assign(_slats)
				pieces.append(_crossrails)
			for piece in pieces:
				starts.append(piece.transform)
		_hp[post] = hp
		if post == "gate":
			_winter.call("impact_gate", 1.0 - float(hp) / maximum[post])
			for body: StaticBody3D in _gate_bodies:
				body.collision_layer = int(_gate_bodies[body]) if hp > 0 else 0
		else:
			_river_damage(hp)
			if old > hp:
				_dust.restart()
				_dust.emitting = true
		if not starts.is_empty():
			_fall(pieces,starts,post)
		for index in _cracks[post].size():
			var crack: Node3D = _cracks[post][index]
			crack.visible = float(hp) / maximum[post] < 0.79 - index * 0.12 and (post == "river" or hp > 0)
		_update_marker(post)

func retire() -> void:
	if not _active:
		return
	_active = false
	_stop_fall("gate")
	_stop_fall("river")
	for crack: Node3D in _cracks["gate"]:
		if is_instance_valid(crack): crack.hide()
	if is_instance_valid(_winter):
		_winter.call("reset_gate")
	for body: StaticBody3D in _gate_bodies:
		if is_instance_valid(body):
			body.collision_layer = int(_gate_bodies[body])
			body.remove_meta("night_post")
	for body: Node in find_children("*", "StaticBody3D", true, false):
		body.collision_layer = 0
	hide()

func _exit_tree() -> void:
	retire()
	for crack: Node3D in _cracks.get("gate", []):
		if is_instance_valid(crack):
			crack.queue_free()

func _solid(parent: Node3D, where: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	var collision := CollisionShape3D.new()
	collision.shape = bounds
	body.add_child(collision)
	parent.add_child(body)
	body.position = where
	return body

# The wicket swings as one until the first impact. The individual boards
# retain their poses and collision anchor for repairs and breakage.
func _intact_wicket(grain: ShaderMaterial, cached: bool) -> void:
	var library := Geometry.library()
	if not cached:
		var pieces := {}
		for part: MeshInstance3D in _river.find_children("Mesh","MeshInstance3D",true,false):
			pieces[_river.get_path_to(part.get_parent())] = part.mesh
		library["bridge/slats"] = pieces
	if not library.has("bridge/wicket"):
		var craft := SurfaceTool.new()
		craft.begin(Mesh.PRIMITIVE_TRIANGLES)
		for piece: Node3D in _slats + [_crossrails]:
			craft.append_from(piece.get_node("Mesh").mesh,0,piece.transform)
		library["bridge/wicket"] = craft.commit()
	_intact = MeshInstance3D.new()
	_intact.name = "Whole"
	_intact.mesh = library["bridge/wicket"]
	_intact.material_override = grain
	wicket.add_child(_intact)

func _make_river() -> void:
	var compact: bool = _winter._mobile
	var craft := Sculpt.new(false,"bridge/slats" if compact else "")
	var frame := Sculpt.joint(_river, Vector3.ZERO, "WingRails")
	for side: float in [-1, 1]:
		for depth: float in [0.0, -0.93]:
			var x := side * (1.54 if depth == 0.0 else 1.60)
			craft.taper(frame, Vector3(x, -0.15, depth), Vector3(x, 1.67, depth), 0.13, 0.104, OAK)
			craft.taper(frame, Vector3(x, 1.65, depth), Vector3(x, 1.72, depth), 0.113, 0.095, SNOW)
			craft.box(frame,Vector3(x, 1.37, depth),Vector3(0.213,0.088,0.216),IRON)
		for y: float in [0.45, 1.12]:
			craft.taper(frame, Vector3(side * 1.54, y, 0), Vector3(side * 1.61, y - 0.08, -0.98), 0.085, 0.075, OAK)
		_solid(frame,Vector3(side * 1.58, 0.71, -0.47),Vector3(0.25,1.55,1.18))
	# A low timber sill keeps the crossing visible even when the smaller
	# bears reach the boards. Match the solid top to the snow line.
	wicket = Sculpt.joint(_river,Vector3.ZERO,"Wicket")
	_river_body = _solid(wicket,Vector3(0,0.50,0),Vector3(2.94,1.16,0.30))
	_river_body.name = "TimberStop"
	_river_body.set_meta("night_post", "river")
	_cracks["river"] = []
	for index in 9:
		var x := (index - 4) * 0.319
		var board := Sculpt.joint(wicket,Vector3(x,0,0), "Board" + str(index))
		var high := 1.08 + cos(index * 2.2) * 0.042
		var color := OAK.lightened(0.035 * (index % 4))
		craft.box(board,Vector3(0,high * 0.5,0),Vector3(0.298,high,0.168),color)
		craft.taper(board,Vector3(-0.085, high - 0.02, 0),Vector3(-0.095,high + 0.045 + 0.018 * (index % 3),0),0.076,0.024,CUT,4)
		craft.box(board,Vector3(0.043,high + 0.01,0),Vector3(0.15,0.035,0.17),SNOW)
		for face: float in [-1, 1]:
			for y: float in [0.4, 0.91]:
				craft.taper(board,Vector3(0,y,face*.082),Vector3(0,y,face*.104),.024,.018,IRON,8)
		if index in [1, 4, 7]:
			_cracks.river.append(_split(craft,board,Vector3(0,0.91,0),0.087))
		_slats.append(board)
		_rest.append(board.transform)
	_crossrails = Sculpt.joint(wicket,Vector3.ZERO,"PinnedRails")
	for y: float in [0.38, 0.90]:
		craft.box(_crossrails,Vector3(0,y,-0.117),Vector3(2.98,0.115,0.105),OAK.darkened(0.19))
	var diagonal := Vector3(1.36,0.87,0.096) - Vector3(-1.36,0.39,0.096)
	craft.box(_crossrails,Vector3(0,0.68,0.096),Vector3(diagonal.length(),0.14,0.075),OAK,Vector3(0,0,atan2(diagonal.y,diagonal.x)))
	craft.bake(_river)
	var grain := ShaderMaterial.new()
	grain.shader = preload("res://story/crossing/surface.gdshader")
	grain.set_shader_parameter("boards",preload("res://assets/textures/timber.jpg"))
	for piece: MeshInstance3D in _river.find_children("Mesh","MeshInstance3D",true,false):
		piece.material_override = grain
	if compact: _intact_wicket(grain,craft.prepared)
	_dust = CPUParticles3D.new()
	_dust.position = Vector3(0,0.85,0)
	_dust.emitting = false
	_dust.one_shot = true
	_dust.explosiveness = 0.92
	_dust.lifetime = 0.54
	_dust.amount = 13
	_dust.direction = Vector3(0,0.75,-0.31)
	_dust.spread = 72.0
	_dust.initial_velocity_min = 1.2
	_dust.initial_velocity_max = 3.2
	var chip := BoxMesh.new()
	chip.size = Vector3(0.027,0.095,0.025)
	var cut := StandardMaterial3D.new()
	cut.albedo_color = CUT
	chip.material = cut
	_dust.mesh = chip
	_river.add_child(_dust)

func _make_gate_splits(gate: Node3D) -> Array[Node3D]:
	var craft := Sculpt.new()
	var result: Array[Node3D] = []
	var index := 0
	for piece in gate.get_children():
		if piece is not MeshInstance3D or piece.mesh is not BoxMesh:
			continue
		var plank: BoxMesh = piece.mesh
		if plank.size.y <= 1.0:
			continue
		if index in [1, 4, 7]:
			result.append(_split(craft,piece,Vector3(0,0.87 - piece.position.y,0),plank.size.z * 0.5 + 0.002))
		index += 1
	craft.bake()
	return result

func _split(craft: RefCounted, board: Node3D, where: Vector3, depth: float) -> Node3D:
	var split := Sculpt.joint(board,where,"Fracture")
	for face: float in [-1, 1]:
		var line: Array[Vector3] = [Vector3(-0.048,-0.41,face*depth),Vector3(0.037,-0.16,face*depth),Vector3(0.005,-0.09,face*depth),Vector3(0.075,0.25,face*depth)]
		craft.strand(split,line,0.012,Color("#352b24"))
		craft.taper(split,Vector3(0.015,-0.09,face*depth),Vector3(0.117,0.047,face*(depth+0.044)),0.021,0.002,CUT,4)
	return split

func _river_damage(hp: int) -> void:
	_river_body.collision_layer = 1 if hp > 0 else 0
	var strain := 1.0 - float(hp) / float(maximum.river)
	if _intact:
		_intact.visible = strain == 0.
		_crossrails.visible = not _intact.visible
	for index in _slats.size():
		var board := _slats[index]
		if _intact: board.visible = not _intact.visible
		board.transform = _rest[index]
		var sign_x := -1.0 if index < 4 else 1.0
		if hp == 0:
			board.position.x = sign_x * (0.6 + (index % 4) * 0.23)
			board.position.z = 0.33 + 0.12 * (index % 3)
			board.rotation = Vector3(1.44 + sin(index) * 0.12, sign_x * 0.36, sign_x * 0.25)
		else:
			board.rotation.x = strain * (0.13 + sin(index * 3.4) * 0.14)
			board.rotation.z = strain * sin(index * 1.6) * 0.07
			if hp < 40 and index in [2,6]:
				board.rotation.x += 0.29
	_crossrails.rotation = Vector3(1.55,0.09,0) if hp == 0 else Vector3(strain * 0.08,0,strain * 0.035)

func _make_bar(post: String, at: Vector3) -> void:
	var bar := Marker3D.new()
	bar.name = post.capitalize() + "Integrity"
	bar.position = at
	add_child(bar)
	_bar[post] = bar
	bar.hide()

func show_markers() -> void:
	_markers_enabled = true
	for post: String in _bar:
		_update_marker(post)

func hide_markers() -> void:
	_markers_enabled = false
	for post: String in _bar:
		_bar[post].hide()

func _update_marker(post: String) -> void:
	# The broken model and the current objective already communicate a breach.
	_bar[post].visible = _markers_enabled and _hp[post] > 0 and _hp[post] < maximum[post]

func meter(post: String,camera: Camera3D) -> Vector3:
	if not _active or not _markers_enabled or not _bar[post].visible: return Vector3.INF
	var point: Vector3 = _bar[post].global_position
	if not camera.is_position_in_frustum(point): return Vector3.INF
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position,point,1|4)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return Vector3.INF
	var pixel := camera.unproject_position(point).round()
	return Vector3(pixel.x,pixel.y,float(_hp[post])/float(maximum[post]))
