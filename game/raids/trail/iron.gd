extends "res://raids/sites/site.gd"
## Ore from the stationary mine car travels in a separate hanging skip.
## A pawl holds each completed pull when the keeper leaves the machine.
const Batch := preload("res://world/scenery/batch.gd")
const Foundry := preload("res://world/scenery/foundry.gd")
const EAST := [Vector3(-3.59,0,-24.76),Vector3(5.944,0,-20.47),Vector3(6.39,0,-12.68),Vector3(-12.29,0,-12.25)]
const Fire := preload("res://raids/trail/signals.gd")
const START := Vector3(-4.21, 0.10, -12.10)
const HOIST := Vector3(-7.29,0,-17.55)
const HEARTH := Vector3(-10.42,0,-16.26)
const MOULD := Foundry.DIE
const REACH := 1.92
const ACTION := ["Raise the ore", "Haul to the forge", "Cast the iron"]
const TIME := [4.2,3.5,3.1]
var founding := false
var press
var _climate := "offline"
var _cue: Callable
var _skip: Node3D
var _bin: Node3D
var _cable: MeshInstance3D
var _pulley: Node3D
var _drum: Node3D
var _bellows: Node3D
var _tap: Node3D
var _fire := Fire.new()
var _hot: ShaderMaterial
var _flow: MeshInstance3D
var _struck: MeshInstance3D
var _stream: MeshInstance3D
var _bars: MeshInstance3D
var _rocks: Array[MeshInstance3D] = []
var _hot_light: OmniLight3D
var _pour := 0.0
var _flywheel := 0.0
var _waiting := false

func start(winter,sound: Callable,spec: Dictionary) -> void:
	_climate=spec.get("conditions","offline")
	super.start(winter,sound,spec)

func approaches(lanes: Array) -> Array:
	return EAST if stage>=3 else lanes

func build() -> void:
	configure(world,cue)

func configure(winter: Node3D, sound: Callable) -> void:
	# Guide to the operating side of the wheel, clear of the suspended skip.
	objective = HOIST+Vector3(-0.66,0,0.92)
	_cue = sound
	if founding: defend(HOIST,"lift")
	# Continue the OreLift rails over the loading end of the parked car.
	var top := HOIST + Vector3.UP*3.74
	var end := HEARTH + Vector3.UP*3.74
	winter._beam(self,Vector3(-7.29,3.72,-21.05),top,0.094,"dark")
	winter._beam(self,top,end,0.108,"wood")
	winter._beam(self,top+Vector3.UP*0.08,end+Vector3.UP*0.08,0.056,"snow")
	for foot: Vector3 in [HOIST+Vector3(-0.83,0,-0.52), HEARTH+Vector3(-0.69,0,-0.16)]:
		winter._beam(self,foot,foot+Vector3.UP*3.82,0.13,"log")
		winter._solid(self,foot+Vector3.UP*1.87,Vector3(0.24,3.74,0.24))
		var anchor := top if foot.x > -9 else end
		winter._beam(self,foot+Vector3.UP*3.71,anchor,0.093,"wood")
		winter._beam(self,foot+Vector3.UP*2.74,anchor,0.068,"pale")
	# A real wheel and separate moving links keep the load suspended.
	_pulley = winter._branch(self, "Trolley", top)
	winter._box(_pulley,Vector3.DOWN*0.12,Vector3(0.44,0.32,0.37),"iron")
	_cable = winter._cylinder(self,Vector3.ZERO,0.019,0.019,1.0,"cut")
	_skip = winter._branch(self,"OreSkip",HOIST+Vector3.UP*0.62)
	_bin = winter._branch(_skip,"Tip",Vector3.ZERO)
	winter._solid(_bin,Vector3.ZERO,Vector3(0.93,0.58,0.68))
	for side: float in [-1,1]:
		winter._beam(_skip, Vector3.UP*0.81,Vector3(side*0.48,0,0),0.024,"iron")
		winter._box(_bin,Vector3(side*0.43,0,0),Vector3(0.07,0.54,0.62),"iron")
		winter._box(_bin,Vector3(0,0,side*0.31),Vector3(0.91,0.53,0.05),"wood")
		winter._box(_bin,Vector3(0,0.22,side*0.32),Vector3(0.94,0.077,0.075),"iron")
	winter._box(_bin,Vector3.DOWN*0.27,Vector3(0.89,0.07,0.67),"iron")
	for n in 8:
		var at := Vector3(0.19*cos(n*2.91),0.26+0.05*sin(n*2.3),0.18*sin(n*1.4))
		_rocks.append(winter._sphere(_bin,at,Vector3(0.36,0.32,0.33),"rock"))
	var foot := HOIST + Vector3(-0.66,0,0.48)
	winter._box(self,foot+Vector3.UP*0.48,Vector3(0.23,0.96,0.22),"log")
	winter._solid(self,foot+Vector3.UP*0.48, Vector3(0.34,0.96,0.27))
	_drum = winter._branch(self,"Capstan",foot+Vector3.UP*0.92)
	for i in 3:
		var axle: MeshInstance3D = winter._cylinder(_drum,Vector3(0,0,0.12*i),0.26 if i!=1 else 0.21,0.26 if i!=1 else 0.21,0.12,"cut" if i==1 else "iron",16)
		axle.rotation.x = PI/2
	winter._beam(_drum,Vector3(0,0,0.33),Vector3(0.34,0,0.33),0.042,"pale")
	winter._beam(_drum,Vector3(0.34,0,0.32),Vector3(0.34,0,0.55),0.046,"cloth")
	winter._beam(self,_drum.position+Vector3.LEFT*0.27, top,0.023,"cut")
	_furnace(winter)
	_position_skip(0.0,0.0)


func _furnace(winter: Node3D) -> void:
	_hot = winter._materials.scenery.duplicate()
	_hot.set_shader_parameter("heat",1.)
	add_child(_fire)
	_fire.build(winter,HEARTH)
	_fire.set_process(false)
	Batch.mount(self,winter._materials,"BlastStove",Foundry.stove).position = HEARTH
	press = preload("res://raids/sites/stamp.gd").new()
	add_child(press)
	press.install(self,_climate)
	_bellows = winter._branch(self,"Bellows",HEARTH+Vector3(0.34,0.56,0.02))
	winter._box(_bellows,Vector3(0.31,0,0),Vector3(0.60,0.28,0.32),"red_boards")
	for sign_y: float in [-1,1]:
		winter._box(_bellows,Vector3(0.39,sign_y*0.16,0),Vector3(0.87,0.047,0.37),"wood")
	winter._solid(self,HEARTH+Vector3.UP*0.42,Vector3(1.04,0.86,1.02))
	_flow = winter._box(self,Vector3.ZERO,Vector3(.142,.046,1.),"ember")
	_flow.rotation.x = .096
	_flow.hide()
	_tap = winter._branch(self,"Tap",MOULD+Vector3(0.27,0.39,0))
	winter._beam(_tap,Vector3.ZERO,Vector3.UP*0.49,0.033,"iron")
	winter._sphere(_tap,Vector3.UP*0.49,Vector3.ONE*0.16,"cloth")
	_bars = Batch.mount(press.tray,winter._materials,"Casting",Foundry.cast)
	_bars.position = Vector3.UP*.326
	_bars.material_override = _hot
	_struck = Batch.mount(press.tray,winter._materials,"GatePlates",Foundry.plates)
	_struck.position = Vector3.UP*.313
	_struck.material_override = _hot
	_struck.hide()
	_stream = winter._cylinder(self,MOULD+Vector3(0,.473,-.086),.037,.053,.296,"ember",9)
	_bars.hide()
	_stream.hide()
	_hot_light = OmniLight3D.new()
	_hot_light.position = MOULD+Vector3.UP*0.69
	_hot_light.light_energy = 0
	_hot_light.light_color = Color("#ff782d")
	_hot_light.omni_range = 3.4
	add_child(_hot_light)


func _position_skip(lift: float, traverse: float) -> void:
	var center := HOIST.lerp(HEARTH,traverse)
	_pulley.position = center+Vector3.UP*3.74
	_skip.position = center+Vector3.UP*lerpf(0.64,2.53,lift)
	var top := _pulley.position-Vector3.UP*0.18
	var eye := _skip.position+Vector3.UP*0.81
	_cable.position = (top+eye)*0.5
	_cable.scale.y = top.distance_to(eye)


func advance(delta: float, state, player, use: bool) -> void:
	clock += delta
	_state = state
	alarm = maxf(0,alarm-delta)
	if stage>=3:
		if not complete:
			var engaged: bool = use and not verb.is_empty() and player.global_position.distance_to(objective)<REACH
			press.advance(self,state,delta,engaged)
			_hot_light.position = press.tray.position + Vector3.UP*.789
			if press.cooled<=0.:
				_hot_light.light_energy = move_toward(_hot_light.light_energy,1.98,delta*1.436)
		_fire.fuel = move_toward(_fire.fuel,0.31,delta*0.21)
		_fire._process(delta)
		return
	_waiting = false
	if stage == 2:
		# Tip the skip before allowing the pour. Each rock falls under gravity.
		_pour = minf(2.0, _pour + delta)
		_bin.rotation.x = smoothstep(0.0,0.91,_pour)*2.46
		for i in _rocks.size():
			var rock := _rocks[i]
			if not rock.visible: continue
			var age := _pour - 0.57 - 0.052*i
			if age < 0.0: continue
			if rock.get_parent() == _bin: rock.reparent(self)
			rock.position = HEARTH+Vector3(0.18*cos(i), 2.48-4.905*age*age, 0.18*sin(i))
			if rock.position.y < 0.99:
				rock.hide()
				if i%3==0: _cue.call("gate", HEARTH+Vector3.UP, -17)
		_fire.fuel = smoothstep(0.8,1.7,_pour)
		_waiting = _pour<1.7
	_fire._process(delta)
	var engaged: bool = use and not _waiting and player.global_position.distance_to(objective)<REACH
	_flywheel = move_toward(_flywheel,1.0 if engaged else 0.0,delta*(3.6 if engaged else 6.8))
	var tick := floori(work*7.0)
	work = minf(1.0, work+delta*_flywheel/TIME[stage])
	if floori(work*7.0)>tick and stage<2:
		_cue.call("gate",objective+Vector3.UP,-17)
	match stage:
		0:
			_drum.rotation.z = -work*TAU*2.5
			_position_skip(work,0.0)
		1:
			_position_skip(1.0,smoothstep(0.0,1.0,work))
			_bellows.rotation.z = 0.19*sin(work*TAU*5.0)
		2:
			_tap.rotation.z = -1.12*smoothstep(0.0,0.25,work)
			var spill := smoothstep(.034,.185,work)
			_flow.visible = work>.034 and _flywheel>.08
			_flow.position = HEARTH+Vector3(0,.708-.059*spill,.536+.612*spill)
			_flow.scale.z = maxf(.001,1.235*spill)
			_stream.visible = work>.172 and _flywheel>.08
			_bars.visible = work>.189
			_bars.scale.x = maxf(.015,smoothstep(.183,.94,work))
			_hot_light.light_energy = 2.65*work
	if work < 1.0: return
	stage += 1
	work = 0.0
	_flywheel = 0.0
	if stage == 1:
		objective = HEARTH
		if founding:
			defend(HEARTH,"forge")
			pulse(HEARTH,4.45)
	elif stage == 2:
		objective = MOULD
		_waiting = true
	else:
		_stream.hide()
		_flow.hide()
		_tap.rotation.z = 0.0
		if founding: defend(MOULD,"iron")
		goal(Foundry.LEVER,"Reach the hammer")
		_cue.call("gate",MOULD+Vector3.UP,-8.)


func draw_status(hud, camera: Camera3D, feet: Vector3) -> void:
	if stage>=3:
		super.draw_status(hud,camera,feet)
		return
	if _waiting:
		hud.clear_guide()
		hud.context_action("")
		instruction = "Melt the ore"
	else:
		var near := feet.distance_to(objective)<REACH
		hud.guide(camera,objective+Vector3.UP*1.68,near)
		instruction = ACTION[stage]
		if near: instruction = hud.hold_prompt(instruction.to_lower(),work)
		else: hud.context_action("")
	hud._condition.text = instruction
	if founding and (alarm>0 or (complete and strength<capacity)):
		hud.guide(camera,cargo+Vector3.UP*1.85,feet.distance_to(cargo)<2.2)
		hud._condition.text = "Protect the %s  ·  %d%%" % [cargo_name,ceili(strength*100.0/capacity)]

func focus() -> Vector3:
	if stage==3: return Foundry.LEVER.lerp(Foundry.STAMP+Vector3.UP*.756,.387)
	if stage==4: return wheel_center(press.wheel)
	return _drum.to_global(Vector3(0,0,.438)) if stage==0 else Vector3.INF

func stance(at: Vector3) -> Vector3:
	if stage==0: return _drum.global_position+Vector3(0,0,1.16)
	if stage==3: return Foundry.LEVER+Vector3(.302,0,.795)
	if stage==4: return wheel_stance(press.wheel,at,1.)
	return Vector3.INF


func hand_position(_at: Vector3) -> Vector3:
	if _waiting or (stage>=3 and verb.is_empty()): return Vector3.INF
	match stage:
		0: return _drum.to_global(Vector3(0.34,0,0.438))
		1: return _bellows.to_global(Vector3(0.689,0.184,0))
		2: return _tap.to_global(Vector3.UP*0.49)
		3: return press.handle()
		4: return wheel_grip(press.wheel)
	return Vector3.INF
