extends Node3D
## A tap belongs to a single physical target. Only the task can award completion.
var key := ""
var point := Vector3.INF
var busy := false
var _time := 0.0
var _stationary := 0.0
var _unreachable := 0.0
var _prop: Node3D
var _lit := {}
var _tint := ShaderMaterial.new()
var _glow := MeshInstance3D.new()

func _ready() -> void:
	_tint.shader = preload("res://characters/defender/attention.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.52
	var light := _tint.duplicate() as ShaderMaterial
	light.set_shader_parameter("halo",true)
	quad.material = light
	_glow.mesh = quad
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)
	hide()


func _restore() -> void:
	for mesh in _lit:
		if is_instance_valid(mesh) and mesh.material_overlay == _tint:
			mesh.material_overlay = _lit[mesh]
	_lit.clear()
	_prop = null
	hide()


func clear() -> void:
	_restore()
	key = ""
	point = Vector3.INF
	busy = false


func offer(id: String, at: Vector3, prop: Node3D = null) -> void:
	if id != key:
		if busy: get_parent().repair_held = false
		clear()
		key = id
	point = at
	if busy or not point.is_finite():
		_restore()
		return
	if _prop != prop:
		_restore()
		_prop = prop
		_tint.set_shader_parameter("handle", id in ["stock","parcel"])
		if prop:
			for mesh in prop.find_children("*","GeometryInstance3D",true,false):
				if not mesh.visible or not (mesh is MeshInstance3D or mesh is MultiMeshInstance3D): continue
				_lit[mesh] = mesh.material_overlay
				mesh.material_overlay = _tint
	_glow.global_position = point
	show()


func hit(camera: Camera3D, screen: Vector2) -> bool:
	if not visible or busy or not point.is_finite() or not camera.is_position_in_frustum(point): return false
	var center := camera.unproject_position(point)
	var r := clampf(center.distance_to(camera.unproject_position(point+camera.global_basis.x*0.115)),38.0,86.0)
	if center.distance_to(screen) < r: return true
	if key != "timber" or not is_instance_valid(_prop): return false
	var local := _prop.to_local(camera.project_position(screen, -camera.to_local(_prop.global_position).z))
	return absf(local.x) < 0.49 and local.y > -0.05 and local.y < 0.5 and absf(local.z) < 0.36


func start() -> void:
	if busy or key.is_empty(): return
	busy = true
	_time = 0
	_unreachable = 0.0
	_stationary = 0.0
	_restore()
	get_parent().repair_held = true


func tick(delta: float, player) -> void:
	if not busy: return
	_time += delta
	# Keep the approach stick held during the reach. A new movement away cancels it.
	var movement: Vector3 = player._movement_target()
	if movement.length_squared() < 0.01: _stationary += delta
	elif _stationary < 0.12: _stationary = 0
	var leaving := false
	if point.is_finite() and _stationary >= 0.12:
		var away: Vector3 = (player.global_position - point) * Vector3(1,0,1)
		leaving = movement.dot(away.normalized()) > 2.8
	# Keep a moving machine engaged while the path is obstructed. Looking
	# away in combat pauses work, but the same grip can be regained nearby.
	var working: bool = key.begins_with("work") and not player.reach._blocked and player.reach._close
	if working and player.reach.contact: _time = 0.0
	if working or player.reach.contact or player.reach.weight >= 0.05:
		_unreachable = 0.0
	else:
		_unreachable += delta
	if not get_parent().repair_held or leaving or _unreachable > 2.8 or _time > 18.0:
		get_parent().repair_held = false
		busy = false

func _exit_tree() -> void:
	_restore()
