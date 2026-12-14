extends CharacterBody3D
## An upright collision body carries the deforming animal, so a flinch never pushes it through cover.
signal landed(at: Vector3, mass: float)
var initial_hp := 0
const Pelt:=preload("res://raids/night/pack/pelt.gd")
var pelt:=Pelt.new()
var id:=0
var kind:="cub"
var post:="gate"
var slot:=0
var hp:=0
var size:=1.
var pace:=3.
var damage:=10
var state:="out"
var left:=0.
var target:=""
var committed:=Vector3.ZERO
var charge_rest := 0.0
var challenged := false
var flank_until := 0.0
var warning_time := 0.0
var victim: Node3D
var aim:=Vector3.FORWARD
var crossed:=false
var snagged := false
var route: Array[Vector3] = []
var assignment := ""
var provoked_until := 0.0
var break_until := 0.0
var ice_run := false
var sway_side:=1.
var shove:=Vector3.ZERO
var _shape:=CapsuleShape3D.new()
var _body:=CollisionShape3D.new()
var _dust:=CPUParticles3D.new()
var _blood := CPUParticles3D.new()
var _stain := MeshInstance3D.new()
var _fall_age := 0.0
var _fall_side := 1.0
var _fall_velocity := Vector3.ZERO
var _momentum := Vector3.ZERO
var _impact_velocity := Vector3.ZERO
var _coast := preload("res://world/footing.gd").new()
var _floor_tick:=0.
var _floor_y := INF
var _probe := PhysicsRayQueryParameters3D.new()
var _accel:=0.
var _blocked:=0.
var _detour:=Vector3.ZERO
var _detour_time:=0.

const Contact := preload("res://raids/night/contact.gd")

func _ready() -> void:
	motion_mode=MOTION_MODE_FLOATING
	_probe.collision_mask = 1 | _coast.STEP
	_body.shape=_shape
	_body.rotation.x=PI*.5
	add_child(_body)
	add_child(pelt)
	add_child(_dust)
	_dust.emitting=false
	_dust.one_shot=true
	_dust.explosiveness=.94
	_dust.amount=16
	_dust.lifetime=.32
	_dust.local_coords=false
	_dust.gravity=Vector3(0,-7,0)
	_dust.direction=Vector3.UP
	_dust.spread=81
	_dust.initial_velocity_min=1.1
	_dust.initial_velocity_max=3.1
	_dust.scale_amount_min=.5
	_dust.scale_amount_max=1.15
	var flake:=BoxMesh.new()
	flake.size=Vector3(.061,.026,.047)
	flake.material = Contact.particle(Color("#d8e1e6"))
	_dust.mesh=flake
	_blood.emitting = false
	_blood.one_shot = true
	_blood.amount = 17
	_blood.lifetime = 0.28
	_blood.gravity = Vector3.DOWN * 12.0
	_blood.explosiveness = 1.0
	_blood.spread = 48.0
	_blood.local_coords = false
	_blood.initial_velocity_min = 1.1
	_blood.initial_velocity_max = 2.7
	_blood.scale_amount_min = 0.42
	var drop := SphereMesh.new()
	drop.radial_segments = 5
	drop.rings = 2
	drop.radius = 0.019
	drop.height = 0.045
	drop.material = Contact.particle(Color("#531f24"))
	_blood.mesh = drop
	add_child(_blood)
	var patch := PlaneMesh.new()
	patch.size = Vector2(0.52, 0.76)
	var soaked := ShaderMaterial.new()
	soaked.shader = preload("res://raids/night/pack/stain.gdshader")
	patch.material = soaked
	_stain.mesh = patch
	_stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stain)
	reset()

func reset() -> void:
	state="out"
	hp=0
	hide()
	victim=null
	collision_mask=0
	collision_layer=0
	_dust.emitting=false
	_blood.emitting = false
	_stain.hide()

func deploy(index:int,breed:String,front:String,rank:int,at:Vector3,look:Vector3,scars:int) -> void:
	id=index
	kind=breed
	post=front
	slot=rank
	hp=400 + 30 * scars if kind=="old_red" else (100 if kind=="grizzly" else 50)
	initial_hp = hp
	size=1.23 if kind=="old_red" else (1.04 if kind=="grizzly" else .72)
	pace=3.3 if kind=="old_red" else (3.0 if kind=="grizzly" else 3.85)
	damage=21 if kind=="old_red" else (13 if kind=="grizzly" else 8)
	_shape.radius=.44*size
	_shape.height=2.35*size
	_body.rotation.x=PI*.5
	_body.position=Vector3(0,.83*size,0)
	pelt.scale=Vector3.ONE*size
	pelt.position=Vector3.ZERO
	pelt.rotation=Vector3.ZERO
	pelt.pose_slot = index
	pelt.dress(kind,scars)
	pelt.stride_scale = clampf(size,0.72,1.28)
	pelt.weight_shift = 0.64 if kind=="cub" else (1.38 if kind=="old_red" else 1.0)
	pelt.head_lead = 0.0
	pelt._phase = fposmod(float(rank) * 0.37 + index * 0.21, 1.0)
	pelt.striking_paw = index % 2
	pelt.breath_offset = fposmod(index * 2.4, TAU)
	pelt.fallen_shadow(false)
	_floor_tick=.025*rank
	_floor_y = INF
	_dust.position = Vector3.ZERO
	collision_mask=1|2|4|8
	collision_layer=8
	global_position=at
	rotation.y=atan2(-look.x,-look.z)
	state="approach"
	left=.06*slot
	target=""
	_accel=0
	_blocked=0
	_detour_time=0
	crossed=false
	snagged = false
	route.clear()
	assignment = ""
	provoked_until = 0.0
	break_until = 0.0
	ice_run = false
	pelt.wading = 0.
	pelt.water_offset = 0.
	pelt.terrain.reset()
	charge_rest = 0.0
	challenged = false
	flank_until = 0.0
	warning_time = 0.0
	victim = null
	shove = Vector3.ZERO
	committed = at
	_impact_velocity = Vector3.ZERO
	_momentum = Vector3.ZERO
	_stain.hide()
	sway_side=-1 if rank%2==0 else 1
	show()

func face(direction:Vector3,rate:float) -> void:
	if direction.length_squared()>.0001:
		rotation.y=rotate_toward(rotation.y,atan2(-direction.x,-direction.z),rate)

func travel_to(goal:Vector3,speed:float,delta:float,use_avoidance:bool=true) -> void:
	speed *= 1.-.56*pelt.wading
	var heading:=goal-global_position
	heading.y=0
	var dist:=heading.length()
	if dist<.05:
		stop()
		return
	var desired:=heading/dist
	if use_avoidance:
		_detour_time=maxf(0,_detour_time-delta)
		if _detour_time>0:desired=(desired*.28+_detour).normalized()
		else:desired=(desired+shove.limit_length(.78)).normalized()
	var turn := wrapf(atan2(-desired.x,-desired.z)-rotation.y,-PI,PI)
	pelt.head_lead = clampf(turn,-0.58,0.58)
	var pivot := 7.6 if kind=="cub" else (4.35 if kind=="old_red" else 5.8)
	face(desired,delta*(pivot if state!="lunge" else 4.4))
	var acceleration := 57.0 if state=="lunge" else (30.0 if state=="drive" else 11.0/size)
	# On the cove ice, weight carries through the turn. Feet lose traction
	# without changing the actual body or sliding through an obstacle.
	var on_ice := ice_run and absf(global_position.x-17.72-sin(global_position.z*0.2)*0.54)<3.35
	if on_ice: acceleration *= 0.6
	var forward := -global_basis.z
	var aligning := clampf(0.5+0.5*forward.dot(desired),0.0,1.0)
	var cornering := lerpf(0.12,1.0,aligning*aligning) if use_avoidance else 1.0
	_accel=move_toward(_accel,speed*cornering,delta*acceleration)
	var direction := forward.lerp(desired,0.38).normalized() if use_avoidance else desired
	var step:=direction*minf(dist,_accel*delta)
	if on_ice and use_avoidance:
		var carried := _momentum.move_toward(step/delta,delta*6.4/size)
		step = carried.limit_length(speed)*delta
	var before:=global_position
	var hit:=move_and_collide(_coast.step(self,step))
	if hit:
		var norm:=hit.get_normal()
		if norm.y < 0.45 and desired.dot(norm) < -0.44:
			_accel *= 0.38
		var slide:=hit.get_remainder().slide(norm)
		slide.y=0
		if slide.length_squared()>.000001:move_and_collide(slide)
		if use_avoidance and norm.y<.45 and _detour_time<=0:
			_blocked+=delta
			if _blocked>.12:
				var tangent:=Vector3(-norm.z,0,norm.x).normalized()
				if absf(tangent.dot(heading.normalized()))<.16: tangent*=sway_side
				elif tangent.dot(heading)<0: tangent=-tangent
				_detour=(tangent+Vector3(norm.x,0,norm.z)*.16).normalized()
				_detour_time=.42
				_blocked=0
	else:_blocked=0
	# Capsule separation can push a bear up a neighbour. Only terrain may change elevation.
	global_position.y=before.y
	var moved:=global_position-before
	_momentum = Vector3(moved.x, 0, moved.z)/maxf(delta, .001)
	_follow_ground(delta, _momentum)
	pelt.travel(Vector2(moved.x,moved.z).length(),delta)
	pelt.set_pose("charge" if state=="lunge" else ("rush" if state in ["drive","rush"] else "walk"),1.0)

func _ground(at: Vector3) -> Dictionary:
	_probe.from = at + Vector3.UP * .36
	_probe.to = at - Vector3.UP * 1.45
	return get_world_3d().direct_space_state.intersect_ray(_probe)

func can_plant(at: Vector3) -> bool:
	var floor_hit := _ground(at)
	return not floor_hit.is_empty() and floor_hit.normal.y > .71 and absf(float(floor_hit.position.y) - at.y) < .32

func _follow_ground(delta: float, movement: Vector3) -> void:
	# Sample the next foothold at the usual cadence, then climb or descend
	# over several ticks. The body must settle on the actual ramp after a fall.
	var low_step := false
	pelt.terrain.active=maxf(pelt.terrain.active-delta,0.)
	_floor_tick -= delta
	if _floor_tick <= 0.0 or pelt.terrain.active>0.:
		_floor_tick = .12
		var at := global_position
		var sample := at if pelt.terrain.active>0. else at+(movement*.08).limit_length(.34)
		var floor_hit := _ground(sample)
		if not floor_hit.is_empty() and floor_hit.normal.y > .71 and float(floor_hit.position.y) - at.y < .28:
			_floor_y = floor_hit.position.y + .018
			low_step=bool(floor_hit.collider.collision_layer & _coast.STEP)
			if low_step or floor_hit.normal.y<.995:
				pelt.terrain.active=.46
			elif pelt.terrain.active<=0. and movement.length_squared()>1.:
				# The leading paw can cross a lip before the chest reaches it.
				var next := _ground(at + movement.normalized()*(1.12*size+.11*movement.length()))
				if not next.is_empty() and next.normal.y>.71 and absf(next.position.y-floor_hit.position.y)>.038:
					pelt.terrain.active=.45
	if is_finite(_floor_y) and absf(global_position.y - _floor_y) > .0001:
		var climb := maxf(1.65,movement.length()*.82) if low_step else 1.65
		global_position.y = move_toward(global_position.y, _floor_y, climb*delta)

func stop() -> void:
	_momentum = Vector3.ZERO
	pelt.head_lead=0.0
	_accel=0
	pelt.set_motion(0)

func plant() -> void:
	# Carry the last half-step into the brace, along the committed line only.
	_impact_velocity = aim * clampf(_momentum.dot(aim) * 0.51, 0.0, 1.75)
	stop()

func hit(amount: int, origin: Vector3, contact: Vector3, stagger: bool) -> void:
	hp = maxi(0, hp - amount)
	var direction := (contact - origin).normalized()
	var local := pelt.to_local(contact)
	var side := direction.dot(global_basis.x)
	if absf(side) < 0.20:
		side = -local.x if absf(local.x) > 0.05 else sway_side
	pelt.recoil_from(side, local.y, 1.0 - float(hp) / initial_hp)
	pelt.rumple(local,amount)
	_blood.global_position = contact
	_blood.global_basis = Basis.IDENTITY
	_blood.direction = (Vector3.UP * 0.65 - direction * 0.82 + global_basis.x * side * .25).normalized()
	_blood.restart()
	_blood.emitting = true
	if hp == 0:
		state = "fallen"
		left = 9.0
		_floor_tick = 0.0
		_fall_age = 0.0
		_fall_side = signf(side)
		pelt.fall_side = _fall_side
		_fall_velocity = (_momentum * .6 + _impact_velocity).limit_length(3.4)
		_fall_velocity += Vector3(direction.x, 0.0, direction.z) * (0.58 / size)
		pelt.set_pose("defeat")
		pelt.fallen_shadow(true)
		stop()
	elif stagger and state not in ["lunge","drive"]:
		state = "stagger"
		left = 0.22 if kind == "old_red" else 0.34
		_impact_velocity = _momentum * 0.22 + Vector3(direction.x, 0.0, direction.z) * (1.55 / maxf(size * size, 0.5))
		stop()
	elif (state in ["approach","flank"] or (state=="warn" and left>.18)) and kind != "old_red" and amount * 3 >= initial_hp:
		# A startled runner checks its stride and plants across the incoming
		# impulse. Once the pounce starts it must still finish its line.
		left = .35 if state=="warn" else .19
		state = "stagger"
		_impact_velocity = _momentum * 0.52 + Vector3(direction.x,0,direction.z) / size
		_impact_velocity += global_basis.x * signf(side) * 0.64
		stop()

func rear(direction: Vector3, delta: float) -> void:
	var lift := pelt._rise
	var bearing := wrapf(atan2(-direction.x,-direction.z)-rotation.y,-PI,PI)
	pelt.head_lead = clampf(bearing,-.72,.72)
	if lift<.001:
		face(direction,delta*5.4)
		return
	# Rotate around the loaded hind paws. Keep the physical shoulder
	# over the feet as it rises so the gap under the forelegs opens up.
	var pivot := global_basis.z*(lift*size)
	face(direction,delta*lerpf(5.4,1.04,lift))
	var shift := pivot-global_basis.z*(lift*size)
	if shift.length_squared()>.000001:
		var y := global_position.y
		move_and_collide(shift)
		global_position.y = y


func follow_shoulders() -> void:
	var lift := pelt._rise if pelt._rise>.001 else 0.
	# Load the front shoulder before the paw extends, leaving space
	# between the keeper's head and the muzzle even on a forward step.
	var lean := 0.
	if target=="player" and kind!="cub":
		var load := 1.-left/warning_time if state=="warn" else 0.
		lean = .364*smoothstep(.01,.37,maxf(load,pelt._coil+pelt._swipe))
	if lift==0. and lean==0. and _body.position.z==0.: return
	_body.rotation.x = PI*.5+lift*1.24
	_body.position = Vector3(0,.83+.72*lift,.694*lift-lean)*size


func stamp() -> void:
	_dust.position = Vector3(0,.04,-.35)*size
	_dust.restart()
	_dust.emitting = true


func startle(away: Vector3) -> void:
	stop()
	state="stagger"
	left=0.72 if kind=="grizzly" else 1.0
	_impact_velocity = away*(2.94/size)
	pelt.startle_from_light(away.dot(global_basis.x))
	_dust.restart()
	_dust.emitting=true

func settle_impact(delta: float) -> void:
	if _impact_velocity.length_squared() <= 0.01:
		if not _impact_velocity.is_zero_approx():
			_impact_velocity = Vector3.ZERO
			_floor_tick = 0.0
		elif is_finite(_floor_y) and absf(global_position.y - _floor_y) < .0001:
			return
		_follow_ground(delta, Vector3.ZERO)
		return
	var ground := global_position.y
	var hit := move_and_collide(_coast.step(self,_impact_velocity * delta))
	global_position.y = ground
	if hit:
		_impact_velocity = _impact_velocity.slide(hit.get_normal()) * 0.32
		_impact_velocity.y = 0.0
	_follow_ground(delta, _impact_velocity)
	_impact_velocity = _impact_velocity.move_toward(Vector3.ZERO, 7.8 * delta)
	if left <= 0.0: _impact_velocity = Vector3.ZERO

func settle(delta: float) -> void:
	var before := _fall_age
	_fall_age += delta
	left -= delta
	if before < .86:
		if _fall_velocity.length_squared() > .0001:
			var ground := global_position.y
			var obstacle := move_and_collide(_coast.step(self,_fall_velocity * delta))
			global_position.y = ground
			if obstacle:
				_fall_velocity = _fall_velocity.slide(obstacle.get_normal()) * .25
				_fall_velocity.y = 0.0
			_fall_velocity = _fall_velocity.move_toward(Vector3.ZERO, delta * 7.5)
		if before < .52:
			_follow_ground(delta, _fall_velocity)
		# Buckle at the knees, tip about the ribcage, then absorb the
		# shoulder impact. Rotating about the feet buried the entire flank.
		var fold := smoothstep(.02, .29, _fall_age)
		var roll := smoothstep(.11, .52, _fall_age)
		var rebound := smoothstep(.49, .61, _fall_age) * (1.0-smoothstep(.61, .79, _fall_age))
		var tilt := 1.56*roll - .093*rebound
		# The shoulders are wider than the hips. Pitch the spine as the near
		# shoulder lands so both ends of the flank rest on the ground.
		var height := lerpf(.90 - .10*fold, .62, roll) + .037*rebound
		pelt.rotation = Vector3(.17*roll,0.,-_fall_side*tilt)
		pelt.position = Vector3((.42*roll-.9*sin(tilt))*_fall_side, height-.9*cos(tilt)-pelt.water_offset, .09*fold) * size
		if before < .40 and _fall_age >= .40:
			_dust.position = Vector3(.48 * _fall_side, .09, -.21) * size
			landed.emit(_dust.global_position, size)
			_dust.restart()
			_dust.emitting = true
		if before < .52 and _fall_age >= .52: collision_layer = 0
		if before < .52 and _fall_age >= .52 and pelt.wading < .09:
			var ground := _ground(to_global(Vector3(.18 * _fall_side, 0, -.65) * size))
			if not ground.is_empty() and ground.normal.y > .71:
				var frame := Basis(Quaternion(Vector3.UP, ground.normal)) * global_basis
				_stain.global_transform = Transform3D(frame.scaled_local(Vector3(.64, 1., 1.05) * size),
					ground.position + ground.normal * .008)
				_stain.show()
		pelt.tick_pose(delta, global_position, true, false)
	if left <= 0.0:
		reset()
