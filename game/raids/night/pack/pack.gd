extends Node3D
## Night encounter controller. Movement, line of sight and strikes use the live island's physics world.
signal damaged_player(amount:int)
signal knockback(impulse: Vector3)
signal struck_post(post:String,amount:int)
signal defeated(id:int,kind:String)
signal warned(at:Vector3)
signal injured_crew(post:String)
signal struck_person(person: Node3D, kind: String)
signal hit(at:Vector3,kind:String,remaining_hp:int)
signal confirmed(at: Vector3, remaining: float)
signal landed(at: Vector3, mass: float)
signal skidded(at: Vector3, blocked: bool)
signal stamped(at: Vector3)
const TELL := 0.94
const CHALLENGE := 1.84
const RUN_SPEED := 10.2
var _voice_wait := 0.0
signal paw_step(at:Vector3,weight:float,ice:bool)
var _step_wait := 0.0
signal trapped(at: Vector3)
var river_traps := 0
var hunt := false
var freeze := ""
var route_name := ""
const WorkSite := preload("res://raids/sites/site.gd")
var worksite: WorkSite
const Paths := preload("res://raids/night/pack/paths.gd")
var paths: Paths
const Entry := preload("res://raids/night/pack/entry.gd")
const LANES := Entry.LANES
var _entry := Entry.new()
var _queued: Array[Array] = []
var _retry_at := 0.
var convoy: Node3D
var on_trail := false
var escort: Node3D
var watch: Node3D
var _chaser := -1
var _consider_at := 0.0
var _time := 0.0
var hit_direction := Vector3.FORWARD
var _safe_until := {}
var _engaged := {}
var delivery_safe := false
var _rush := 0
const Bear:=preload("res://raids/night/pack/ursid.gd")
const WARNING:=.80
const BARRIER_ATTACKS := {
	"cub": {"force": 8, "windup": 0.80, "recovery": 1.26, "speed": 1.66},
	"grizzly": {"force": 27, "windup": 0.91, "recovery": 1.72, "speed": 2.25},
	"old_red": {"force": 47, "windup": 1.14, "recovery": 2.04, "speed": 2.65},
}
const MAX_PACK:=8
const FACING:={"gate":Vector3.BACK,"river":Vector3.RIGHT}
var bears:Array[Bear]=[]
var _posts:Dictionary={"gate":Vector3(0,0,10.05),"river":Vector3(12.6,.1,2.03)}
var _starts:Dictionary={"gate":Vector3(0,0,25),"river":Vector3(24,0,2)}
var _store:=Vector3.ZERO
var _crew:Dictionary={}
var _crew_cleared:Dictionary={}
var _absent := {}
var _saw_beacon := {}
var _old_scars:=0
var _next_id:=0
var _crowd_time:=0.0
var _voice:Array[AudioStreamPlayer3D]=[]
var _voice_index:=0
var warm_limit := MAX_PACK + 2
var _warm_time:=0.0
var _pool: Node3D

func _ready() -> void:
	for i in 4:
		var voice:=AudioStreamPlayer3D.new()
		voice.stream=preload("res://assets/audio/bear.wav")
		voice.unit_size=6.8
		voice.max_distance=44
		voice.max_db=-2
		add_child(voice)
		_voice.append(voice)

func configure(posts:Dictionary,entry:Dictionary,store:Vector3) -> void:
	_posts=posts.duplicate()
	_starts=entry.duplicate()
	_store=store
	_crew={"gate":_post("gate")-Vector3.BACK*2.55,"river":_post("river")-Vector3.RIGHT*2.3}
	clear()
	set_process(true)

func use_pool(pool: Node3D) -> void:
	_pool = pool
	for bear: Bear in _pool.get_children():
		bears.append(bear)
		bear.landed.connect(landed.emit)
	set_process(bears.size() < warm_limit)


func release_pool() -> void:
	clear()
	set_process(false)
	if not _pool: return
	for bear in bears:
		bear.landed.disconnect(landed.emit)
	bears.clear()
	_pool = null


func prepare(waves: Array, pressure: int) -> void:
	if waves.is_empty(): return
	# Fallen bears stay on the ground across the quiet interval. Size the
	# reserve for adjacent groups without exceeding the combat pool.
	var previous := 0
	warm_limit = 0
	for count in waves:
		var arriving := clampi(int(count)+pressure,1,MAX_PACK)
		warm_limit = maxi(warm_limit,mini(MAX_PACK+2,previous+arriving))
		previous = arriving
	if bears.size()<warm_limit: set_process(true)


func _new_bear() -> Bear:
	var b:=Bear.new()
	bears.append(b)
	b.landed.connect(landed.emit)
	if _pool: _pool.add_child(b)
	else: add_child(b)
	return b

func _process(delta:float) -> void:
	# Pay for one rig at a time while the bell counts in, before the rush needs eight in one frame.
	if bears.size() >= warm_limit:
		set_process(false)
		return
	_warm_time-=delta
	if _warm_time<=0:
		_warm_time=.13
		_new_bear()

func set_crew(post:String,at:Vector3) -> void:
	_crew[post]=at
	_absent.erase(post)

func clear_crew(post: String) -> void:
	_absent[post] = true
	_crew_cleared[post] = true

func set_audio_bus(bus:StringName) -> void:
	for voice in _voice:voice.bus=bus

func set_old_red_scars(count:int) -> void: _old_scars=clampi(count,0,3)

func _post(side:String) -> Vector3:
	return _posts.get(side,Vector3.ZERO)

func clear() -> void:
	_entry.clear()
	_queued.clear()
	for b in bears:b.reset()
	_crew_cleared.clear()
	_safe_until.clear()
	_chaser = -1
	_consider_at = 0.0
	_absent.clear()
	_saw_beacon.clear()
	for v in _voice:v.stop()

func alive() -> int:
	var n:=0
	for b in bears:
		if b.hp>0:n+=1
	return n

func alive_at(post:String) -> int:
	var n:=0
	for b in bears:
		if b.hp>0 and b.post==post:n+=1
	return n

func positions() -> Array[Vector3]:
	var points:Array[Vector3]=[]
	for b in bears:
		if b.hp>0:points.append(b.global_position)
	return points

func spawn_wave(sides:Array[String],kinds:Array[String]) -> void:
	if alive()==0:
		_crew_cleared = _absent.duplicate()
		_rush += 1
	for i in mini(sides.size(),kinds.size()):
		if sides[i] not in ["gate","river"] or kinds[i] not in ["cub","grizzly","old_red"]:continue
		var b:Bear
		for pooled in bears:
			if pooled.state == "out":
				b=pooled
				break
		if not b and bears.size() < MAX_PACK + 2:
			b = _new_bear()
		if not b:
			for pooled in bears:
				if pooled.state == "fallen" and (b == null or pooled.left < b.left):
					b = pooled
		if not b:
			break
		var front:=sides[i]
		var slot:=alive_at(front)
		var outward:Vector3=FACING[front]
		var tangent:=outward.cross(Vector3.UP)
		var origin:Vector3=_starts.get(front,_post(front)+outward*14.)
		var lane:float=[0.,-1.72,1.72,-3.22,3.22,-1.04,1.04,0.0][slot%8]
		var rank:float=[0.,1.38,1.38,2.1,2.1,4.2,4.2,6.55][slot%8]
		if front=="river":
			lane*=.78
			rank+=.25
		_next_id+=1
		b.deploy(_next_id,kinds[i],front,slot,origin+tangent*lane+outward*rank,-outward,_old_scars)
		if not hunt and front == "river" and freeze in ["frost","red","storm"] and slot > 0:
			# Animals use the ice above and below the bridge, closing on the
			# river barricade from the bank instead of sharing one runway.
			var flank := -1.0 if (slot + _rush) % 2 == 0 else 1.0
			var width := 8.0 if freeze == "storm" else (5.6 if freeze == "red" else 3.8)
			var lane_z := 2.03 + flank * width
			b.global_position = Vector3(20.4 + rank, 0.05, lane_z)
			b.assignment = "ice"
			b.route.assign([Vector3(15.5,0.05,2.03 + flank * width*0.65),Vector3(14.75,0.05,2.03+flank*1.04)])
			b.face(b.route.front()-b.global_position,TAU)
		elif not route_name.is_empty():
			_trail_route(b)
		elif convoy:
			_crossing_route(b)
		elif hunt and b.kind == "cub":
			b.route.assign([origin + Vector3(4.2 * b.sway_side, 0, -3.0)])
		if not hunt:
			var target := b.route[0] if not b.route.is_empty() else _post(front)
			var intended := b.global_position
			_approach_lane(b,target,_post(front),intended)
		if b.hp<=0: continue
		b.pelt.eyeshine = not hunt
		b.pelt.exposure(freeze)
	_crowd_time=0
	_consider_at = 0.0

func _approach_lane(b: Bear, target: Vector3, origin: Vector3, intended: Vector3) -> void:
	var lanes := [intended]
	var side := "river" if convoy else b.post
	for lane: Vector3 in LANES[side]:
		if lane.distance_squared_to(intended)<(70. if convoy else 57.): lanes.append(lane)
	_arrive(b,lanes,target,origin,intended)


func _arrive(b: Bear, lanes: Array, target: Vector3, anchor: Vector3, preferred := Vector3.INF) -> bool:
	var start := _entry.choose(self,b,lanes,target,anchor,preferred)
	if not start.is_finite():
		# A completely blocked bank must not produce an invisible enemy
		# or count as a defeat. Try it again as the pack moves inland.
		_queued.append([b.post,b.kind])
		_retry_at = _time + .36
		b.reset()
		return false
	b.global_position = start
	b.face(target-start,TAU)
	return true


func _trail_route(b: Bear) -> void:
	if worksite:
		var lanes: Array = worksite.approaches(LANES[route_name])
		if not _arrive(b,lanes,worksite.objective,worksite.START): return
		# Work changes how each pack splits. The largest animal still
		# challenges the keeper while others can divert to an exposed load.
		var raider := b.id%3==1
		match route_name:
			"pine": raider = b.slot%2==0 if worksite.complete else b.global_position.z < -9.0
			"cove":
				b.ice_run = true
				raider = b.kind=="cub" or b.global_position.x>27.0
			"pass": raider = b.kind=="grizzly" and b.id%2==1
			"flats": raider = b.slot%2==0 if worksite.stage>=5 else b.global_position.z>24
			"wharf": raider = b.slot!=1 if worksite.stage==4 else b.global_position.z<2.0
		if freeze in ["frost","red","storm"] and b.kind=="cub": raider=true
		if b.kind!="old_red" and (raider or b.id==1): b.assignment="raider"
		if b.id%3==0 and b.kind!="old_red": b.assignment="pursue"
		return
	var area := "north" if on_trail else route_name
	if area in ["lamps","guide"]: area="ridge"
	elif area=="last": area="summit"
	var center: Vector3 = {"north":Vector3(5,0,-11.4), "winch":Vector3(18,0,-8),
		"pass":Vector3(-7.2,0,-16.2),"river":Vector3(18,0,2),"harbour":Vector3(-16,0,17)}.get(area,Vector3(-6,0,17))
	var target := escort.global_position if is_instance_valid(escort) else center
	if not _arrive(b,LANES.get(area,LANES.ridge),target,center): return
	if route_name in ["winch","guide"] and b.kind=="cub" and freeze in ["frost","red","storm"]:
		b.assignment="intercept"


func _crossing_route(b: Bear) -> void:
	if b.id==1 and freeze in ["frost","red","storm"]:
		# The exposed ice gives the first bear a shortcut in front of the convoy.
		b.assignment="sled"
		b.ice_run=true
		b.global_position=Vector3(20.3,0.06,-14.3)
		b.route.assign([Vector3(21.4,0.04,-9.65)])
	elif not delivery_safe and b.kind == "grizzly":
		# The fight travels with the timber. Keep the bridge clear until
		# the player and the delivery are back on the village side.
		var lane := clampf(convoy.global_position.x - 2.8, 16.0, 25.0)
		if b.id == 1 or b.id % 2 == 0:
			b.assignment = "sled"
			b.global_position = Vector3(lane, 0.05, -13.1)
			b.route.assign([Vector3(lane, 0.04, -9.35)])
		else:
			b.assignment = "pursue"
			b.global_position = Vector3(30.8, 0.05, -0.15)
			b.route.assign([Vector3(28.4, 0.04, -4.12)])
	elif b.kind == "cub" and not delivery_safe:
		b.assignment = "sled"
		if (b.id + _rush) % 3 == 0:
			b.global_position = Vector3(30.8, 0.05, -0.15)
			b.route.assign([Vector3(28.4, 0.04, -4.12)])
		elif (b.id + _rush) % 3 == 1:
			b.global_position = Vector3(14.9, 0.05, -17.1)
			b.route.assign([Vector3(16.8, 0.04, -9.7)])
		else:
			b.global_position = Vector3(26.0, 0.05, -15.0)
			b.route.assign([Vector3(24.4, 0.04, -9.2)])
	elif b.kind == "grizzly" and (b.slot == 0 or _rush == 2 and b.slot == 1):
		b.assignment = "bridge"
		b.global_position = Vector3(30.2, 0.05, 2.02)
		b.route.assign([Vector3(21.6, 0.18, 2.03), Vector3(15.4, 0.18, 2.03)])
	else:
		b.assignment = "pursue"
		b.global_position = Vector3(18.5 + b.slot * 1.6, 0.05, 12.0 + b.slot)
		if b.kind == "cub":
			b.route.assign([Vector3(13.8, 0.05, 6.5)])
	var target := b.route[0] if not b.route.is_empty() else Vector3(19,0,0)
	_approach_lane(b,target,Vector3(19,0,-4),b.global_position)


func follow_north() -> void:
	on_trail = true
	paths = Paths.new(Vector3(5,0,-13),true)

func enable_river_paths() -> void:
	paths = Paths.new(Vector3(19,0,-4) if convoy else Vector3(18,0,-9), true)


func _follow_route(b: Bear, delta: float) -> bool:
	while not b.route.is_empty() and b.global_position.distance_to(b.route[0]) < 1.1:
		b.route.pop_front()
	if b.route.is_empty():
		return false
	var goal := b.route[0]
	if paths: goal = paths.waypoint(b,goal,delta)
	b.travel_to(goal, b.pace, delta)
	return true


func _pursue(b: Bear, player: Node3D, delta: float) -> void:
	# Runners peel away on opposite arcs in open snow. Keep the last few
	# metres straight so the direction of the committed attack stays readable.
	var goal := player.global_position
	# A cub at the bridge rail keeps switching sides. Measure progress
	# towards the keeper, not the changing flank, until it clears the rail.
	var river := paths and (convoy or route_name == "winch")
	if river:
		var step := paths.waypoint(b,goal,delta)
		if step != goal:
			b.travel_to(step,b.pace,delta)
			return
	if b.kind == "cub" and not b.crossed:
		var line := goal - b.global_position
		var gap := line.length()
		if gap > 4.25 and gap < 14.0:
			var side := line.cross(Vector3.UP).normalized() * (-1.0 if b.id % 2 else 1.0)
			var arc := sin(PI * (gap - 4.25) / 9.75) * 3.6
			if _visible_line(b.global_position + Vector3.UP * 0.6, goal + Vector3.UP * 0.6 + side * arc):
				goal += side * arc
	if paths and not river: goal=paths.waypoint(b,goal,delta)
	b.travel_to(goal, b.pace, delta)

func _crossing_approach(b: Bear, delta: float, player: Node3D, opened: Dictionary) -> void:
	var bridge := b.assignment == "bridge" and not _open(opened, "river")
	var cargo := b.assignment == "sled" and not delivery_safe
	if not bridge and not cargo and b.assignment != "pursue":
		b.route.clear()
		b.assignment = "pursue"
	# A raider can be intercepted at close range, but never drawn across the map.
	var reach := 2.35 if bridge or cargo else (5.6 if b.kind == "old_red" else 3.85)
	if _can_swipe(b, player, reach):
		_attack(b, "player", player.global_position)
		return
	if _follow_route(b, delta):
		return
	if bridge:
		var post := _post("river")
		if b.global_position.distance_to(post) < 2.23:
			_attack(b, "post", post)
		else:
			b.travel_to(post, b.pace, delta)
	elif cargo:
		var goal := convoy.global_position
		goal.x += clampf(b.global_position.x - goal.x, -1.18, 1.18)
		if b.global_position.distance_to(goal) < 1.92:
			_attack(b, "sled", goal)
		else:
			b.travel_to(goal, b.pace, delta)
	else:
		_pursue(b, player, delta)


func _open(opened:Dictionary,side:String) -> bool: return bool(opened.get(side,false))

func _front_stance(b:Bear,behind:float) -> Vector3:
	var normal:Vector3=FACING[b.post]
	var spread:=1.0 if b.post=="gate" else .68
	var lane:float=[0.,-.92,.92,-1.42,1.42,-.5,.5,0.][b.slot%8]
	return _post(b.post)+normal*behind+normal.cross(Vector3.UP)*(lane*spread)

func _visible_line(a:Vector3,b:Vector3,allow:String="",person:Node3D=null) -> bool:
	if a.distance_squared_to(b)<.01:return true
	var ray:=PhysicsRayQueryParameters3D.create(a,b,1|4)
	var obstacle:=get_world_3d().direct_space_state.intersect_ray(ray)
	if obstacle.is_empty():return true
	# A villager's own body ends the sightline. Other bodies and walls still block it.
	if person and person.is_ancestor_of(obstacle.collider): return true
	return allow!="" and obstacle.collider.get_meta("night_post","")==allow

var _landing := PhysicsShapeQueryParameters3D.new()

func _can_swipe(b:Bear,player:Node3D,reach:float,need_space:=true) -> bool:
	var at := player.global_position
	var offset := at-b.global_position
	if offset.length_squared()>=reach*reach: return false
	var origin := b.global_position+Vector3.UP*.91*b.size
	if not _visible_line(origin,at+Vector3.UP*.84): return false
	var contact := 1.56*b.size+.66
	if not need_space or offset.length_squared()<=contact*contact: return true
	# Sight through a gap between bollards does not mean the shoulders
	# can follow. Test the body at the nearest point of contact.
	var mid := at-offset.normalized()*(contact-.12)
	var turn := Basis(Vector3.UP,atan2(-offset.x,-offset.z))
	_landing.shape = b._shape
	_landing.collision_mask = 1 | 4
	_landing.transform = Transform3D(turn,mid)*b._body.transform
	return get_world_3d().direct_space_state.intersect_shape(_landing,1).is_empty()

func _make_room(b: Bear, at: Vector3) -> bool:
	# Two animals cannot land on the same patch of snow. When one has
	# committed, its neighbour looks for a clear shoulder to run around.
	if b.kind == "old_red" or _time < b.flank_until: return false
	var from := b.global_position
	var line := at - from
	line.y = 0.0
	if line.length_squared() < 3.24: return false
	for lead in bears:
		if lead == b or lead.target != "player" or lead.state not in ["warn","lunge","brace","drive"]: continue
		if lead.global_position.distance_squared_to(from) > 13.0: continue
		if line.normalized().dot(lead.aim) < 0.52: continue
		var aside := line.cross(Vector3.UP).normalized()
		if aside.dot(lead.global_position - from) > 0.0: aside = -aside
		var gap := from + line * 0.33 + aside * (2.65 if b.kind == "cub" else 2.15)
		if not b.can_plant(gap) or not _visible_line(from + Vector3.UP*0.72, gap + Vector3.UP*0.72): continue
		b.state = "flank"
		b.target = ""
		b.committed = gap
		b.left = 0.94
		b.flank_until = _time + 3.5
		return true
	return false

# When animals converge from opposite sides, the later arrival skirts
# the landing. It can start a new approach from there if the keeper moves.
func _yield_space(b: Bear, at: Vector3) -> bool:
	if b.kind=="old_red" or _time<b.flank_until: return false
	var from := b.global_position
	var gap := at-from
	gap.y=0.0
	if gap.length_squared()<1.52: return false
	for lead in bears:
		if lead==b or lead.hp<=0 or lead.target!="player": continue
		if lead.state not in ["warn","brace","drive"] or lead.left<.23: continue
		if lead.committed.distance_squared_to(at)>4.84 and lead.state!="brace": continue
		var forward := gap.normalized()
		if forward.dot(lead.aim)>.52: continue
		var across := forward.cross(Vector3.UP)
		if across.dot(lead.aim)<0: across=-across
		var distance := minf(1.82, gap.length()*.72)
		for direction: float in [1.,-1.]:
			var shift := across*direction*distance + forward*clampf(gap.length() - 3.2,-.55,.60)
			var point := from+shift
			if not b.can_plant(point) or not _visible_line(from+Vector3.UP*.66,point+Vector3.UP*.66): continue
			b.state="flank"
			b.target=""
			b.committed=point
			b.left=.88
			b.flank_until=_time+2.42
			return true
	return false

func _attack(b:Bear,what:String,at:Vector3) -> void:
	if what != "person": b.victim = null
	if what == "player" and (_make_room(b, at) or _yield_space(b, at)): return
	b.target=what
	b.committed=at
	var diff:=at-b.global_position
	diff.y=0
	b.aim=diff.normalized() if diff.length_squared()>.002 else -b.global_basis.z
	b.plant()
	b.state="warn"
	var side := b.aim.dot(b.global_basis.x)
	b.pelt.striking_paw = (1-b.pelt.striking_paw) if absf(side)<.13 else int(side>0)
	b.warning_time = _attack_warning(b) + 0.045 * (b.id % 3)
	if what=="player" and b.kind!="old_red":
		# A second animal that has just circled needs room for its forelegs.
		# Keep the landing times apart even when snowbanks block its sidestep.
		var opening := b.warning_time
		for other in bears:
			if other==b or other.hp<=0 or other.target!="player": continue
			if other.committed.distance_squared_to(at)>4.84: continue
			if other.state=="warn": opening=maxf(opening,other.left+.95)
			elif other.state=="lunge": opening=maxf(opening,other.left+.47)
		b.warning_time = minf(opening,b.warning_time+1.)
	b.left = b.warning_time
	b.pelt.set_pose("windup",.01)
	warned.emit(b.global_position)
	if _voice_wait > 0 and b.kind != "old_red": return
	if not _voice.is_empty() and DisplayServer.get_name()!="headless":
		_voice_wait = 0.115
		var voice:=_voice[_voice_index]
		_voice_index=(_voice_index+1)%_voice.size()
		voice.global_position=b.global_position+Vector3.UP*b.size
		voice.pitch_scale=(1.17 if b.kind=="cub" else (.77 if b.kind=="old_red" else .96))+float(b.slot%3)*.025
		voice.max_db = -5 if b.kind == "old_red" else -7
		voice.volume_db=-4.5 if b.kind=="old_red" else -7.5
		voice.stream = preload("res://outpost/soundscape.gd").select("bear")
		voice.play()

func _attack_warning(b: Bear) -> float:
	if b.target == "person": return 1.05 if b.kind == "cub" else 1.24
	if b.target in ["post", "store", "sled"]:
		return float(BARRIER_ATTACKS[b.kind].windup)
	var warn := WARNING
	if hunt: warn = .52 if b.kind=="cub" else (1.12 if b.kind=="old_red" else WARNING)
	if b.target=="player":
		var eye := get_viewport().get_camera_3d()
		if eye:
			var toward := eye.global_position.direction_to(b.global_position + Vector3.UP*b.size)
			warn += .4*smoothstep(-.64,.72,eye.global_basis.z.dot(toward))
	return warn


# A sudden crash or vent gives the keeper room to move. Cover shields
# animals on the far side, and a committed charge cannot be interrupted.
func scatter(at: Vector3, radius: float) -> void:
	for b in bears:
		if b.hp<=0 or b.state not in ["approach","flank","warn","rest"] or b.kind=="old_red": continue
		var offset := b.global_position-at
		offset.y=0
		if offset.length()>radius or offset.length()<0.12 or not _exposed(b,at): continue
		b.startle(offset.normalized())

func ward_scout(light: Vector3) -> void:
	if not is_instance_valid(escort): return
	for b in bears:
		if b.hp<=0 or b.kind=="old_red" or b.state not in ["approach","flank","warn"]: continue
		if b.id!=_chaser and b.victim!=escort: continue
		var eyes := b.global_position + Vector3.UP*(1.16*b.size)
		var away := eyes-light
		away.y = 0.
		if away.length_squared()>22. or not _visible_line(eyes,light,"",escort): continue
		b.startle(away.normalized())
		b.break_until = _time+4.4
		b.target = ""
		b.victim = null
		_chaser = -1
		_consider_at = 0.
		break


func beacon(origin: Vector3, direction: Vector3) -> void:
	# The first sweep buys a moment on the jetty. A bear that has seen
	# the light before will keep coming on the next revolution.
	for b in bears:
		if b.hp<=0 or b.kind=="old_red" or _saw_beacon.has(b.id): continue
		if b.state not in ["approach","flank","warn","rest"]: continue
		var point := b.global_position+Vector3.UP*(1.16*b.size)
		var offset := point-origin
		offset.y = 0.0
		if offset.length_squared()>169. or offset.length_squared()<1.0: continue
		if offset.normalized().dot(direction)<.977: continue
		if not _visible_line(origin,point): continue
		_saw_beacon[b.id] = true
		b.startle(offset.normalized())


func _exposed(b: Bear, point: Vector3) -> bool:
	# Test to the near face of the load. A wall or stack of logs between
	# the attacker and that face still blocks the blow.
	var from := b.global_position + Vector3.UP*0.84
	var to := point + Vector3.UP*0.84
	var ray := PhysicsRayQueryParameters3D.create(from,to,1|4)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if worksite and route_name=="wharf" and worksite.stage==4 and not hit.is_empty() and worksite.carriers.is_ancestor_of(hit.collider): return true
	return hit.is_empty() or hit.position.distance_to(to)<1.03

func _raid(b: Bear, delta: float, player: Node3D) -> bool:
	if not worksite: return false
	var point := worksite.cargo
	var at := b.global_position
	# Leave one direct pursuit line for the medic as the davit lowers.
	# The others fan out to cut off the return instead of queuing on the pier.
	if route_name=="harbour" and player.global_position.z>24.7 and (not point.is_finite() or b.assignment!="raider"):
		if b.id==_chaser and is_instance_valid(escort): return false
		if _can_swipe(b,player,2.05):
			_attack(b,"player",player.global_position)
			return true
		var bank: Vector3 = worksite.intercept(b.id,at)
		var step := paths.waypoint(b,bank,delta) if paths else bank
		b.travel_to(step, b.pace*clampf(.42+at.distance_to(bank)*.094,.55,1.), delta)
		return true
	if not point.is_finite() or b.assignment!="raider": return false
	# Raiders follow the load unless the keeper is in the way. A direct
	# hit or a blocked approach can still turn one back toward the player.
	if _blocks(b,player,point) or _can_swipe(b,player,1.58*b.size):
		_attack(b,"player",player.global_position)
	elif at.distance_to(point)<2.05 and _exposed(b,point):
		_attack(b,"cargo",point)
	else:
		b.travel_to(paths.waypoint(b,point,delta) if paths else point,b.pace,delta)
	return true

func _blocks(b: Bear, player: Node3D, point: Vector3) -> bool:
	var axis := point - b.global_position
	axis.y = 0.0
	var to_player := player.global_position - b.global_position
	to_player.y = 0.0
	if axis.length_squared() < 0.01: axis = b.aim * 0.12
	var along := to_player.dot(axis.normalized())
	return along >= -0.12 and along < axis.length() + 0.18 and absf(to_player.cross(axis.normalized()).y) < 0.78 and _can_swipe(b, player, 2.35)


func _pursue_person(b: Bear, victim: Node3D, player: Node3D, delta: float) -> bool:
	var point := victim.global_position
	var here := b.global_position
	if _blocks(b, player, point):
		_attack(b, "player", player.global_position)
	elif here.distance_to(point) < 2.22:
		if not _visible_line(here+Vector3.UP*0.85,point+Vector3.UP,"",victim): return false
		b.victim = victim
		_attack(b, "person", point)
	else:
		b.travel_to(paths.waypoint(b,point,delta) if paths else point, b.pace, delta)
	return true


# Only an animal with a clean approach can threaten the escort. Hold the
# line of a committed lunge, then give another animal space to close in.
func _read_pack(player: Node3D) -> void:
	if not is_instance_valid(escort):
		_chaser = -1
		return
	if _time < _consider_at: return
	_consider_at = _time + 0.24
	if _time < _safe_until.get(escort.get_instance_id(),0.0):
		_chaser = -1
		return
	var point := escort.global_position
	var closest := INF
	var next := -1
	for b in bears:
		if b.hp <= 0 or b.kind == "old_red" or b.assignment == "bridge": continue
		if b.state in ["warn","lunge"] and b.target=="person" and b.victim == escort:
			_chaser = b.id
			return
		if b.state != "approach" or _time < maxf(b.provoked_until,b.break_until): continue
		var at := b.global_position
		var gap := at.distance_to(point)
		var keeper := at.distance_to(player.global_position)
		if keeper + 0.65 < gap and keeper < 6.0 and _can_swipe(b,player,6.0,false): continue
		if gap > 17.0: continue
		var score := gap - (1.4 if b.id == _chaser else 0.0) - (1.5 if b.assignment=="intercept" else 0.0)
		if score >= closest: continue
		if not _visible_line(at+Vector3.UP*0.9,point+Vector3.UP,"",escort): continue
		closest = score
		next = b.id
	_chaser = next


func _brace(b: Bear, at: Vector3, display: bool) -> void:
	_attack(b,"player",at)
	b.state = "brace"
	b.warning_time = CHALLENGE if display else TELL
	b.left = b.warning_time
	b.committed += b.aim*2.6
	b.charge_rest = 6.5
	b.challenged = true


func _clear_run(lead: Bear) -> void:
	# Leave the path of a charging animal. A bear already in the air
	# lands where it committed and can still block the run.
	var right := lead.aim.cross(Vector3.UP)
	var distance := lead.global_position.distance_to(lead.committed)
	for b in bears:
		if b==lead or b.hp<=0 or b.kind=="old_red": continue
		if b.state not in ["approach","flank","warn"] or (b.state=="warn" and b.left<.26): continue
		var offset := b.global_position-lead.global_position
		var along := offset.dot(lead.aim)
		var across := offset.dot(right)
		if along<-.65 or along>distance or absf(across)>2.58: continue
		if not _visible_line(lead.global_position+Vector3.UP,b.global_position+Vector3.UP): continue
		var side := signf(across) if absf(across)>.07 else b.sway_side
		var goal := b.global_position+right*(3.52*side-across)
		if not b.can_plant(goal) or not _visible_line(b.global_position+Vector3.UP,goal+Vector3.UP): continue
		b.state = "flank"
		b.target = ""
		b.victim = null
		b.committed = goal
		b.left = 1.28
		b.flank_until = _time+3.4


func _approach(b:Bear,delta:float,player:Node3D,opened:Dictionary) -> void:
	if route_name=="last" and b.kind=="old_red" and not b.challenged:
		if b.global_position.distance_squared_to(player.global_position)>22. and _can_swipe(b,player,11.6,false):
			_brace(b,player.global_position,true)
			return
	if worksite and route_name=="cove" and worksite.forage.flee(b,delta,paths): return
	if worksite and route_name=="flats" and not b.snagged and b.kind!="old_red":
		var away: Vector3 = worksite.vent(b.global_position)
		if not away.is_zero_approx():
			b.snagged=true
			b.startle(away)
			return
	if (is_instance_valid(escort) or convoy or b.crossed or worksite) and _time < b.provoked_until and _can_swipe(b,player,8.0,false):
		if _can_swipe(b,player,2.55): _attack(b,"player",player.global_position)
		else: _pursue(b,player,delta)
		return
	if _raid(b,delta,player): return
	if b.id == _chaser and is_instance_valid(escort):
		if b.global_position.distance_squared_to(escort.global_position) < 16.0: b.route.clear()
		if _follow_route(b,delta) or _pursue_person(b,escort,player,delta): return
	if convoy:
		_crossing_approach(b, delta, player, opened)
		return
	if (hunt or b.assignment=="ice") and _follow_route(b, delta):
		return
	var open:=_open(opened,b.post)
	var at:=b.global_position
	var normal:Vector3=FACING[b.post]
	var depth:float=(at-_post(b.post)).dot(normal)
	if not hunt and b.post == "river" and river_traps > 0 and depth < 5.2 and not b.snagged and not b.crossed:
		b.snagged = true
		river_traps -= 1
		_impact(b, 30, at - normal, at + Vector3.UP * b.size * 0.55, true, false)
		trapped.emit(at)
		return
	if b.crossed and is_instance_valid(watch) and _time >= b.break_until:
		var civilian: Node3D = watch.exposed(b.post, at, _engaged)
		if civilian and _pursue_person(b, civilian, player, delta):
			_engaged[civilian.get_instance_id()] = true
			return
	if hunt or (b.crossed and _open(opened, "storehouse")):
		if b.kind == "old_red" and hunt and b.charge_rest <= 0.0 and at.distance_squared_to(player.global_position)>22.0 and _can_swipe(b,player,10.6,false):
			# Pick one line in open ground. No retargeting when the player moves.
			_brace(b,player.global_position,false)
			return
		if _can_swipe(b, player, 3.5 * b.size + 1.15):
			_attack(b, "player", player.global_position)
		else:
			_pursue(b, player, delta)
		return
	if open and depth<-.48:b.crossed=true
	# Rifle lanes remain open outside the palisade. A watchkeeper who goes out there can draw a bear off the post.
	if (not open or b.slot == 0) and _can_swipe(b,player,3.5*b.size+1.15):
		_attack(b,"player",player.global_position)
		return
	if not open and not b.crossed:
		var stance:=_front_stance(b,1.23*b.size+.24)
		if at.distance_squared_to(stance)<pow(1.12*b.size+.48,2):
			_attack(b,"post",_front_stance(b,0))
		else:b.travel_to(stance,b.pace,delta)
		return
	if not b.crossed:
		b.travel_to(_front_stance(b,-1.37),b.pace,delta)
		return
	var crew_at:Vector3=_crew.get(b.post,_post(b.post)-normal*2.5)
	if not is_instance_valid(watch) and not bool(_crew_cleared.get(b.post,false)):
		if at.distance_squared_to(crew_at)<6.5:
			_attack(b,"crew",crew_at)
		else:b.travel_to(crew_at,b.pace,delta)
		return
	# The river lane comes off a narrow bridge and passes the winch on its south. Turn inland only after the gate.
	if b.post=="river" and at.x>_post("river").x-4.2:
		var landing:=_post("river")-normal*4.45+Vector3.FORWARD*.42
		b.travel_to(landing,b.pace,delta)
		return
	if b.kind == "cub" and _can_swipe(b, player, 4.1):
		_attack(b, "player", player.global_position)
		return
	# The bridge path meets the north wall. Sending both groups to the
	# south door traps the river group between the bell and the building.
	var offset := (b.slot % 3 - 1) * 0.74
	var goal := _store + Vector3(offset, 0.0, 0.0)
	if b.post == "river":
		goal = _store + Vector3(offset + 0.41, 0.0, -2.26)
	if at.distance_squared_to(goal) < pow(1.83 * b.size + 0.38, 2):
		_attack(b,"store",goal)
	else:b.travel_to(goal,b.pace,delta)

func _hurt_keeper(b: Bear, player: Node3D) -> void:
	hit_direction = b.global_position - player.global_position
	hit_direction.y = 0.0
	if hit_direction.is_zero_approx(): hit_direction = -b.aim
	damaged_player.emit(b.damage)

func _contact(b:Bear,player:Node3D,opened:Dictionary) -> void:
	var feet:=b.global_position
	var force := int(BARRIER_ATTACKS[b.kind].force) + (_old_scars * 3 if b.kind == "old_red" else 0)
	match b.target:
		"person":
			var victim := b.victim
			if not is_instance_valid(victim): return
			if victim != escort and (not b.crossed or not is_instance_valid(watch) or not watch.vulnerable(victim,b.post)): return
			var point := victim.global_position
			if _blocks(b, player, b.committed):
				_hurt_keeper(b,player)
				return
			if point.distance_to(b.committed) > 1.34 or feet.distance_to(point) > 1.58*b.size + 0.7: return
			if not _visible_line(feet + Vector3.UP*0.85, point + Vector3.UP, "", victim): return
			var key := victim.get_instance_id()
			if _time < _safe_until.get(key, 0.0): return
			_safe_until[key] = _time + (3.6 if convoy else 2.6)
			b.break_until = _time + 4.4
			_consider_at = 0.0
			struck_person.emit(victim, b.kind)
		"cargo":
			# A lunge commits to its start point. A moving wagon can escape it.
			if worksite and worksite.cargo.distance_to(b.committed)<1.2 and feet.distance_to(worksite.cargo)<2.22 and _exposed(b,worksite.cargo):
				if route_name=="cove" and worksite.steal(b): return
				worksite.strike(13 if b.kind=="cub" else 22)
		"player":
			var to:=player.global_position-feet
			to.y=0
			if _can_swipe(b,player,1.56*b.size+.66) and (to.is_zero_approx() or to.normalized().dot(b.aim)>.40):
				if b.kind != "cub":
					knockback.emit(b.aim * (5.7 if b.kind == "old_red" else 2.9))
				_hurt_keeper(b,player)
		"sled":
			if not convoy or delivery_safe:
				return
			var closest := convoy.global_position
			closest.x += clampf(feet.x - closest.x, -1.35, 1.35)
			if feet.distance_to(closest) < 1.96 and _visible_line(feet + Vector3.UP * 0.7, closest + Vector3.UP * 0.7, "sled"):
				struck_post.emit("sled", 12 if b.kind=="cub" else 24)
		"post":
			if not _open(opened,b.post) and feet.distance_to(b.committed)<1.66*b.size+.70 and _visible_line(feet+Vector3.UP*.78,b.committed+Vector3.UP*.78,b.post):
				struck_post.emit(b.post, force)
		"crew":
			if feet.distance_to(_crew.get(b.post,b.committed))<2.5 and b.crossed and not _crew_cleared.get(b.post,false):
				_crew_cleared[b.post]=true
				injured_crew.emit(b.post)
		"store":
			if feet.distance_to(b.committed) < 1.93 * b.size + 0.72:
				struck_post.emit("storehouse", force)

func _drive(b: Bear, delta: float, player: Node3D) -> void:
	# The shoulder follows the same collision body as the animal. Stop on
	# contact rather than sliding around an obstacle or damaging twice.
	var before := b.global_position
	var left := (b.committed - before).dot(b.aim)
	if left > 0.10:
		var speed := clampf(sqrt(2.0*25.0*left), 1.6, RUN_SPEED)
		b.travel_to(b.committed, speed, delta, false)
	var to := player.global_position - b.global_position
	to.y = 0
	var hit := to.dot(b.aim) >= -0.18 and absf(to.cross(b.aim).y)<1.25 and _can_swipe(b,player,2.0)
	var blocked := (b.global_position - before).dot(b.aim) < 0.13*delta and left > 0.15
	if not hit and not blocked and left>0.10 and b.left>0: return
	b.stop()
	b.state = "recover"
	b.left = 1.38 if hit else 2.16
	if hit:
		knockback.emit(b.aim * 5.7)
		_hurt_keeper(b,player)
	skidded.emit(b.global_position, blocked and not hit)

func _step(b:Bear,delta:float,player:Node3D,opened:Dictionary) -> void:
	b.left-=delta
	b.charge_rest = maxf(0.0, b.charge_rest - delta)
	match b.state:
		"approach":_approach(b,delta,player,opened)
		"flank":
			b.travel_to(b.committed, b.pace, delta)
			var to := player.global_position - b.global_position
			b.pelt.head_lead = clampf(wrapf(atan2(-to.x,-to.z) - b.rotation.y,-PI,PI),-0.8,0.8)
			if b.left <= 0.0 or b.global_position.distance_squared_to(b.committed) < 0.19 or to.length_squared() < 2.56:
				b.state = "approach"
		"brace":
			b.settle_impact(delta)
			var display := b.warning_time>TELL
			var fraction := 1.-b.left/b.warning_time
			if display:
				# He watches the keeper on the way up. Once the paws
				# begin to fall the line is locked, even after a dodge.
				var to := player.global_position-b.global_position
				to.y = 0.
				if b.left>TELL and to.length_squared()>4.:
					var follow := b.aim.signed_angle_to(to.normalized(),Vector3.UP)
					b.aim = b.aim.rotated(Vector3.UP,clampf(follow,-1.13*delta,1.13*delta))
					b.committed = b.global_position+b.aim*(to.length()+2.6)
				b.rear(b.aim,delta)
				b.pelt.set_pose("challenge",fraction)
				if b.left<=.19 and b.left+delta>.19:
					b.stamp()
					stamped.emit(b.global_position)
			else:
				b.face(b.aim,delta*5.4)
				b.pelt.set_pose("plant",smoothstep(0.0,.72,fraction))
			var call := TELL if display else .72
			if b.left<=call and b.left+delta>call: _clear_run(b)
			if b.left<=0:
				b.state="drive"
				b.left=1.8
		"drive": _drive(b,delta,player)
		"recover":
			b.pelt.set_pose("stagger", smoothstep(0.12,1.2,b.left))
			if b.left<=0: b.state="approach"
		"warn":
			b.settle_impact(delta)
			b.face(b.aim,delta*5.4)
			b.pelt.set_pose("windup",1.-maxf(0,b.left)/b.warning_time)
			if b.left<=0:
				b.state="lunge"
				b.left=.48
		"lunge":
			if b.left > 0.12:
				var charge := float(BARRIER_ATTACKS[b.kind].speed) if b.target in ["post", "store"] else 2.20
				if b.target == "player":
					charge = 3.65 if b.kind == "old_red" else (2.7 if b.kind == "grizzly" else 2.35)
				var reach := b.committed - b.aim * 1.08 * b.size
				if (reach - b.global_position).dot(b.aim) > 0.05:
					b.travel_to(reach, b.pace * charge, delta, false)
				else:
					b.stop()
			b.pelt.set_pose("attack",smoothstep(.02,.355,.48-b.left))
			if b.left<=.076:
				b.state="rest"
				b.left = (float(BARRIER_ATTACKS[b.kind].recovery) if b.target in ["post", "store"] else 1.38) + float(b.slot % 4) * 0.21
				b.stop()
				_contact(b,player,opened)
		"stagger":
			b.settle_impact(delta)
			b.pelt.set_pose("stagger", minf(1.0, b.left * 4.0))
			if b.left <= 0.0: b.state = "approach"
		"feed":
			b.pelt.set_pose("feed")
			if b.left<=0: b.state="approach"
		"rest":
			b.pelt.set_pose("idle")
			if b.left<=0:b.state="approach"

func _physics_process(delta:float) -> void:
	# Let the final fallen bear finish moving even when the night has moved into the repair break.
	for b in bears:
		if b.state!="fallen":continue
		b.settle(delta)

func _separate() -> void:
	for b in bears:
		b.shove=Vector3.ZERO
		if b.hp<=0:continue
		for other in bears:
			if other == b or other.state == "out": continue
			var away:=b.global_position-other.global_position
			away.y=0
			var squared:=away.length_squared()
			var clearance := (b.size + other.size) * (0.70 if other.state == "fallen" else 0.81)
			if squared<clearance*clearance and squared>.0001:
				var dist:=sqrt(squared)
				b.shove+=away/dist*(1.-dist/clearance)*1.62

func advance(delta:float,player:Node3D,opened:Dictionary) -> void:
	_time += delta
	if not _queued.is_empty() and _time >= _retry_at:
		var delayed: Array = _queued.pop_front()
		spawn_wave([delayed[0]],[delayed[1]])
	_read_pack(player)
	if is_instance_valid(watch):
		# Keep each retreating villager in one encounter at a time.
		_engaged.clear()
		for key in _safe_until:
			if _time < _safe_until[key]: _engaged[key] = true
		for b in bears:
			if b.hp > 0 and b.state in ["warn","lunge"] and b.target=="person" and is_instance_valid(b.victim):
				_engaged[b.victim.get_instance_id()] = true
	_voice_wait = maxf(0, _voice_wait-delta)
	_step_wait = maxf(0,_step_wait-delta)
	_crowd_time-=delta
	if _crowd_time<=0:
		_crowd_time=.13
		_separate()
	var camera:=get_viewport().get_camera_3d()
	var eye:=camera.global_position if camera else player.global_position+Vector3.UP*1.60
	for b in bears:
		if b.hp<=0:continue
		if worksite and route_name=="flats": worksite.wade(b)
		_step(b,delta,player,opened)
		if b.state=="out":continue
		var on_screen:=not camera or camera.is_position_in_frustum(b.global_position+Vector3.UP*b.size)
		var before := b.pelt._foot_load
		var range_sq := b.global_position.distance_squared_to(eye)
		b.pelt.tick_pose(delta,eye,on_screen,range_sq<22.)
		if b.challenged: b.follow_shoulders()
		if range_sq>116 or _step_wait>0 or b.pelt._speed<.75: continue
		for paw in 2:
			if before[paw]>.84 or b.pelt._foot_load[paw]<.93: continue
			_step_wait=.17
			paw_step.emit(b.global_position,b.size,b.ice_run or b.assignment=="ice")
			break

func _impact(b: Bear, amount: int, origin: Vector3, contact: Vector3, stagger := false, direct := true) -> void:
	b.hit(amount, origin, contact, stagger)
	hit.emit(contact, b.kind, b.hp)
	if direct:
		b.provoked_until = _time + 3.6
		_consider_at = 0.0
		self.confirmed.emit(contact, float(b.hp)/maxi(1,b.initial_hp))
	if b.hp==0:defeated.emit(b.id,b.kind)

func shoot(from:Vector3,dir:Vector3,reach:float,amount:int) -> bool:
	var forward:=dir.normalized()
	if forward.is_zero_approx() or amount<=0:return false
	var nearest:Bear
	var best:=reach
	for b in bears:
		if b.hp<=0:continue
		var origin:=b.pelt.to_local(from)
		var ray:Vector3=b.global_basis.inverse()*forward/b.size
		var t:=b.pelt.shape.entry(origin,ray,best)
		if t<best:
			best=t
			nearest=b
	if nearest==null or not _visible_line(from,from+forward*best):return false
	_impact(nearest, amount, from, from + forward * best)
	return true

func _sweep(from:Vector3,dir:Vector3,reach:float,degrees:float) -> Bear:
	var forward:=dir.normalized()
	var nearest:Bear
	var best:=reach*reach
	for b in bears:
		if b.hp<=0:continue
		var target:=b.global_position+Vector3.UP*1.11*b.size
		var diff:=target-from
		var d:=diff.length_squared()
		if d<best and forward.dot(diff.normalized())>=cos(deg_to_rad(degrees)) and _visible_line(from,target):
			best=d
			nearest=b
	return nearest

func strike(from:Vector3,dir:Vector3,radius:float,amount:int) -> bool:
	if amount<=0:return false
	var forward := dir.normalized()
	var sweep := forward.cross(Vector3.UP).normalized()
	var target: Bear
	var distance := radius
	var contact := Vector3.ZERO
	var clean := false
	for angle: float in [0.0, 12.0, -12.0, 23.0, -23.0, 34.0, -34.0]:
		var stroke := (forward + sweep * tan(deg_to_rad(angle)) - Vector3.UP * 0.09).normalized()
		for b in bears:
			if b.hp <= 0:
				continue
			var origin := b.pelt.to_local(from)
			var ray := b.global_basis.inverse() * stroke / b.size
			var depth := b.pelt.shape.entry(origin,ray,distance)
			if depth < distance and _visible_line(from, from + stroke * depth):
				distance = depth
				contact = from + stroke * depth
				clean = absf(angle) <= 23.0 and depth <= radius * 0.88
				target = b
	if not target:
		return false
	_impact(target, amount if clean else roundi(amount * 0.68), from, contact, clean)
	return true

func closest_in_cone(from:Vector3,dir:Vector3,distance:float,angle_degrees:float) -> Vector3:
	var b:=_sweep(from,dir,distance,angle_degrees)
	return b.global_position+Vector3.UP*1.11*b.size if b else Vector3.INF
