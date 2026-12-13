extends CharacterBody3D
## The collision body stays upright. The animated animal can recoil or fall independently.
const Animal := preload("res://characters/visuals/bear.gd")
const Raid := preload("res://raids/director.gd")
const RANGE := 3.45
var animal := Animal.new()
var windup := 0.0
var _recovery := 0.0
var _ground_speed := 0.0
var _charge_origin := Vector3.ZERO
var _fall_yaw := 0.0
var _swipe_direction := Vector3.FORWARD

func _ready() -> void:
	collision_layer = 8
	collision_mask = 1 | 2 | 4
	motion_mode = MOTION_MODE_FLOATING
	for z: float in [-0.54,0.49]:
		var holder := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = 0.69
		shape.height = 1.63
		holder.shape = shape
		holder.position = Vector3(0,1.03,z)
		add_child(holder)
	add_child(animal)
	animal.scale = Vector3.ONE * 1.16
	reset()

func reset() -> void:
	visible = false
	collision_layer = 0
	windup = 0
	_recovery = 0
	animal.position = Vector3.ZERO
	animal.rotation = Vector3.ZERO
	_ground_speed = 0.0
	animal.reset_pose()

func damage_reaction() -> void:
	animal.startle_from_light()

func on_phase(phase: String, spawn_at: Vector3, post: String) -> void:
	windup = 0
	match phase:
		"waiting", "complete", "prep", "harbor":
			reset()
		"approach":
			reset()
			global_position = spawn_at
			rotation.y = PI/2 if post in ["river", "pier"] else 0.0
			collision_layer = 8
			show()
		"duel":
			_recovery = 0.18
		"charge":
			_recovery = 0.0
			_charge_origin = global_position
		"breakaway", "stagger", "retreat", "fallen":
			_fall_yaw = rotation.y
			if phase == "fallen":
				collision_layer = 0

func _can_reach(player: CharacterBody3D) -> bool:
	# The low ray prevents sword swings and swipes through the gate's viewing slot.
	for height: float in [0.78,1.39]:
		var start := player.global_position + Vector3.UP*height
		var end := global_position + Vector3.UP*height
		var query := PhysicsRayQueryParameters3D.create(start,end,1 | 4,[player.get_rid(),get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return false
	return true

func can_strike(player: CharacterBody3D, eye: Camera3D) -> bool:
	if not visible:
		return false
	var offset := global_position + Vector3.UP*1.28 - eye.global_position
	return offset.length_squared() <= RANGE*RANGE and -eye.global_basis.z.dot(offset.normalized()) >= 0.53 and _can_reach(player)

func _turn(direction: Vector3, radians: float) -> void:
	if direction.length_squared() > 0.00001:
		rotation.y = rotate_toward(rotation.y,atan2(-direction.x,-direction.z),radians)

func _rest() -> void:
	_ground_speed = 0.0
	animal.set_motion(0)

func _go(target: Vector3, speed: float, delta: float) -> void:
	var diff := target-global_position
	diff.y = 0.0
	if diff.length_squared() < 0.0001:
		_rest()
		return
	var direction := diff.normalized()
	_turn(direction,delta*3.9)
	var forward := -global_basis.z
	var alignment := forward.dot(direction)
	var desired := speed*clampf((alignment+.12)/.94,0.0,1.0)
	_ground_speed = move_toward(_ground_speed,desired,delta*12.0)
	var step := direction*minf(diff.length(),_ground_speed*delta)
	var before := global_position
	if step.length_squared() > 0.0000001:
		var collision := move_and_collide(step)
		if collision:
			var slide := collision.get_remainder().slide(collision.get_normal())
			if slide.length_squared() > 0.00001:
				move_and_collide(slide)
	var moved := global_position-before
	animal.travel(Vector2(moved.x,moved.z).length(),delta)

func advance(delta: float, raid: Raid, player: CharacterBody3D, start: Vector3, border: Vector3) -> void:
	if not visible:
		return
	var river := raid.target_post == "river"
	var pier := raid.target_post == "pier"
	var facing := Vector3.RIGHT if river or pier else Vector3.BACK
	var clearance := 1.9 if pier else (3.04 if river else 3.53)
	var gate := border + facing * clearance
	var wait_at := gate + facing * (5.45 if river or pier else 5.1)
	var time := raid.progress()
	var dist := global_position.distance_to(player.global_position)
	match raid.phase:
		"approach":
			var flank := Vector3.FORWARD if river or pier else Vector3.RIGHT
			var bend := -1.62 if raid.wave % 2 == 0 else 1.29
			_go(start.lerp(wait_at,time)+flank*sin(time*PI)*bend,4.5,delta)
			animal.set_pose("walk")
			if dist <= 6.4 and _can_reach(player):
				raid.engage()
		"duel":
			_duel(delta,raid,player,dist)
		"breakaway":
			_go(wait_at,7.8,delta)
			animal.set_pose("walk")
		"windup":
			_rest()
			animal.set_pose("windup",time)
			if dist <= 5.0 and _can_reach(player):
				raid.engage()
		"charge":
			_go(_charge_origin.lerp(gate,time*time),12.0,delta)
			raid.post_in_reach = global_position.distance_squared_to(gate) < 6.25
			animal.set_pose("charge",time)
			if _recovery <= 0 and dist < 2.9 and _can_reach(player):
				_recovery = 2.0
				raid.hurt_player()
		"stagger":
			_rest()
			animal.set_pose("stagger",1.0-time*0.6)
		"retreat":
			_go(start,6.2,delta)
			animal.set_pose("walk")
		"fallen":
			_rest()
			animal.set_pose("defeat")
			var settling := smoothstep(0.0,0.31,time)
			animal.rotation.z = settling*1.26
			animal.position.y = settling*0.22
			rotation.y = _fall_yaw

func _duel(delta: float, raid: Raid, player: CharacterBody3D, distance: float) -> void:
	var toward := player.global_position-global_position
	toward.y = 0.0
	_recovery = maxf(0,_recovery-delta)
	if windup > 0:
		_turn(_swipe_direction,delta*5.8)
		windup = maxf(0,windup-delta)
		_rest()
		# Start extending before the contact frame so damage lands during the sweep.
		if windup <= .13:
			animal.set_pose("attack",smoothstep(0.0,1.0,1.0-windup/.13))
		else:
			animal.set_pose("windup",1.0-windup/0.8)
		if windup == 0:
			if distance <= 3.45 and toward.normalized().dot(_swipe_direction) > 0.64 and _can_reach(player):
				raid.hurt_player()
			_recovery = 0.94
		return
	if _recovery > 0.61:
		_rest()
		animal.set_pose("attack",(_recovery-0.61)/0.33)
		return
	if distance < 3.1 and _recovery == 0 and _can_reach(player):
		_swipe_direction = toward.normalized()
		_turn(_swipe_direction,delta*5.8)
		_rest()
		windup = 0.8
		animal.set_pose("windup",0.02)
	elif distance > 2.3:
		_go(player.global_position,3.1 + raid.wave*0.32,delta)
		animal.set_pose("walk")
	else:
		_turn(toward,delta*3.4)
		_rest()
		animal.set_pose("idle")
