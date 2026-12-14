extends Node3D
## One actor for each name the round assigned. Workers are children of the night,
## so pause, retry and leaving the island apply to bodies and props together.

const Crew := preload("res://characters/visuals/crew.gd")
const Sculpt := preload("res://characters/visuals/mesh.gd")
const Prints := preload("res://outpost/bootprints.gd")
const STORE := preload("res://raids/night/storehouse.gd").ENTRY
const POSTS := ["gate", "river"]
# Leave the centre of both openings clear. The back ranks shore up the adjacent
# palisade. Both river workers step out of the central lane on opposite banks.
const STATIONS := {
	"gate": [Vector3(-1.22,0,9.29), Vector3(1.22,0,9.29), Vector3(-2.68,0,9.22),
		Vector3(2.68,0,9.22), Vector3(-3.54,0,9.22), Vector3(3.54,0,9.22)],
	"river": [Vector3(11.91,0,1.18), Vector3(11.91,0,2.87), Vector3(10.93,0,0),
		Vector3(10.93,0,3.99), Vector3(10.93,0,-0.85), Vector3(10.93,0,4.90)]
}

class Worker:
	var actor: Crew
	var body: AnimatableBody3D
	var role: String
	var slot: int
	var site: Vector3
	var source: Vector3
	var shelter: Vector3
	var cargo: Node3D
	var delivery := 0
	var time := 0.0
	var speed := 0.0
	var startled := 0.0
	var labour := 0.0
	var hurt := false
	var lost := false
	var retreat := false
	var stagger := 0.0
	var foot := 0
	var windup := 0.0
	var taking_cover := false
	var arrival: Array[Vector3] = []

var members := {}
var _round
var _pack
var _player: Node3D
var _floor := PhysicsRayQueryParameters3D.new()
var _grain := ShaderMaterial.new()
var _tracks := Prints.new()


func begin(night: Node3D) -> void:
	_round = night.round
	_pack = night.pack
	_pack.watch = self
	_player = night._player
	_floor.collision_mask = 1
	_grain.shader = preload("res://story/crossing/surface.gdshader")
	_grain.set_shader_parameter("boards",preload("res://assets/textures/timber.jpg"))
	add_child(_tracks)
	for role: String in ["gate", "river", "supply"]:
		var names: Array = _round._crew_members.get(role, [])
		for index in mini(names.size(), 6):
			var id: String = names[index]
			if _round.roster.get(id, 0) >= 2 or members.has(id):
				continue
			var w := Worker.new()
			w.role = role
			w.slot = index
			if night.returning.has(id):
				w.actor = night.returning[id]
				w.actor.reparent(self)
				w.actor.recovery = null
				w.actor.watch_pack(Vector3.INF,false)
				# The lodge blocks a direct run to either entrance.
				var x := -5.68 if role=="gate" else -6.38
				w.arrival.assign([Vector3(x,0,-8.89 if role=="gate" else -9.57),Vector3(x,0,-0.05),Vector3(-1.78,0,.54)])
				if role=="river": w.arrival.append(Vector3(8.15,0,1.63))
			else:
				w.actor = Crew.new()
				w.actor.name = id
				w.actor.identity = id
				w.actor.role = "runner" if role == "supply" else "wall"
				add_child(w.actor)
			w.body = w.actor.get_node("VillagerBody")
			w.body.collision_layer = 4
			# Different stances at rest, even for workers sharing an assignment.
			w.actor._cycle = fposmod(0.31 * members.size(), 1.0)
			w.actor._clock = 0.63 * members.size()
			w.actor._exhale = 0.52 + fposmod(1.39 * members.size(), 2.8)
			w.foot = int(w.actor._cycle >= 0.5)
			_station(w)
			members[id] = w
	_round.crew_hurt.connect(_hurt)
	_round.impact.connect(_impact)
	advance(0.0)


func _station(w: Worker) -> void:
	var n := w.slot
	var side := -1.0 if n % 2 == 0 else 1.0
	if w.role == "supply":
		# The storehouse opens to the south. Use its east wall for river runs.
		var row := floori(n * 0.5)
		if side < 0:
			w.source = STORE + Vector3(-0.86 + 0.85 * row, 0, 0.40)
			w.site = Vector3(1.75 + row, 0, 7.88)
			w.shelter = Vector3(2.44 - 0.70 * row, 0, 3.46)
		else:
			w.source = Vector3(4.05 + 0.91 * row, 0, 3.28)
			w.site = Vector3(7.77 + 0.80 * row, 0, 2.52 - 0.65 * row)
			w.shelter = Vector3(3.70 + row * 0.80, 0, 0.34)
		w.actor.position = w.source
		w.actor.rotation.y = PI if side < 0 else -PI/2
		w.time = -0.36 * n
	else:
		w.site = STATIONS[w.role][n]
		var along := Vector3.BACK if w.role == "gate" else Vector3.RIGHT
		if w.arrival.is_empty():
			w.actor.rotation.y = PI if w.role == "gate" else -PI/2
			w.actor.position = w.site - along * (1.29 if n < 2 else 0.46)
		w.time = -fposmod(0.39 * n, 0.91)
		w.shelter = Vector3(side * (1.07 + floori(n * 0.5) * 0.83), 0, 4.34)
		if w.role == "river":
			w.shelter = Vector3(6.24 + floori(n * 0.5) * 0.74, 0, 0.12 if side < 0 else 5.73)
		if n < 2 and w.arrival.is_empty():
			_carry(w)
		w.labour = 3.45 + n * 0.19
	w.actor.position.y = _ground(w.actor.position)


func _ground(at: Vector3) -> float:
	_floor.from = at + Vector3.UP * 0.32
	_floor.to = at - Vector3.UP * 0.32
	var hit := get_world_3d().direct_space_state.intersect_ray(_floor)
	return hit.position.y + 0.012 if not hit.is_empty() else 0.012


func _carry(w: Worker) -> void:
	w.cargo = Sculpt.joint(w.actor.cargo_socket(), Vector3.ZERO, "Load")
	var mesh := Sculpt.new()
	var crate := w.role == "supply"
	var span := 0.58 if crate else 1.35
	var height := 0.18 if crate else 0.15
	var depth := 0.27 if crate else 0.18
	mesh.box(w.cargo, Vector3.ZERO, Vector3(span,height,depth), Color("#916e51"))
	for side: float in [-1,1]:
		mesh.box(w.cargo, Vector3(side*span*0.43,0,0), Vector3(0.033,height+0.008,depth+0.009), Color("#534335"))
		for y: float in [-0.052, 0.052]:
			mesh.box(w.cargo, Vector3(side*span*0.43,y,depth*0.5+0.005), Vector3(0.013,0.013,0.006), Color("#c5b48e"))
	if crate:
		mesh.box(w.cargo, Vector3(0,0.092,0), Vector3(span+0.01,0.015,depth+0.01), Color("#b18257"))
		for angle: float in [0.0, PI/2]:
			mesh.box(w.cargo, Vector3(0,0,-0.137), Vector3(0.11,0.033,0.006), Color("#eee5cf"), Vector3(0,0,angle))
	mesh.bake()
	w.cargo.get_node("Mesh").material_override = _grain
	w.actor.set_pose("carry")


func _release(w: Worker, mount: bool) -> void:
	if not w.cargo: return
	var parcel := w.cargo
	w.cargo = null
	parcel.reparent(self)
	var end := parcel.position
	var stop_yaw := parcel.rotation.y
	var drop := not mount or w.role == "supply"
	var duration := 0.34
	if drop:
		end.y = _ground(end) + 0.10 + (0.192 * w.delivery if mount else 0.0)
		duration = sqrt(2 * absf(end.y - parcel.position.y) / 9.8)
		stop_yaw += 0.08
	elif w.role == "gate":
		end = Vector3(w.site.x, 1.108, 9.76)
		stop_yaw = PI
	else:
		end = Vector3(12.33, 1.052, w.site.z)
		stop_yaw = -PI/2
	var shift := create_tween().set_parallel(true)
	shift.tween_property(parcel,"position",end,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if drop else Tween.EASE_OUT)
	shift.tween_property(parcel,"quaternion",Quaternion(Vector3.UP, stop_yaw),duration)
	if not drop: parcel.add_to_group("watch_plank_" + w.role)


func brace(post: String) -> void:
	for w: Worker in members.values():
		if w.role == post and not w.retreat:
			w.labour = 1.40
			w.startled = 0.0
			w.windup = fposmod(w.slot * 0.27, 0.54)


func _impact(post: String, damage: int) -> void:
	if post not in POSTS: return
	if _round.health[post] == 0:
		for plank: Node3D in get_tree().get_nodes_in_group("watch_plank_" + post):
			if not is_ancestor_of(plank): continue
			var fall := create_tween().set_parallel(true)
			fall.tween_property(plank,"position:y",0.103,0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			fall.tween_property(plank,"rotation:x",1.57,0.45)
			plank.remove_from_group("watch_plank_" + post)
	for w: Worker in members.values():
		if w.role != post or w.retreat: continue
		if damage > 0:
			w.startled = 0.58 + 0.09 * w.slot
		elif damage < -1:
			w.labour = 1.12


func _hurt(id: String, lost: bool) -> void:
	if not members.has(id): return
	var w: Worker = members[id]
	_release(w, false)
	w.retreat = true
	w.lost = lost
	w.hurt = true
	w.stagger = 1.12
	w.body.collision_layer = 0
	w.actor.set_pose("injured")
	w.actor.set_motion(0.0)
	w.speed = 0.0


func advance(delta: float) -> void:
	for w: Worker in members.values():
		w.time += delta
		var foot := int(w.actor._cycle >= 0.5)
		if foot != w.foot and w.speed > 0.3:
			_tracks.plant(w.actor, foot)
		w.foot = foot
		if w.role == "supply":
			if _round.storehouse_health <= 0 or not _round.broken_posts.is_empty():
				w.retreat = true
		elif _round.health[w.role] <= 0:
			# The lookout backs away from the opening until relieved or rescued.
			# Others leave immediately, rather than waiting in a broken barrier.
			if w.slot != 0 or w.role in _round._attacked_posts:
				w.retreat = true
		if w.retreat:
			w.actor.watch_pack(Vector3.INF,false)
			_retire(w,delta)
		elif w.role == "supply":
			_run_supplies(w,delta)
		else:
			_hold(w,delta)
	for post: String in POSTS:
		var names: Array = _round._crew_members.get(post,[])
		var lead: Worker = members.get(names[0]) if not names.is_empty() else null
		if lead != null and not lead.retreat:
			_pack.set_crew(post,lead.actor.global_position)
		else:
			_pack.clear_crew(post)


func vulnerable(person: Node3D, post: String) -> bool:
	var w: Worker = members.get(person.identity)
	if not w or w.actor != person or w.lost or _round.health[post] > 0: return false
	if w.role != post and w.role != "supply": return false
	return not w.retreat or w.actor.position.distance_squared_to(w.shelter) > 0.36


func exposed(post: String, at: Vector3, engaged: Dictionary) -> Node3D:
	var nearest: Node3D
	var best := 42.25
	for w: Worker in members.values():
		var d := at.distance_squared_to(w.actor.global_position)
		if d < best and not engaged.has(w.actor.get_instance_id()) and vulnerable(w.actor, post):
			best = d
			nearest = w.actor
	return nearest


func _hold(w: Worker, delta: float) -> void:
	if not w.arrival.is_empty():
		var marker: Vector3 = w.arrival[0]
		var onward := w.arrival[1] if w.arrival.size()>1 else Vector3.INF
		var speed := 2.58
		if w.role=="river":
			speed = 3.27
			var leader: Worker = members.get("Iven")
			if leader and leader!=w and not leader.retreat:
				var gap := leader.actor.position - w.actor.position
				if gap.dot(marker - w.actor.position)>0.:
					speed = minf(speed,sqrt(maxf(0.,13.*(gap.length()-.87))))
		var reached := _walk(w,marker,speed,delta,onward)
		if w.speed<.05 and not reached and not w.cargo: w.actor.set_pose("idle")
		if reached or w.actor.position.distance_squared_to(marker)<.06:
			# Coming within reach of the keeper is enough to hand something
			# over, but not enough to cut a corner through the lodge.
			if w.arrival.size()>1 and not w.actor.passing.clears(w.actor,w.actor.global_position,w.arrival[1]):
				return
			w.arrival.pop_front()
			if marker.z>0 and not w.cargo: _carry(w)
		return
	if w.time < 0: return
	w.labour = maxf(0.0, w.labour-delta)
	w.startled = maxf(0.0, w.startled-delta)
	w.windup = maxf(0.0, w.windup-delta)
	var outward := Vector3.BACK if w.role == "gate" else Vector3.RIGHT
	# Measure the approach to the post, so stepping back cannot cancel the alarm.
	var hazard := Vector3.INF
	var nearest := 100.0
	for bear in _pack.bears:
		if bear.hp <= 0 or bear.post != w.role: continue
		var gap: float = bear.global_position.distance_squared_to(w.site)
		if gap < nearest:
			nearest = gap
			hazard = bear.global_position
	var limit := 7.5 if w.taking_cover else 4.8 + 0.47*w.slot
	w.taking_cover = nearest < limit*limit or _round.health[w.role] <= 0
	var danger := w.taking_cover
	var close := hazard.distance_squared_to(w.actor.position) < 7.6
	w.actor.watch_pack(hazard, not w.cargo and (w.startled>0 or close))
	var destination := w.site
	if danger:
		destination -= outward * (1.76 if w.slot < 2 else 0.68)
		if w.role == "river" and w.slot < 2:
			# Stand between the winch and the fence. Keep the approach clear.
			destination.x = 10.88
			destination.z = 0.72 if w.slot == 0 else 3.28
		if w.role == "gate" and w.slot < 2:
			destination.x *= 1.29
	if not _walk(w, destination, 2.46 if danger else 1.62, delta):
		return
	var warning := hazard.is_finite() and not danger and w.slot == 0 and not w.cargo
	_face(w, hazard - w.actor.position if (warning or danger) and hazard.is_finite() else outward, delta)
	if w.cargo:
		_release(w, not danger)
	if w.startled > 0.0:
		w.actor.set_pose("alarm",w.startled)
	elif warning:
		w.actor.set_pose("alarm",0.86)
	elif not danger and w.windup <= 0.0 and (w.labour > 0.0 or _round.health[w.role] < _round.max_health[w.role]):
		w.actor.set_pose("brace")
	else:
		w.actor.set_pose("idle")


func _run_supplies(w: Worker, delta: float) -> void:
	if w.time < 0: return
	var outbound: bool = w.delivery < _round.wave_number
	if outbound and not w.cargo:
		if not _walk(w,w.source,2.6,delta): return
		_carry(w)
		w.time = -0.42
		return
	var destination := w.site if outbound else w.source
	if _walk(w, destination, 2.46 if outbound else 2.82, delta):
		if outbound:
			_release(w, true)
			w.actor.set_pose("offer")
			w.delivery += 1
			w.time = -0.55
		else:
			_face(w,w.site-w.source,delta)
			w.actor.set_pose("idle")


func _retire(w: Worker, delta: float) -> void:
	w.body.collision_layer = 0
	_release(w,false)
	w.stagger = maxf(0.0,w.stagger-delta)
	if w.lost or w.stagger > 0:
		w.actor.set_pose("injured")
		return
	var target := w.shelter
	if w.role == "river" and w.slot == 1 and w.actor.position.z < 3.82:
		# Round the winch from the south without cutting through the player.
		target = Vector3(10.74, 0, 3.92)
	elif w.role == "supply" and w.slot % 2 == 0 and w.actor.position.x > 2.69:
		target = Vector3(2.6, 0, 6.72)
	if _walk(w, target, 1.17 if w.hurt else 3.87, delta):
		w.actor.set_pose("injured" if w.hurt else "idle")
		_face(w, w.site-w.actor.position, delta)


func _walk(w: Worker, destination: Vector3, speed: float, delta: float, onward := Vector3.INF) -> bool:
	var person := w.actor
	destination = person.passing.approach(person,destination,_player.global_position,onward)
	var offset := destination - person.position
	offset.y = 0.0
	var distance := offset.length()
	if distance < 0.042:
		w.speed = 0.0
		person.set_motion(0.0)
		return not person.passing.diverted
	var heading := offset / distance
	_face(w, heading, delta)
	var turn := smoothstep(-0.08,0.77,-person.basis.z.dot(heading))
	w.speed = move_toward(w.speed, minf(speed, sqrt(12.0 * distance))*turn, delta*8.3)
	var next := person.position + heading * minf(distance,w.speed*delta)
	var player := _player.global_position
	if next.distance_squared_to(player) < 0.47 and next.distance_squared_to(player) < person.position.distance_squared_to(player):
		w.speed = 0.0
	else:
		next.y = _ground(next)
		person.position = next
	person.set_motion(w.speed)
	if w.cargo: person.set_pose("carry")
	elif w.hurt: person.set_pose("limp")
	elif w.retreat: person.set_pose("flee")
	else: person.set_pose("walk")
	return false


func _face(w: Worker, direction: Vector3, delta: float) -> void:
	w.actor.rotation.y = lerp_angle(w.actor.rotation.y, atan2(-direction.x, -direction.z), 1.0-exp(-9.4*delta))
