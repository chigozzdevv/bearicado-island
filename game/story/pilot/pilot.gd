extends Node3D
## Run the old pilot route. Thrust and rudder fight water drag and cross-current.
signal transmission(speaker: String, message: String)
signal completed(result: Dictionary)

const PIER := Vector3(-22.0,-0.5,29.4)
const SEA := -2.06
const BERTH := Vector3(-24.4,SEA,31.6)
const SITES := [Vector3(-66,SEA,110),Vector3(-131,SEA,152)]
const WRECK := Vector3(-160,SEA,95)
const HOME := Vector3(-32,SEA,43)
const DEPART := Vector3(-31,SEA,36)
var stage := "pier"
var inlet
var _player
var _velocity := Vector2.ZERO
var _heading := 0.0
var _rudder := 0.0
var _thrust := 0.0
var _time := 0.0
var _hit_cooldown := 0.0
var _rotor := 0.0
var _green := false
var _aboard := false
var _chose_wreck := false
var _record := false
var _groundings := 0
var _lit := 0
var _bent_guide := false
var _room := 0.0
var _docking_time := 0.0
var _line_origin := Vector3.ZERO
var _engine := AudioStreamPlayer3D.new()
var _water: ShaderMaterial

func _ready() -> void:
	inlet = load("res://story/pilot/inlet.gd").new()
	add_child(inlet)
	inlet.boat.add_child(_engine)
	var motor := preload("res://assets/audio/skiff.wav").duplicate() as AudioStreamWAV
	motor.loop_mode = AudioStreamWAV.LOOP_FORWARD
	motor.loop_end = roundi(motor.get_length()*motor.mix_rate)
	_engine.stream = motor
	_engine.volume_db = -16
	_engine.unit_size = 5

func begin() -> void:
	inlet.boat.global_position = BERTH
	_heading = _bearing(DEPART,SITES[0])
	inlet.boat.rotation.y = _heading
	transmission.emit("RUNA","The Kestrel draws too much water to scout the cut. Take my launch. Two lights lead her home.")

func entry_position() -> Vector3: return Vector3(-22.4,0.08,23.8)
func at_helm() -> bool: return _aboard

func chart_marks() -> PackedVector2Array:
	var marks := PackedVector2Array()
	for mark: Vector3 in SITES+[WRECK,HOME]:
		marks.append(Vector2(mark.x,mark.z))
	return marks

func destination() -> Vector3:
	match stage:
		"pier": return PIER
		"castoff","first","align_first": return SITES[0]
		"second","align_second","decision": return SITES[1]
		"wreck": return WRECK
	return HOME

func objective() -> String:
	return {"pier":"Board Runa’s pilot launch","castoff":"Cast off the stern line","docking":"Coming alongside","first":"Find the inner light","align_first":"Close the contact on green","second":"Sound the outer channel","align_second":"Close the contact on green","decision":"Choose your return passage","wreck":"Recover the old watch roll","home":"Bring the launch alongside","done":"Back at the pier"}[stage]

func status() -> String:
	if not _aboard: return "West landing"
	if stage in ["align_first","align_second"]:
		return "GREEN  ·  CLOSE CONTACT" if _green else "Contact turning  ·  wait for green"
	if stage == "decision": return "Outer light burning"
	if stage in ["docking","castoff"]: return "West landing"
	var throttle := "Left stick · steer ／ throttle" if OS.has_feature("mobile") else "W/S throttle   ·   A/D helm"
	if _room < 8: return throttle
	var knots := _velocity.length()*1.94
	return "%.1f kn    ·    %s" % [knots, "Slow to work alongside" if inlet.boat.position.distance_to(destination())<16 else "Both marks to seaward" if stage=="home" else "Pilot channel"]

func action(at: Vector3) -> String:
	if not _aboard: return "TAKE HELM" if stage == "pier" and at.distance_to(PIER)<3.15 else ""
	if stage in ["align_first","align_second"]: return "CONTACT"
	if stage not in ["first","second","wreck","home"]: return ""
	var reach := 10.5 if stage=="home" else (9.0 if stage=="wreck" else 8.0)
	if inlet.boat.position.distance_to(destination())>reach or _velocity.length()>2.7: return ""
	return {"first":"SERVICE LIGHT","second":"SERVICE LIGHT","wreck":"LIFT TIN","home":"MOOR"}[stage]

func interact(at: Vector3) -> bool:
	match action(at):
		"TAKE HELM":
			if not is_instance_valid(_player): return false
			stage = "castoff"
			_line_origin = inlet.boat.position
			_docking_time = 0
			_aboard = true
			inlet.set_occupied(true)
			_player.set_at_helm(true)
			_player.set_view(_heading,-0.10)
			_engine.play()
			_sync_eye(0)
			transmission.emit("RUNA","She's heavy. Ease off before each buoy. Take the red drum first.")
		"SERVICE LIGHT":
			stage = "align_first" if stage == "first" else "align_second"
			_rotor = 0.0
			_green = false
			_velocity = Vector2.ZERO
			transmission.emit("RUNA","The corroded wiper only catches on the green arc. Close the contact as it passes.")
		"CONTACT":
			if not _green:
				_bent_guide = true
				transmission.emit("PILOT RADIO","No current. Watch the wiper come round.")
				return true
			inlet.mark_lit(_lit)
			_lit += 1
			if _lit==1:
				stage = "second"
				transmission.emit("KESTREL","One light off our bow. Can you bring up her sister?")
			else:
				stage = "decision"
				transmission.emit("RUNA","The old mailboat lies across that shoal. Our last watch roll is still in her wheelhouse.")
		"LIFT TIN":
			_record = true
			inlet.retrieve_record()
			stage = "home"
			transmission.emit("RUNA","Read the last line. Eight names. Iven rowed eight people off that ice.")
		"MOOR":
			stage = "docking"
			_line_origin = inlet.boat.position
			_docking_time = 0.0
			_velocity = Vector2.ZERO
		_: return false
	return true

func choices() -> PackedStringArray:
	if stage=="decision": return PackedStringArray(["Search the wreck for the watch roll","Return before the tide turns"])
	return PackedStringArray()

func choose(index: int) -> void:
	if stage!="decision" or index not in [0,1]: return
	_chose_wreck = index==0
	stage = "wreck" if _chose_wreck else "home"
	transmission.emit("KESTREL","Holding outside the cut. We'll wait for your word." if _chose_wreck else "Coming in on your marks. You've bought us some water.")

func _bearing(from: Vector3,to: Vector3) -> float:
	var diff := to-from
	return atan2(-diff.x,-diff.z)

func _helm() -> Vector2:
	if not _player.touch_input.is_zero_approx(): return _player.touch_input
	var x := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var y := float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	return Vector2(x,y)

func advance(delta: float, player: Node3D) -> void:
	_player = player
	_time += delta
	var rocking := 0.6 if _aboard else 0.25
	inlet.deck.position.y = sin(_time*1.6)*0.058*rocking
	inlet.deck.rotation.x = sin(_time*1.21)*0.033*rocking
	inlet.deck.rotation.z = sin(_time*1.05+1)*0.052*rocking+_rudder*_velocity.length()*0.008
	if not _aboard: return
	if stage in ["castoff","docking"]:
		var casting := stage == "castoff"
		var goal := DEPART if casting else BERTH
		_docking_time = minf(1.0, _docking_time + delta/(3.0 if casting else 4.0))
		inlet.boat.position = _line_origin.lerp(goal,smoothstep(0,1,_docking_time))
		_sync_eye(0)
		if _docking_time >= 1:
			if casting:
				stage = "first"
			else:
				_disembark()
				stage = "done"
				completed.emit({"watch_roll":_record,"lights":_lit,"groundings":_groundings,"early_return":not _chose_wreck})
		return
	if stage in ["align_first","align_second","decision"]:
		_rotor = fposmod(_rotor+delta*0.33,1.0)
		_green = _rotor>0.52 and _rotor<0.85
		_thrust = move_toward(_thrust,0,delta*2)
		inlet.set_helm(_rotor*2.0-1.0,0.0)
		if inlet.has_method("set_contact"): inlet.set_contact(_rotor,_green)
		_sync_eye(0)
		return
	_drive(_helm(),delta)

func _drive(stick: Vector2,delta: float) -> void:
	_hit_cooldown = maxf(0,_hit_cooldown-delta)
	var requested := -stick.y
	_thrust = move_toward(_thrust,requested,delta*(1.15 if requested*_thrust<0 else 0.87))
	_rudder = move_toward(_rudder,stick.x,delta*2.3)
	var ahead := Vector2(-sin(_heading),-cos(_heading))
	var speed := _velocity.dot(ahead)
	var turn := -_rudder*clampf(absf(speed)*0.105+absf(_thrust)*0.33,0,0.96)*delta
	if speed < -0.18: turn = -turn
	_heading = wrapf(_heading+turn,-PI,PI)
	inlet.boat.rotation.y = _heading
	ahead = Vector2(-sin(_heading),-cos(_heading))
	var cross_speed := _velocity - ahead*_velocity.dot(ahead)
	var current := Vector2(0.08*sin(_time*.31+inlet.boat.position.z*.04),0.13)
	var drag := 0.36 + _velocity.length()*0.046
	_velocity += (ahead*_thrust*(6.0 if _thrust>0 else 3.35) - _velocity*drag - cross_speed*1.3 + current)*delta
	var before: Vector3 = inlet.boat.global_position
	var collision: KinematicCollision3D = inlet.boat.move_and_collide(Vector3(_velocity.x,0,_velocity.y)*delta)
	if collision:
		var n := Vector2(collision.get_normal().x,collision.get_normal().z).normalized()
		var force := -_velocity.dot(n)
		if force>1.45 and _hit_cooldown==0:
			_groundings+=1
			_hit_cooldown=3.4
			transmission.emit("RUNA","That's granite. Back her clear and give it a wider berth.")
		if force>0: _velocity += n*force*1.21
		var slide := collision.get_remainder().slide(collision.get_normal())
		slide.y=0
		if slide.length_squared()>0.000001: inlet.boat.move_and_collide(slide)
	inlet.boat.position.y = SEA
	_room += before.distance_to(inlet.boat.global_position)
	_engine.pitch_scale = 0.78 + absf(_thrust)*0.63
	inlet.set_helm(_rudder,_velocity.length()/8.5)
	if is_instance_valid(_water):
		_water.set_shader_parameter("vessel",Vector2(inlet.boat.position.x,inlet.boat.position.z))
		_water.set_shader_parameter("bow",ahead)
		_water.set_shader_parameter("headway",clampf(_velocity.length()/6,0,1))
	_sync_eye(turn)
	# Beyond the chart the current carries the launch back to its last mark.
	if Vector2(inlet.boat.position.x+75,inlet.boat.position.z-98).length()>240:
		inlet.boat.position=(SITES[_lit-1] if _lit else DEPART)+Vector3(9,0,0)
		_velocity=Vector2.ZERO
		_thrust=0
		transmission.emit("KESTREL","Lost you in the bank. Follow the lights back inside the chart.")

func _sync_eye(turn: float) -> void:
	_player.global_position = inlet.deck.to_global(Vector3(0,0.05,1.20))
	if not is_zero_approx(turn):
		_player.set_view(_player._yaw_goal+turn,_player._pitch_goal,true)

func _disembark() -> void:
	if not _aboard: return
	_aboard=false
	inlet.set_occupied(false)
	_engine.stop()
	if is_instance_valid(_water): _water.set_shader_parameter("headway",0.0)
	if is_instance_valid(_player) and _player.is_inside_tree():
		_player.set_at_helm(false)
		_player.global_position = entry_position()
		_player.set_view(_bearing(_player.global_position,Vector3(-7.4,0,14.65)),-0.05)

func restore_scene(result: Dictionary) -> void:
	for index in mini(2,int(result.get("lights",2))):
		inlet.mark_lit(index)
	if result.get("watch_roll",false): inlet.retrieve_record()
	retire()

func retire() -> void:
	_disembark()
	stage = "done"
	# Make room for Kestrel on the outside of the same landing.
	inlet.boat.position = Vector3(-25.6,SEA,26.4)
	inlet.boat.rotation.y = PI * 0.82

func _exit_tree() -> void:
	_disembark()
