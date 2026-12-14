extends RefCounted
## Cut one of the logs on the stacker. The sawn length replaces the same
## length of round timber on the feed side as it passes the frame.
const Batch := preload("res://world/scenery/batch.gd")
const Saw := preload("res://world/scenery/sawmill.gd")
const HANDLE := Saw.GRIP+Vector3.UP*Saw.SLAT
const LIFT := Saw.RACK+Vector3.UP*.814
const TRAVEL := 6.85
const LENGTH := 1.737
const SLOT := Vector3(1.748,.852,.176)
var clutch: MeshInstance3D
var holder: Node3D
var shutter: StaticBody3D
var _crank: MeshInstance3D
var _sash: MeshInstance3D
var _press: MeshInstance3D
var _planks: Array[MeshInstance3D] = []
var _clip: MeshInstance3D
var _dust: CPUParticles3D
var _feed: MeshInstance3D
var _start: Vector3
var _time := 0.
var _angle := 0.
var _slot := PhysicsShapeQueryParameters3D.new()

func fit(site, log_piece: MeshInstance3D) -> void:
	var mat: Dictionary = site.world._materials
	_feed = log_piece
	clutch = Batch.mount(site,mat,"Clutch",Saw.clutch)
	clutch.position = Saw.PIVOT
	clutch.rotation.x = -.34
	_crank = Batch.mount(site,mat,"MillCrank",Saw.crank)
	_crank.position = Saw.CUT+Vector3(.027,1.39,.426)
	_sash = Batch.mount(site,mat,"Sash",Saw.sash)
	_sash.position = Saw.CUT+Vector3.UP*.588
	_press = Batch.mount(site,mat,"Press",Saw.press)
	_press.position = Saw.RACK+Vector3.UP*.354
	holder = site.world._branch(site,"FreshBoards",Saw.RACK)
	for i in 3:
		var plank := Batch.mount(holder,mat,"Board",Saw.plank)
		plank.position.y = (i-1)*Saw.SLAT
		_planks.append(plank)
	_clip = Batch.mount(holder,mat,"Yoke",Saw.yoke)
	_clip.position.y = Saw.SLAT
	_clip.visible = false
	holder.visible = false
	Batch.mount(site,mat,"BoardFence",Saw.fence).position = Saw.POST
	for side in [-.879,.879]:
		site.world._solid(site,Saw.POST+Vector3(side,.65,0),Vector3(.235,1.303,.363))
	_slot.collision_mask = 2|8
	_slot.shape = BoxShape3D.new()
	_slot.shape.size = SLOT+Vector3(.038,.1,.112)
	_slot.transform.origin = Saw.POST+Saw.CENTER
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.position = Saw.CUT+Vector3(.132,.617,.131)
	_dust.direction = Vector3(.35,.82,.59)
	_dust.spread = 47.
	_dust.amount = 65
	_dust.lifetime = .56
	_dust.initial_velocity_min = .86
	_dust.initial_velocity_max = 2.71
	_dust.gravity = Vector3.DOWN*8.46
	_dust.angular_velocity_max = 537.
	var chip := BoxMesh.new()
	chip.size = Vector3(.009,.047,.016)
	chip.material = mat.cut
	_dust.mesh = chip
	site.add_child(_dust)


func run(delta: float, cue: Callable) -> bool:
	if _time >= TRAVEL: return true
	if _time == 0.:
		_start = _feed.global_position
		cue.call("sawmill",Saw.CUT,-6.)
	var old := _time
	_time += delta
	var speed := smoothstep(0,.68,_time)-smoothstep(4.85,6.61,_time)
	_angle += speed*delta*19.4
	_crank.rotation.z = -_angle
	_sash.position.z = Saw.CUT.z+.048*sin(_angle)
	var center := lerpf(_start.x,Saw.RACK.x,smoothstep(.22,5.86,_time))
	var end := center+LENGTH*.5
	var cut := clampf((end-Saw.CUT.x)/LENGTH,0.,1.)
	_dust.emitting = cut>0. and cut<1.
	_feed.visible = cut<1.
	_feed.scale.x = maxf(.001,1.-cut)
	_feed.global_position = Vector3(center-LENGTH*.5*cut,_start.y,Saw.CUT.z)
	holder.visible = cut>0.
	var lift := smoothstep(5.78,TRAVEL,_time)
	_press.position.y = lerpf(.354,.657,lift)
	var y := lerpf(_start.y,LIFT.y,lift)
	y -= .083*(smoothstep(4.11,5.02,_time)-lift)
	holder.position = Vector3(end-LENGTH*.5*cut,y,Saw.CUT.z)
	holder.scale.x = maxf(.001,cut)
	_clip.visible = _time>5.28
	_clip.scale.y = maxf(.001,smoothstep(5.28,5.8,_time))
	if old<5.68 and _time>=5.68: cue.call("gate",Saw.RACK,-9.,1.16)
	return _time >= TRAVEL


func obstructed() -> bool:
	return not holder.get_world_3d().direct_space_state.intersect_shape(_slot,1).is_empty()


func position_boards(haul, fraction: float) -> void:
	haul.lower(Saw.POST+Saw.CENTER,minf(fraction*1.41,.999),.23)
	_clip.visible = fraction<1.
	for i in _planks.size():
		var plank := _planks[i]
		var open := smoothstep(.673,.878,fraction)
		plank.position.y = (i-1)*lerpf(Saw.SLAT,.284,open)
		plank.rotation.x = 1.571*smoothstep(.772,1.,fraction)
	if fraction>=1.:
		haul.lower(Saw.POST+Saw.CENTER,1.,.23)


func fasten(site) -> void:
	shutter = site.world._solid(site,Saw.POST+Saw.CENTER,SLOT)
	shutter.name = "MillFence"
