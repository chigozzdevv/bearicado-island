extends RefCounted
## Six split lengths from the river make one brace. They stay at the
## lodge, in the keeper's grip or on the chosen entrance.
const Batch := preload("res://world/scenery/batch.gd")
const Portage := preload("res://characters/defender/portage.gd")
const RACK := Vector3(-1.61,.012,-.875)
const ARCH := Vector3(-6.05,0,-9.29)
const CORNER := Vector3(-6.05,0,.21)
const LANDING := Vector3(-1.49,0,.23)
const HANDLE := Vector3(0,.18,.015)
const TIME := .85
var haul := Portage.new()
var _stack: Array[Node3D] = []
var _load: Node3D
var _source := Transform3D.IDENTITY
var _work := 0.


static func prepare(parent: Node3D, palette: Dictionary) -> void:
	Batch.mount(parent,palette,"BraceCrib",_crib)
	Batch.mount(parent,palette,"BraceBundle",_boards)


static func _crib(g: Batch) -> void:
	for side: float in [-1,1]:
		var x := .56*side
		g.board(Vector3(x,.13,0),Vector3(.142,.26,.74),"dark")
		g.board(Vector3(x,.38,-.248),Vector3(.116,.76,.116),"dark")
		g.board(Vector3(x,.75,-.248),Vector3(.127,.14,.121),"red_boards")
		g.board(Vector3(x,.84,-.248),Vector3(.143,.056,.145),"snow")
	for i in 4:
		g.board(Vector3(0,.27,.15*i-.21),Vector3(1.69,.06,.142),"wood")


static func _boards(g: Batch) -> void:
	for i in 6:
		var y := (floorf(i/3.)-.5)*.084
		var z := (i%3-1)*.117
		g.board(Vector3(0,y,z),Vector3(1.46+.046*sin(i*8.),.078,.112),"wood" if i%3==0 else "pale")
	for side: float in [-1,1]:
		var x := side*.514
		for s: float in [-1,1]:
			g.board(Vector3(x,0,s*.175),Vector3(.064,.178,.013),"blue_boards")
			g.board(Vector3(x,s*.085,0),Vector3(.064,.013,.35),"blue_boards")
		g.beam(Vector3(side*.27,.078,0),HANDLE+Vector3.RIGHT*side*.088,.026,"iron")
	g.pole(HANDLE+Vector3.LEFT*.128,HANDLE+Vector3.RIGHT*.128,.026,.026,Color("d9a14d"),9,Batch.WOOD)


func build(night, count: int) -> void:
	var winter = night._winter
	var rack := Batch.mount(night,winter._materials,"BraceCrib",_crib)
	rack.position = RACK
	winter._solid(rack,Vector3(0,.192,0),Vector3(1.604,.382,.53)).set_meta(&"rack",true)
	for i in count:
		var package := Node3D.new()
		night.add_child(package)
		Batch.mount(package,winter._materials,"BraceBundle",_boards)
		package.position = RACK+Vector3(0,.39+.268*i,0)
		_stack.append(package)
	night._player._hands.haul = haul


func loaded() -> bool:
	return is_instance_valid(_load)


func pickup_goal(feet: Vector3) -> Vector3:
	# Round the corner of the lodge before approaching the bundle.
	if feet.z< -8.47 and feet.x> -5.76: return ARCH
	if feet.z< -2.13 and feet.x<3.86: return CORNER
	return LANDING


func collect(night, delta: float) -> void:
	var player = night._player
	var hud = night._hud
	var at: Vector3 = player.global_position
	var camera: Camera3D = player.view_camera()
	var bundle := _stack.back() as Node3D
	var grip := bundle.to_global(HANDLE)
	var goal := pickup_goal(at)
	var close := at.distance_squared_to(grip)<4.0
	night.action.offer("timber" if close else "",grip if close else Vector3.INF,bundle if close else null)
	var working: bool = close and night.repair_held
	if working:
		if player.hold_point(grip): _work += delta
	else:
		_work = 0.
	hud.working = working
	if _work>=TIME:
		_source = bundle.global_transform
		_load = _stack.pop_back()
		haul.take(bundle,HANDLE,Vector3(-.368,-.145,-.661),Basis(Vector3.UP,-1.34),.75)
		night._cue("board_step",grip,-9)
		night.release_work()
		night.action.clear()
		_work = 0.
		return
	hud.situate(at,-camera.global_basis.z,goal,false,PackedVector2Array())
	hud.guide(camera,grip+Vector3.UP*.48 if goal==LANDING else goal+Vector3.UP*1.41,close)
	var task := "Collect Mara’s timber"
	if close:
		task = hud.hold_prompt("take the timber",_work/TIME)
	else:
		hud.context_action("")
	hud._condition.text = "%s  ·  %ds" % [task,ceili(night.round.remaining-4.)]


func place(grip: Vector3, post: String, fraction: float) -> void:
	var axis := Basis(Vector3.UP,PI/2 if post=="river" else 0.)
	haul.lower(grip-axis*HANDLE,minf(fraction,.999),.11,axis)


func consume() -> void:
	haul.item = null
	_load.queue_free()
	_load = null


func stop(player) -> void:
	if loaded():
		haul.item = null
		_load.global_transform = _source
		_stack.append(_load)
		_load = null
	player._hands.haul = null
