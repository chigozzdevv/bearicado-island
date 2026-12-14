extends "res://raids/sites/site.gd"
## Both feeds must run together before the first freezes. Partial thaw is
## recoverable. The pair latches once pressure builds at the evaporator.
const Water := preload("res://raids/sites/tide.gd")
const GATE := Water.GATE
const CROSS := [Vector3(22.7,.06,14.01),Vector3(24.77,.06,20.17),Vector3(26.63,.06,17.06),Vector3(20.96,.06,21.5)]
var tide := Water.new()
var melt_time := 5.2
const START := Vector3(4.52,0.11,17.05)
const WINDOW := 14.0
const Fire := preload("res://raids/trail/signals.gd")
var active := 0
var window := 0.0
var freeze_time := WINDOW
var _water: Array[MeshInstance3D] = []
var _stream: Array[MeshInstance3D] = []
var _drums: Array[Node3D] = []
var _heat := Fire.new()
var _head := 0.0
var _vent_at := Vector2.ZERO
var blowouts := 0
var _steam: Array[CPUParticles3D] = []
var _spouts: Array[CPUParticles3D] = []
const Vapour := preload("res://characters/visuals/expression.gd")

func supply(spec: Dictionary) -> void:
	super.supply(spec)
	melt_time = float({"storm":7.2,"red":6.45,"frost":5.87,"thaw":3.8}.get(spec.get("conditions","offline"),5.2))
	freeze_time = float({"storm":10.0,"red":11.5,"frost":12.5,"thaw":19.0}.get(spec.get("conditions","offline"),WINDOW))

func build() -> void:
	add_child(tide)
	tide.build(self)
	tide.pools = _water
	for i in 2:
		var pan: Vector3 = Works.PANS[i]
		var control: Vector3 = Works.VALVES[i]
		var inlet := pan+Vector3(0,0.73,-2.13)
		world._beam(self,control+Vector3.UP*0.73,inlet,0.09,"iron")
		world._beam(self,inlet,inlet+Vector3.BACK*0.49,0.097,"iron")
		_drums.append(wheel(control,"blue_boards",true))
		_stream.append(world._cylinder(self,inlet+Vector3(0,-0.30,0.47),0.068,0.075,0.59,"rime",9))
		_stream[i].hide()
		var pool: MeshInstance3D = world._box(self,pan,Vector3(2.13,0.09,4.52),"ice")
		var solution := ShaderMaterial.new()
		solution.shader = preload("res://assets/materials/mobile_ice.gdshader")
		solution.set_shader_parameter("brine",true)
		solution.set_shader_parameter("snow_scan",preload("res://assets/textures/snow.jpg"))
		pool.material_override = solution
		pool.position.y=0.046
		_water.append(pool)
		var jet := Vapour.breath(self)
		jet.position = inlet+Vector3(0,-.51,.49)
		jet.direction = Vector3.UP
		jet.spread = 46.
		jet.scale_amount_min = 1.16
		jet.scale_amount_max = 2.71
		jet.initial_velocity_min=.34
		jet.initial_velocity_max=.73
		jet.amount = 11
		jet.one_shot = false
		jet.explosiveness = 0.
		_spouts.append(jet)
		var smoke := Vapour.breath(self)
		smoke.one_shot=false
		smoke.explosiveness=0.
		smoke.position = Works.KILN+Vector3(-0.59+i*1.18,3.84,1.1)
		smoke.emitting = false
		smoke.amount = 18
		smoke.lifetime = 1.65
		smoke.gravity = Vector3(0.85,0.2,0)
		smoke.direction = Vector3.UP
		smoke.initial_velocity_min = 0.62
		smoke.initial_velocity_max = 1.08
		smoke.spread = 17
		smoke.scale_amount_min = 2.25
		smoke.scale_amount_max = 5.42
		_steam.append(smoke)
	add_child(_heat)
	_heat.build(world,Works.KILN)
	goal(Works.VALVES[0],"Open either sluice","open the sluice")

func advance(delta: float, state, player, use: bool) -> void:
	super.advance(delta,state,player,use)
	tide.wade(player)

func approaches(lanes: Array) -> Array:
	return CROSS if stage>=5 else lanes

func wade(bear) -> void:
	var here: Vector3 = bear.global_position
	if here.x>-1.6 and here.x<11.2 and absf(here.z-23.8)<4.58:
		bear.pelt.terrain.active=.4
	var surface := tide.pan_level(bear.global_position)
	var depth := tide.depth(bear.global_position) if surface<=0. else tide.soak(bear.global_position,surface)
	bear.pelt.enter_water(depth,surface>0.)
	if depth>.04: tide.stroke(bear,bear.size,bear.pelt._speed,surface)

func tick(delta:float,state,at:Vector3,using:bool) -> void:
	tide.advance(delta,world._channel,1. if stage>4 else (work if stage==4 else 0.),melt_time)
	if stage==0 and work==0 and at.distance_to(Works.VALVES[1-active])+0.8<at.distance_to(objective):
		active=1-active
		objective=Works.VALVES[active]
	if stage==1:
		window = maxf(0,window-delta)
		if window<=0:
			cue.call("ice",objective,-6)
			stage = 0
			# Only the unattended valve freezes. Keep the current turn.
			if not using: work = 0
			goal(Works.VALVES[active],"Sluice froze  ·  Reopen either","reopen the sluice")
	for i in 2:
		var feed: bool = stage>=2 or (stage==1 and i!=active)
		var valve := 1.0 if feed else (work if active==i else 0.0)
		_drums[i].rotation.z = -TAU*1.25*valve
		var pool := _water[i]
		var filling := feed and stage<3 and pool.position.y<0.192
		_stream[i].visible = filling
		var venting := stage>=3 and _vent_at[i]-clock>6.36
		_spouts[i].emitting = filling or venting
		var liquid := clampf((pool.position.y-.046)/.152,0.,1.)
		if feed and stage==1: liquid *= smoothstep(0.,4.,window)
		var surface := pool.material_override as ShaderMaterial
		surface.set_shader_parameter("flow",liquid)
		if stage>=3:
			surface.set_shader_parameter("heat",smoothstep(.0,.32,_head)*(1.-smoothstep(.0,6.6,_vent_at[i]-clock)))
		pool.position.y = move_toward(pool.position.y,0.198 if feed else 0.046,delta*0.057)
		if filling: _stream[i].scale.x = 1.14+0.16*cos(clock*19)
	if stage<2:
		if not progress(delta,using,2.65,0.09): return
		cue.call("ice",objective,-12.0,0.72)
		# Opening a pressurised intake drives bears back from that wheel.
		startled.emit(Works.VALVES[active]+Vector3.UP*.71,3.8)
		if stage==0:
			active=1-active
			window=freeze_time
			step(Works.VALVES[active],"Open the other sluice","turn the wheel")
		else:
			defend(Works.KILN,"kiln")
			step(Works.KILN,"Light the salt kiln","light the kiln","press")
	elif stage==2:
		_heat.fuel=work*0.82
		if progress(delta,using,2.5):
			_heat.fuel=1.0
			step(Works.KILN,"Guard the kiln")
			pulse(Works.KILN,5.8)
			for vent in _steam: vent.emitting=true
	elif stage==3:
		_head=minf(1.0,_head+delta/8.0)
		for pool in _water: pool.position.y=lerpf(0.198,0.082,_head)
		if _head>=1:
			cargo=GATE
			cargo_name="river gate"
			step(GATE,"Release the hot brine","pull the gate lever")
	elif stage==4:
		if progress(delta,using,1.73):
			tide.release()
			cue.call("ice",GATE,-5,.74)
			step(GATE,"Hold the river gate")
	elif stage==5 and tide.opened>=1.:
		cue.call("ice",GATE+Vector3.RIGHT*6.,-9,1.1)
		earned(state,"Hold the river gate",10)

# A hot pan buys one opening before it needs to build steam again.
func vent(at: Vector3) -> Vector3:
	if stage<3 or _head<.19: return Vector3.ZERO
	for i in 2:
		if _vent_at[i]>clock: continue
		var distance: Vector3 = at-Works.PANS[i]
		if absf(distance.x)>2.04 or absf(distance.z)>3.23: continue
		_vent_at[i] = clock+7.0
		blowouts += 1
		var jet := _spouts[i]
		jet.position = at+Vector3.UP*.15
		jet.gravity = Vector3(.35,2.1,.03)
		jet.scale_amount_min = 2.
		jet.scale_amount_max = 4.7
		jet.initial_velocity_min=.9
		jet.initial_velocity_max=1.6
		jet.emitting=true
		jet.restart()
		cue.call("ice",at,-9.0,1.3)
		cue.call("snow",at,-6.0,.62)
		var direction := at-Works.KILN
		direction.y=0
		return direction.normalized()
	return Vector3.ZERO

func grip_key() -> String:
	return "work-sluice%d" % active if stage<2 else super.grip_key()

func focus() -> Vector3:
	return wheel_center(_drums[active]) if stage<2 else Vector3.INF

func hand_position(at:Vector3) -> Vector3:
	if stage>=4: return tide.grip()
	return wheel_grip(_drums[active]) if stage<2 else _heat.rim(at)

func stance(at:Vector3) -> Vector3:
	if stage>=4: return GATE+Vector3.LEFT*1.417
	if stage < 2: return wheel_stance(_drums[active], at, -1.0 if active == 0 else 1.0)
	return Works.KILN + Vector3.FORWARD * 0.92

func draw_status(hud,camera:Camera3D,feet:Vector3) -> void:
	super.draw_status(hud,camera,feet)
	if stage>=5 and feet.distance_squared_to(GATE)<12.25: hud.clear_guide()
	if stage==1: hud._condition.text += "  ·  %ds" % ceili(window)
