extends "res://raids/sites/site.gd"
## The channel opens when the keeper fits the lens. The launch turns in from
## open water and the player must get down the jetty and take its line.
const Fleet := preload("res://story/harbor.gd")
const START := Vector3(-9.85,0.12,12.32)
const JETTY := Vector3(-22.75,-0.09,24.39)
var port := Fleet.new()
var _service: Vector3
const Davit := preload("res://raids/sites/davit.gd")
var davit := Davit.new()
var runner := preload("res://raids/sites/runner.gd").new()
var endangered := false
var _rounded := false
signal swept(origin: Vector3, direction: Vector3)
var _beam_tick := 0.0

func start(winter, sound: Callable, spec: Dictionary) -> void:
	super.start(winter,sound,spec)
	runner.start(self,spec.get("roster",{}))

# A hunter approaches one side of the ramp, cuts across the beach
# and circles back to the returning cargo. Leave a line down the jetty.
const BANK := [
	Vector3(-24.78,0,21.46),Vector3(-23.19,0,22.96),Vector3(-20.34,0,22.46),
	Vector3(-18.39,0,23.27),Vector3(-18.81,0,21.55),Vector3(-22.55,0,21.89)
]
var _bank_step := {}

func intercept(id: int, here: Vector3) -> Vector3:
	var side := 1 if id%2 else -1
	var index: int = _bank_step.get(id,1 if side>0 else 3)
	if here.distance_squared_to(BANK[index])<1.17:
		index=posmod(index+side,BANK.size())
	_bank_step[id]=index
	return BANK[index]

func build() -> void:
	port.water = world._materials.ocean
	add_child(port)
	davit.install(self,port)
	# Clear the trapping lodge and keep the sledge on the port side.
	port.get_node("FishersSledge").position = Vector3(-14.05,0,13.53)
	_service = port._fitted_cartridge.global_position
	var lens := port._sled_lens.global_position
	goal(Vector3(lens.x,0,lens.z),"Take the beacon lens","take the lens")

func tick(delta:float,state,at:Vector3,using:bool) -> void:
	port.advance(delta)
	if stage<4: davit.pose(self,davit.case.to_global(Davit.HANDLE))
	if stage >= 3 and stage <= 6: runner.approach(self,at,delta)
	if stage > 4: davit.advance(self,delta)
	if complete: return
	if stage >= 2:
		_beam_tick -= delta
		if _beam_tick <= 0.0:
			_beam_tick += .074
			swept.emit(port._shutter.global_position,-port._shutter.global_basis.z)
	match stage:
		0:
			if progress(delta,using,1.32):
				port.set_stage("carry")
				var lens: Node3D = port._sled_lens
				lens.show()
				haul.take(lens,Vector3.DOWN*.056,Vector3(-.239,-.165,-.475),Basis(Vector3.UP,.23),.63)
				cue.call("lens_latch",objective+Vector3.UP,-9.0)
				step(Vector3(_service.x,0,_service.z),"Fit the lens at the beacon","fit the lens","press")
		1:
			var fitted := progress(delta,using,2.28,0.57)
			haul.lower(_service,work,.12,port._fitted_cartridge.global_basis)
			if fitted:
				port.set_stage("inbound")
				port.ring_bell()
				cue.call("shutter",Fleet.BEACON+Vector3.UP,-7.0)
				cue.call("ferry_horn",Fleet.BERTH,-8.0)
				startled.emit(Fleet.BEACON,6.0)
				defend(Fleet.BEACON,"beacon")
				# The straight bearing from the lens port runs through the tower.
				step(Fleet.BEACON+Vector3(-1.82,0,-1.24),"Guard the beacon")
		2:
			if not port.ship_berthed(): return
			# The boat is safely alongside. The light has done its job.
			cargo=Vector3.INF
			alarm=0.0
			if not _rounded and (at.x < Fleet.BEACON.x-1.0 or at.z > Fleet.BEACON.z+0.6):
				_rounded = true
				goal(JETTY,"Reach the jetty")
				cue.call("bell",Fleet.MOOR,-9.0)
			elif not _rounded:
				instruction="Round the beacon"
			if at.distance_to(JETTY)<1.48 or at.z>25.3:
				port.set_stage("moor")
				cue.call("line_ashore",Fleet.MOOR,-6.0)
				port.ring_bell()
				cue.call("ferry_horn",Fleet.MOOR,-6.0,0.88)
				startled.emit(JETTY,5.15)
				step(Fleet.MOOR,"Tie the bow line","tie the line")
		3:
			if progress(delta,using,1.52):
				port.set_stage("secured",false)
				cue.call("skiff",Fleet.BERTH,-12.0)
				step(Davit.STATION,"Receive the medicine")
		4:
			if not davit.advance(self,delta): return
			if verb == "":
				goal(Davit.STATION,"Take the medicine","take the case")
				cue.call("gate",Davit.STATION,-12.0)
			if progress(delta,using,.69):
				davit.release(self)
				step(JETTY,"Bring the medicine ashore")
		5:
			if at.z<25.1 and at.distance_to(JETTY)<1.64 and runner._reached:
				var nameplate := runner.person.identity
				step(runner.person.global_position,"Bring the medicine to "+nameplate,"give "+nameplate+" the case")
		6:
			var given := progress(delta,using,1.21,.47)
			runner.receive(self,work)
			if given:
				startled.emit(runner.person.position,3.8)
				step(runner.person.position,"Protect "+runner.person.identity)
		7:
			if runner.deliver(self,at,delta):
				defend(port.get_node("FishersSledge").position,"medicine")
				earned(state,"Keep the sled safe",0)

func draw_status(hud,camera:Camera3D,feet:Vector3) -> void:
	if stage != 7:
		super.draw_status(hud,camera,feet)
		return
	hud.context_action("")
	var mark := runner.person.global_position+Vector3.UP*2.15
	var here := feet.distance_squared_to(objective)<23.0 and camera.is_position_in_frustum(mark-Vector3.UP*.94)
	hud.guide(camera,mark,here)
	hud._condition.text = instruction

func stance(_at:Vector3) -> Vector3:
	return Davit.POST if stage==4 else Vector3.INF

func hand_position(_at: Vector3) -> Vector3:
	match stage:
		0: return port._sled_lens.global_position+Vector3.UP*0.045
		1:
			return _service
		3: return Fleet.MOOR+Vector3(0.13,0.61,0)
		4: return davit.case.to_global(Davit.HANDLE)
		6: return runner.hand_position()
	return Vector3.INF

func _exit_tree() -> void:
	if port.water:
		port.water.set_shader_parameter("headway",0.0)
		port.water.set_shader_parameter("vessel",Vector2(1000,1000))
