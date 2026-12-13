extends Node3D
## The cableway runs on the mission clock. Player displacement drives both hand mechanisms.
signal transmission(speaker: String, message: String)
signal completed(result: Dictionary)

const Works := preload("res://story/crossing/works.gd")
const Sites := preload("res://story/crossing/sites.gd")
const ENTRY := Sites.ENTRY
const SIGNAL := Sites.SIGNAL
const RAIL := Sites.RAIL
const RAIL_LENGTH := Sites.RAIL_LENGTH
const DRUM := Sites.DRUM
const NEAR := Sites.NEAR
const FAR := Sites.FAR
const GUIDE := Sites.GUIDE
const CLEAT := Sites.CLEAT
const SHELTER := Sites.SHELTER
const RADIUS := 1.50
const SPAN := Sites.SPAN

var stage := "idle"
var works := Works.new()
var public_call := false
var route := "freight"
var slips := 0
var elapsed := 0.0
var weight := 0.06
var tension := 0.0
var travel := 0.0 # Metres from the west bank, along the bearing wire.
var speed := 0.0
var drum_angle := 0.0
var swing := 0.0
var swing_speed := 0.0
var _weight_grip := 0.0
var _snag_cleared := false
var _last_wheel_angle := 0.0
var _has_angle := false
var _gripping := false
var _grip_angle := PI/2
var _time_here := 0.0
var _overload := 0.0
var _wind_clock := 0.0
var _wet_time := 0.0
var _rattle := 0.0
var _said_gust := false
var _upper_entry := false
var _guide_start := 0.0
var _guide_pull := 0.0
var _boarding := 0.0
var _escort_index := 0
const ESCORT_ROUTE := [Vector3(12.08,0,-18.55),Vector3(11.48,0,-19.2),Vector3(11.6,0,-21.95),Vector3(8.6,0,-22.55),Vector3(7.45,0,-23.1)]

func _ready() -> void:
	add_child(works)

func configure(history: Dictionary) -> void:
	public_call = history.get("signal", {}).get("disclosure","private") == "broadcast"

func entry_position() -> Vector3:
	return ENTRY

func begin() -> void:
	route = "freight"
	slips = 0
	elapsed = 0
	weight = 0.06
	travel = 0
	speed = 0
	tension = 0
	drum_angle = 0
	swing = 0
	swing_speed = 0
	_snag_cleared = false
	_upper_entry = false
	_wet_time = 0
	_wind_clock = 0
	_rattle = 0
	_said_gust = false
	_gripping = false
	_boarding = 0
	_escort_index = 0
	_guide_pull = 0
	works.setup(public_call)
	_stage("signal")
	transmission.emit("MARA", "Listen beyond the north gate. That's the old crossing bell.")
	works.cue("bell", FAR, -4)
	_render(0.0)

func restore_scene(result: Dictionary) -> void:
	works.set_upper(result.get("rig","freight") == "backstay")
	retire()

func retire() -> void:
	stage = "done"
	works.retire()

func _stage(next: String) -> void:
	stage = next
	_time_here = 0
	_has_angle = false
	_overload = 0

func choices() -> PackedStringArray:
	if stage == "rig_choice":
		return PackedStringArray(["Run the freight wire through the wreck", "Inspect the high backstay above the river"])
	return PackedStringArray()

func choose(index: int) -> void:
	if stage != "rig_choice" or index not in [0,1]: return
	route = "freight" if index == 0 else "backstay"
	_stage("weight" if index == 0 else "upper")
	transmission.emit("RUNA", "Seat the ballast. Mind the broken spar in midstream." if index == 0 else "Follow the ramp to the upper shoe. The stamped pin holds the winter bypass.")

func _wheel_target() -> Vector3:
	var angle := _grip_angle + (0.84 if _gripping else 0.0)
	return DRUM + Vector3(cos(angle),0,sin(angle))*RADIUS

func destination() -> Vector3:
	match stage:
		"signal", "rig_choice": return SIGNAL
		"upper": return Sites.RAMP if not _upper_entry else Sites.OVERLOOK
		"weight": return RAIL + Vector3.RIGHT * (weight*RAIL_LENGTH) + Vector3.BACK*0.86
		"pushing":
			if weight >= 0.56 and weight <= 0.88:
				return RAIL + Vector3.RIGHT * weight*RAIL_LENGTH + Vector3.BACK*0.86
			return RAIL + Vector3.RIGHT * 0.72*RAIL_LENGTH + Vector3.BACK*0.86
		"release", "winding", "slip": return _wheel_target()
		"outbound", "boarding": return NEAR + Vector3(-0.75,0,0.64)
		"snag": return GUIDE
		"guide": return CLEAT
		"landed": return NEAR + Vector3(-0.75,0,0.64)
		"escort": return SHELTER
	return SHELTER

func objective() -> String:
	match stage:
		"signal": return "Answer the crossing bell"
		"rig_choice": return "Choose the rescue line"
		"upper": return "Follow the ramp to the high shoe"
		"weight": return "Take the ballast handle"
		"pushing": return "Push the weight to brass"
		"release": return "Release the empty cradle"
		"outbound": return "Watch the far landing"
		"boarding": return "Give Runa room to board"
		"winding":
			if not _gripping: return "Take the capstan bar"
			return "Let the drum rest" if tension >= 84.0 else "Walk clockwise around the drum"
		"slip": return "Reset the slipped clutch"
		"snag": return "Pick up the guide line"
		"guide": return "Pull toward the blue cleat"
		"landed": return "Unlatch Runa's cradle"
		"escort": return "Bring Runa to shelter"
	return "Crossing clear"

func status() -> String:
	match stage:
		"pushing":
			if weight < 0.56: return "Move toward the river"
			if weight > 0.88: return "Move back one notch"
			return "Brass mark aligned"
		"winding":
			if not _gripping: return "Passenger aboard"
			if _wind() > 0.58:
				return "Surge   ·   Load %d%%" % roundi(tension)
			return "Line %d%%   ·   Shore %d m" % [roundi(tension), ceili(travel)]
		"guide": return "Spar clearance   %d%%" % roundi(100 * _guide_pull)
		"slip": return "Ratchet caught the load"
		"escort": return "Runa is limping"
	return ""

func _close(at: Vector3, to: Vector3, radius: float) -> bool:
	return absf(at.y - to.y) < 2.4 and Vector2(at.x-to.x,at.z-to.z).length_squared() <= radius*radius

func action(at: Vector3) -> String:
	match stage:
		"upper": return "SET BYPASS" if _close(at,Sites.OVERLOOK,1.35) and at.y>1.70 else ""
		"signal": return "ANSWER" if _close(at,SIGNAL,2.05) else ""
		"weight": return "GRIP" if _close(at,destination(),1.7) else ""
		"pushing": return "CHOCK" if _close(at,RAIL+Vector3.RIGHT*weight*RAIL_LENGTH,2.2) else ""
		"release": return "RELEASE" if _close(at,DRUM,2.45) else ""
		"winding": return "TAKE BAR" if not _gripping and _close(at,DRUM,2.35) else ""
		"slip": return "RESET" if _close(at,DRUM,2.45) and _time_here > 0.6 else ""
		"snag": return "GRIP LINE" if _close(at,GUIDE,2.05) else ""
		"guide": return "BELAY" if _guide_pull > 0.84 and _close(at,CLEAT,1.55) else ""
		"landed": return "UNLATCH" if _close(at,NEAR,2.15) else ""
		"escort": return "TAKE TAG" if _close(at,SHELTER,1.95) and _escort_index == ESCORT_ROUTE.size() else ""
	return ""

func interact(at: Vector3) -> bool:
	var use := action(at)
	if use.is_empty(): return false
	match stage:
		"signal":
			works.cue("bell",SIGNAL,-3)
			_stage("rig_choice")
			transmission.emit("RUNA", "My leg. Freight wire is quick, but it crosses the wreck. There's a higher shoe on the rack.")
		"upper":
			works.set_upper(true)
			_snag_cleared = true
			_stage("weight")
			works.cue("gate",Sites.OVERLOOK,-12)
			transmission.emit("RUNA","See the shear mark? I opened that shoe myself. The upper wire will carry me over it.")
		"weight":
			_weight_grip = at.x - weight*RAIL_LENGTH
			_stage("pushing")
			transmission.emit("RUNA", "Walk the ballast down its rail. Chock it between the two brass bands.")
		"pushing":
			if weight < 0.56 or weight > 0.88:
				transmission.emit("RUNA", "The shoe won't seat there. Line the wheels up with the brass.")
			else:
				works.cue("lens_latch",RAIL+Vector3.RIGHT*weight*RAIL_LENGTH,-2)
				_stage("release")
				transmission.emit("RUNA", "Good. Release the red pawl. I'll get in on my side.")
		"release":
			_stage("outbound")
			works.cue("gate",DRUM,-12)
		"winding":
			_gripping = true
			_set_angle(at)
			transmission.emit("IVEN" if public_call else "RUNA", "Walk the ring clockwise. Let it settle when the load turns red.")
		"slip":
			_stage("winding")
			tension = 36.0
			_gripping = true
			_set_angle(at)
			works.cue("lens_latch",DRUM,-4)
		"snag":
			_stage("guide")
			_guide_start = at.z
			transmission.emit("RUNA", "Take the blue line up the bank. Pull me sideways past that broken spar.")
		"guide":
			_snag_cleared = true
			_gripping = false
			_stage("winding")
			transmission.emit("RUNA", "Clear! Wind me the rest of the way.")
			works.cue("ice",works.basket.global_position,-5)
		"landed":
			_stage("escort")
			works.cue("lens_latch",NEAR,-5)
			works.disembark()
			transmission.emit("RUNA", "My leg. Stay close until we reach the lee of the shelter.")
		"escort":
			var result := {"survivor":"Runa","slips":slips,"token":"brass_shoe_tag","witness":"Iven" if public_call else "watchkeeper","time":roundi(elapsed),"rig":route}
			_stage("done")
			works.take_tag()
			transmission.emit("RUNA", "My mark is on that shoe tag. I cut the bridge loose. Iven rang until it went.")
			completed.emit(result)
	return true

func _set_angle(at: Vector3) -> void:
	_last_wheel_angle = atan2(at.z-DRUM.z,at.x-DRUM.x)
	_grip_angle = _last_wheel_angle
	_has_angle = true

func _wind() -> float:
	return smoothstep(0.36,0.90,sin(_wind_clock*0.67-1.7))

func advance(delta: float, player: Node3D) -> void:
	if stage in ["idle","done"] or delta <= 0: return
	elapsed += delta
	_time_here += delta
	var at := player.global_position
	if _wet_time > 0:
		_wet_time = maxf(0, _wet_time-delta)
	# The river's winter sheet carries a ragged open lead below the cableway.
	# Its broken edge returns a wader to the bank; the actual working path is dry.
	if _wet_time <= 0 and works.in_lead(at):
		var west := at.x < (NEAR.x+FAR.x)*0.5
		player.global_position = Vector3(12.0 if west else 23.5,0.15,clampf(at.z,-21.5,-13.8))
		if player is CharacterBody3D: player.velocity = Vector3.ZERO
		_wet_time = 3.0
		works.cue("ice",at,-3)
		transmission.emit("RUNA", "That edge won't hold. Work the line from shore.")
		at = player.global_position
	match stage:
		"upper":
			if _close(at,Sites.RAMP,1.1): _upper_entry = true
		"pushing":
			var cart := RAIL + Vector3.RIGHT * weight*RAIL_LENGTH
			if absf(at.z-RAIL.z) < 1.92 and absf(at.x-cart.x) < 2.45:
				weight = move_toward(weight,clampf((at.x-_weight_grip)/RAIL_LENGTH,0.02,0.98),delta*0.95)
			else:
				_stage("weight")
		"outbound":
			var remaining := SPAN-travel
			var target := minf(1.85,sqrt(maxf(0,remaining)*1.9))
			speed = move_toward(speed,target,delta*0.83)
			travel = minf(SPAN,travel + speed*delta)
			drum_angle -= speed*delta*1.35
			if SPAN-travel < 0.015:
				travel = SPAN
				speed = 0
				_stage("boarding")
				transmission.emit("RUNA", "This is where the west span tore. I kept its stamped shoe.")
		"boarding":
			_boarding = minf(1,_time_here/3.7)
			if _boarding >= 1:
				_stage("winding")
				transmission.emit("IVEN" if public_call else "RUNA", "She's in. Come to the drum." if public_call else "I'm in. Take the capstan bar.")
		"winding":
			_wind_clock += delta
			_wind_drum(delta,at)
		"slip":
			_wind_clock += delta
			tension = move_toward(tension,32.0,delta*25.0)
		"guide":
			_guide_pull = clampf((_guide_start-at.z)/maxf(1.8,_guide_start-CLEAT.z),0,1)
			if absf(at.x-GUIDE.x)>3.5 or at.z > GUIDE.z+2.5:
				_guide_pull = 0
				_stage("snag")
		"escort":
			if _escort_index < ESCORT_ROUTE.size() and at.distance_squared_to(works.runa.global_position) < 76:
				var endpoint: Vector3 = ESCORT_ROUTE[_escort_index]
				# Leave room for the handoff when the defender is standing at the brazier.
				var standing_apart := _escort_index==ESCORT_ROUTE.size()-1 and _close(at,endpoint,1.05) and _close(works.runa.global_position,endpoint,1.6) and _close(at,works.runa.global_position,1.12)
				if standing_apart or works.walk_survivor(endpoint,delta):
					works.runa.set_motion(0)
					_escort_index += 1
			else: works.runa.set_motion(0)
	_render(delta)

func _wind_drum(delta: float, at: Vector3) -> void:
	var offset := Vector2(at.x-DRUM.x,at.z-DRUM.z)
	var winding := 0.0
	if _gripping and offset.length() > 0.74 and offset.length() < 2.55:
		var angle := offset.angle()
		if _has_angle:
			winding = clampf(angle_difference(_last_wheel_angle,angle),0.0,delta*2.9)
		_set_angle(at)
	elif _gripping:
		_gripping = false
		_has_angle = false
	var angular_speed := winding / delta
	var buffeting := _wind()
	var load := (36 if route=="backstay" else 29) + angular_speed*(13.0 if public_call else 16.0) + buffeting*(31.0 if public_call else 39.0)
	load -= (weight-0.7)*18.0
	tension = lerpf(tension,load,1-exp(-2.2*delta))
	if tension > 78 and not _said_gust:
		_said_gust = true
		transmission.emit("RUNA", "She's twisting. Hold your feet until the gust passes.")
	if tension < 62: _said_gust = false
	_overload = maxf(0,_overload + delta*(1.0 if tension>91 else -2.0))
	if _overload > 0.8:
		slips += 1
		travel = minf(SPAN,travel+0.62)
		swing_speed += 0.48
		speed = 0
		_gripping = false
		_stage("slip")
		works.cue("gate",DRUM,-5)
		transmission.emit("RUNA","The clutch slipped. The catch held. Reset its red lever.")
		return
	var previous := speed
	speed = lerpf(speed,angular_speed*(0.45 if route=="backstay" else (0.73 if _snag_cleared else 0.57)),1-exp(-4.5*delta))
	travel = maxf(0,travel-speed*delta)
	drum_angle += winding
	swing_speed += (speed-previous)*0.18
	_rattle += winding
	if _rattle > 0.72:
		_rattle = fmod(_rattle,0.72)
		works.click_ratchet()
	if not _snag_cleared and travel <= SPAN*0.5:
		travel = SPAN*0.5
		speed = 0
		_gripping = false
		_stage("snag")
		swing_speed -= 0.55
		works.cue("ice",works.basket.global_position,-4)
		transmission.emit("RUNA","Stop! The basket's caught on the drowned footbridge.")
	elif travel <= 0.015:
		travel = 0
		speed = 0
		_gripping = false
		_stage("landed")
		transmission.emit("RUNA","The latch is on your side. Let me out.")

func _render(delta: float) -> void:
	swing_speed += (-4.6*swing - 1.65*swing_speed + 0.16*sin(elapsed*1.71)*(0.2+_wind()))*delta
	swing = clampf(swing+swing_speed*delta,-0.34,0.34)
	works.animate(stage,weight,drum_angle,tension,travel/SPAN,swing,_guide_pull,_boarding,elapsed)
