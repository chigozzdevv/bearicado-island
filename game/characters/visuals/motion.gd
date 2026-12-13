extends RefCounted
## Hand-keyed local joint tracks. Sample by travelled distance so a change of
## speed never rewinds the planted foot. Terrain and object constraints run last.
var library: AnimationLibrary
var _floor_pose := false
var _clock := 1.0
var _origin := 0.0
var kneel := 0.0
var catch := Vector3.ZERO
var transfer := Vector3.ZERO
var rotation := Vector3.ZERO
var _walk: Animation
var _run: Animation
var _carry: Animation
var _pull: Animation

func _init() -> void:
	var tree := Engine.get_main_loop()
	if tree != null and tree.has_meta(&"island_motion"):
		library = tree.get_meta(&"island_motion")
	else:
		_build()
		if tree != null: tree.set_meta(&"island_motion",library)
	_walk = library.get_animation("walk")
	_run = library.get_animation("run")
	_carry = library.get_animation("carry")
	_pull = library.get_animation("pull")

# Each half-step has contact, compression, passing, heel rise and toe release.
# Columns: time, lateral & vertical shift (mm), forward tilt, yaw, roll,
# upper arm and forearm flexion (degrees), clearance of the advancing boot.
func _stride(id: String, frames: Array) -> void:
	var clip := Animation.new()
	clip.length = 1.0
	clip.loop_mode = Animation.LOOP_LINEAR
	var tracks := ["Chest","Chest","Arm","Arm/Elbow"]
	if id != "run": tracks.append("Boot") # Running clearance depends on stride length.
	for joint: String in tracks:
		var index := clip.add_track(Animation.TYPE_POSITION_3D if clip.get_track_count() in [0,4] else Animation.TYPE_ROTATION_3D)
		clip.track_set_path(index,NodePath(joint))
		clip.track_set_interpolation_type(index,Animation.INTERPOLATION_CUBIC)
	for f: Array in frames:
		var t := float(f[0])
		clip.position_track_insert_key(0,t,Vector3(f[1],f[2],0)*0.001)
		clip.rotation_track_insert_key(1,t,Quaternion.from_euler(Vector3(f[3],f[4],f[5])*PI/180.0))
		clip.rotation_track_insert_key(2,t,Quaternion(Vector3.RIGHT,deg_to_rad(f[6])))
		clip.rotation_track_insert_key(3,t,Quaternion(Vector3.RIGHT,deg_to_rad(f[7])))
		if id != "run": clip.position_track_insert_key(4,t,Vector3(0,f[8],0))
	library.add_animation(id,clip)

func _transition(id: String, frames: Array) -> void:
	var clip := Animation.new()
	clip.length = 1.0
	clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(0,"Chest")
	clip.track_set_interpolation_type(0,Animation.INTERPOLATION_CUBIC)
	for f: Array in frames:
		# Body drop, forward weight transfer and a reaching palm.
		clip.position_track_insert_key(0,f[0],Vector3(f[1],f[2],f[3]))
	library.add_animation(id,clip)

func _build() -> void:
	library = AnimationLibrary.new()
	_stride("walk",[
		[0,-3,6,-2,4,0,-19,17,0],[.09,-15,-9,-4,3,1,-17,11,.61],
		[.23,-27,12,-3,0,2,-4,8,1],[.38,-18,19,-1,-3,1,14,12,.58],
		[.5,3,6,-2,-4,0,17,18,0],[.59,15,-9,-4,-3,-1,18,22,0],
		[.73,27,12,-3,0,-2,6,25,0],[.88,18,19,-1,3,-1,-12,21,0],[1,-3,6,-2,4,0,-19,17,0]])
	# Contact, compressed support, drive and flight, mirrored half a turn
	# later. The rear arm opens as the other hand comes up towards the chest.
	_stride("run",[
		[0,-6,7,-10,8,1,-42,68],[.115,-16,-36,-13,4,2,-27,66],
		[.225,-17,-7,-12,-1,1,0,73],[.39,-8,45,-10,-8,-1,31,91],
		[.5,6,7,-10,-8,-1,29,95],[.615,16,-36,-13,-4,-2,13,90],
		[.725,17,-7,-12,1,-1,-13,81],[.89,8,45,-10,8,1,-43,73],
		[1,-6,7,-10,8,1,-42,68]])
	_stride("carry",[
		[0,-4,1,1,1,0,27,65,0],[.12,-24,-10,-1,1,2,30,64,.74],
		[.27,-29,4,1,-1,2,29,63,.94],[.43,-9,9,2,-2,1,26,66,.23],
		[.5,4,1,1,-1,0,27,65,0],[.62,24,-10,-1,-1,-2,30,64,0],
		[.77,29,4,1,1,-2,29,63,0],[.93,9,9,2,2,-1,26,66,0],[1,-4,1,1,1,0,27,65,0]])
	_stride("pull",[
		[0,0,0,0,0,0,0,0,0],[.14,2,-4,-1.5,1,1,-1,4,.46],
		[.33,5,2,-3,2,1,-4,8,.92],[.49,6,8,-4,3,2,-6,8,1],
		[.68,5,10,-3,2,1,-4,5,.75],[.87,2,2,-1,1,0,-1,1,.26],[1,0,0,0,0,0,0,0,0]])
	_transition("fall",[[0,0,0,0],[.17,.06,-.06,.13],[.4,.38,.09,.64],[.65,.95,.28,1],[.78,1,.21,.84],[1,1,0,0]])
	_transition("recover",[[0,1,0,0],[.17,1,.22,.45],[.32,.85,.29,.8],[.6,.42,.21,.42],[.84,.04,-.03,.1],[1,0,0,0]])

func lower(down: bool, delta: float) -> void:
	if down != _floor_pose:
		_floor_pose = down
		_origin = kneel
		_clock = 0.0
	_clock = minf(1.0,_clock+delta/(0.59 if down else 0.94))
	if _clock == 1.0:
		kneel = float(down)
		catch = Vector3.ZERO
		return
	var clip := library.get_animation("fall" if down else "recover")
	catch = clip.position_track_interpolate(0,_clock)
	kneel = lerpf(_origin,float(down),clampf(catch.x if down else 1.0-catch.x,0.0,1.0))

func _turn(track: int, t: float, run: float, load: float) -> Quaternion:
	var pose := _walk.rotation_track_interpolate(track,t)
	if run > .001: pose = pose.slerp(_run.rotation_track_interpolate(track,t),run)
	if load > .001: pose = pose.slerp(_carry.rotation_track_interpolate(track,t),load)
	return pose

func step(t: float, run: float, load: float) -> void:
	transfer = _walk.position_track_interpolate(0,t)
	if run > .001: transfer = transfer.lerp(_run.position_track_interpolate(0,t),run)
	if load > .001: transfer = transfer.lerp(_carry.position_track_interpolate(0,t),load)
	rotation = _turn(1,t,run,load).get_euler()

func arm(t: float, run: float, load: float) -> Vector2:
	return Vector2(_turn(2,t,run,load).get_euler().x,_turn(3,t,run,load).get_euler().x)

func boot(phase: float, stance: float, load: float) -> float:
	if phase <= stance: return 0.0
	var t := 0.5*(phase-stance)/(1.0-stance)
	var lift := _walk.position_track_interpolate(4,t).y
	if load > .001: lift = lerpf(lift,_carry.position_track_interpolate(4,t).y,load)
	return clampf(lift,0.0,1.0)

func haul(t: float) -> float:
	transfer = _pull.position_track_interpolate(0,t)
	rotation = _pull.rotation_track_interpolate(1,t).get_euler()
	return clampf(_pull.position_track_interpolate(4,t).y,0.0,1.0)
