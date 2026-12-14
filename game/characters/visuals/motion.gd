extends RefCounted
## Sample poses by distance, then solve contact with the terrain and load.
const Gaits := preload("res://characters/visuals/gaits.gd")
var library: AnimationLibrary
var _floor_pose := false
var _clock := 1.0
var _origin := 0.0
var kneel := 0.0
var catch := Vector3.ZERO
var transfer := Vector3.ZERO
var rotation := Vector3.ZERO
var _walk: Animation
var _jog: Animation
var _run: Animation
var _from: Animation
var _to: Animation
var _crossfade := 0.0
var _load := 0.0
var _phase := 0.0
var _flex := Vector3.ZERO
var brake_offset := Vector3.ZERO
var brake_angle := Vector3.ZERO
var brake_elbows := Vector2.ZERO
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
	_jog = library.get_animation("jog")
	_run = library.get_animation("run")
	_carry = library.get_animation("carry")
	_pull = library.get_animation("pull")

func _rig(id: String) -> Animation:
	var clip := Animation.new()
	clip.length = 1.0
	clip.loop_mode = Animation.LOOP_LINEAR
	for joint: String in ["Chest","Chest","LeftArm","RightArm","Flex"]:
		var index := clip.add_track(Animation.TYPE_POSITION_3D if clip.get_track_count() in [0,4] else Animation.TYPE_ROTATION_3D)
		clip.track_set_path(index,NodePath(joint))
		clip.track_set_interpolation_type(index,Animation.INTERPOLATION_CUBIC)
	library.add_animation(id,clip)
	return clip

func _angles(row: Array, first: int) -> Quaternion:
	return Quaternion.from_euler(Vector3(row[first],row[first+1],row[first+2])*(PI/180.0))

func _gait(id: String, frames: Array) -> void:
	var clip := _rig(id)
	for index in frames.size():
		var f: Array = frames[index]
		var t := float(index)/(frames.size()-1)
		clip.position_track_insert_key(0,t,Vector3(f[0],f[1],0)*.001)
		clip.rotation_track_insert_key(1,t,_angles(f,2))
		clip.rotation_track_insert_key(2,t,_angles(f,5))
		clip.rotation_track_insert_key(3,t,_angles(f,9))
		clip.position_track_insert_key(4,t,Vector3(deg_to_rad(f[8]),deg_to_rad(f[12]),0))

# Carry and haul allow a worker to brace against a constrained load.
func _stride(id: String, frames: Array) -> void:
	var clip := _rig(id)
	for f: Array in frames:
		var t := float(f[0])
		clip.position_track_insert_key(0,t,Vector3(f[1],f[2],0)*.001)
		clip.rotation_track_insert_key(1,t,_angles(f,3))
		for i in 2:
			var side := -1. if i==0 else 1.
			clip.rotation_track_insert_key(2+i,t,Quaternion.from_euler(Vector3(deg_to_rad(f[6]),0,side*.08)))
		clip.position_track_insert_key(4,t,Vector3(deg_to_rad(f[7]),deg_to_rad(f[7]),f[8]))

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
	_gait("walk",Gaits.WALK)
	_gait("jog",Gaits.JOG)
	_gait("run",Gaits.RUN)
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

func _turn(track: int) -> Quaternion:
	var pose := _from.rotation_track_interpolate(track,_phase)
	if _crossfade > .001: pose = pose.slerp(_to.rotation_track_interpolate(track,_phase),_crossfade)
	if _load > .001: pose = pose.slerp(_carry.rotation_track_interpolate(track,_phase),_load)
	return pose

func _position(track: int) -> Vector3:
	var p := _from.position_track_interpolate(track,_phase)
	if _crossfade > .001: p = p.lerp(_to.position_track_interpolate(track,_phase),_crossfade)
	if _load > .001: p = p.lerp(_carry.position_track_interpolate(track,_phase),_load)
	return p

func step(t: float, speed: float, load: float) -> void:
	_phase = t
	_load = load
	if speed < 2.85:
		_from = _walk
		_to = _jog
		_crossfade = smoothstep(1.72,2.85,speed)
	else:
		_from = _jog
		_to = _run
		_crossfade = smoothstep(2.85,4.24,speed)
	transfer = _position(0)
	rotation = _turn(1).get_euler()
	_flex = _position(4)

func arm(i: int) -> Vector4:
	var angle := _turn(2+i).get_euler()
	return Vector4(angle.x,angle.y,angle.z,_flex[i])

func settle(t: float, foot: int, strength: float) -> void:
	var time := t*(Gaits.STOP.size()-1)
	var index := mini(int(time),Gaits.STOP.size()-2)
	var a: Array = Gaits.STOP[index]
	var b: Array = Gaits.STOP[index+1]
	var weight := time-index
	var amount := strength*smoothstep(0,.27,t)
	var side := 1.0 if foot==0 else -1.0
	brake_offset = Vector3(lerpf(a[0],b[0],weight)*side,lerpf(a[1],b[1],weight),0)*(.00039*amount)
	brake_angle = Vector3(lerpf(a[2],b[2],weight),lerpf(a[3],b[3],weight)*side,lerpf(a[4],b[4],weight)*side)*(PI/180.0*amount)
	for i in 2:
		var key := 5+(i^foot)
		brake_elbows[i] = deg_to_rad(lerpf(a[key],b[key],weight))*.31*amount

func boot(phase: float, stance: float, load: float) -> float:
	if phase <= stance: return 0.0
	var u := (phase-stance)/(1.0-stance)
	var lift := sin(PI*u)*(1.08+.22*cos(PI*u))
	if load > .001: lift = lerpf(lift,_carry.position_track_interpolate(4,u*.5).z,load)
	return clampf(lift,0.0,1.0)

func haul(t: float) -> float:
	transfer = _pull.position_track_interpolate(0,t)
	rotation = _pull.rotation_track_interpolate(1,t).get_euler()
	return clampf(_pull.position_track_interpolate(4,t).z,0.0,1.0)
