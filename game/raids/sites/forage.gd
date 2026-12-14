extends Node3D
## A fish taken from the rack is at risk until the bear reaches the ice.
## Interrupt the run and the catch drops where the bear let it go.
const Batch := preload("res://world/scenery/batch.gd")
const Catch := preload("res://world/scenery/catch.gd")
const Bear := preload("res://raids/night/pack/ursid.gd")
var thief: Bear
var bank := Vector3.ZERO
var stolen := 0
var saved := 0
var _catch: Array[MeshInstance3D] = []
var _fish: MeshInstance3D
var _first := Transform3D.IDENTITY
var _age := 0.
var _serial := 0
var _health := 0
var _spent := 0
var _stored: Array[int] = []
var _falling: Array[Dictionary] = []
var _cooldown := 0.

func rack(basket: Node3D, palette: Dictionary) -> void:
	var prize := Batch.mount(basket,palette,"Salmon",Catch.salmon)
	prize.position = Vector3(-.14,.322,.02)
	prize.rotation = Vector3(1.02,1.34,.14)
	_catch.append(prize)
	process_priority = 4
	set_process(false)

func store(index: int) -> void:
	_stored.append(index)

func take(b: Bear) -> bool:
	if thief or _cooldown>0. or _spent>=_stored.size() or b.kind=="old_red": return false
	_fish = _catch[_stored[_spent]]
	_spent += 1
	_serial = b.id
	_health = b.hp
	_first = _fish.global_transform
	_fish.reparent(self,true)
	thief = b
	b.pelt.fishing = true
	_age = 0.
	b.left = .46
	bank = Vector3(17.6,.03,-9.6 if b.global_position.z < -8.45 else -6.68)
	set_process(true)
	return true

func flee(b: Bear, delta: float, paths) -> bool:
	if b!=thief or b.id!=_serial or b.hp<_health: return false
	var point: Vector3 = paths.waypoint(b,bank,delta) if paths else bank
	b.travel_to(point,2.38 if b.kind=="cub" else 2.11,delta)
	return true

func advance(delta: float, site) -> void:
	_cooldown = maxf(0.,_cooldown-delta)
	if thief:
		_age += delta
		var point := thief.global_position
		var spilled := thief.hp<_health or thief.id!=_serial or thief.state=="stagger"
		if not spilled and point.x<19.76 and thief.state!="feed":
			thief.stop()
			thief.state="feed"
			thief.left=2.2
		var eaten := thief.state=="feed" and thief.left<=.3
		# A blocked path costs the bear its meal, never the player.
		if spilled or eaten or (_age>7.45 and thief.state!="feed"):
			thief.pelt.fishing = false
			_cooldown = 2.
			if eaten and not spilled:
				stolen += 1
				_fish.hide()
				site.strike(27)
			else:
				saved += 1
				var speed := thief._momentum*Vector3(1,0,1)*.52
				_falling.append({"fish":_fish,"velocity":speed+Vector3.UP*.48,"t":0.})
			thief = null
			_fish = null
	for i in range(_falling.size()-1,-1,-1):
		var fall: Dictionary = _falling[i]
		var fish: Node3D = fall.fish
		fall.velocity.y -= delta*9.81
		fish.position += fall.velocity*delta
		fall.t += delta
		fish.rotation.x = lerp_angle(fish.rotation.x,PI*.49,minf(delta*8.,1.))
		fish.rotation.z *= exp(-delta*6.)
		if fish.position.y<.143:
			fish.position.y = .143
			fall.velocity *= Vector3(.66,-.19,.66)
			if fall.velocity.y<.43 or fall.t>1.8:
				site.cue.call("snow_step",fish.global_position,-11.,1.25)
				_falling.remove_at(i)

func _process(_delta: float) -> void:
	if not is_instance_valid(thief):
		set_process(false)
		return
	var jaws := thief.pelt.mouth()
	var bite := Transform3D(jaws.basis.orthonormalized(),jaws.origin)
	bite.basis *= Basis(Vector3.BACK,.135*sin(_age*7.)-.12)
	var grip := smoothstep(0,.39,_age)
	if thief.state=="feed": bite.basis = bite.basis.scaled_local(Vector3.ONE*maxf(.01,smoothstep(.22,1.48,thief.left)))
	_fish.global_transform = _first.interpolate_with(bite,grip)

func _exit_tree() -> void:
	if is_instance_valid(thief): thief.pelt.fishing = false
