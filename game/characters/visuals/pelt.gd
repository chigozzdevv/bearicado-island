extends RefCounted
## Cross sections describe the longitudinal contour in metres: Z, height of
## center, half-width and half-height. The same sampled surface anchors its fur.
enum Region { BODY, HEAD, JAW }
const SIDES := 44
const FUR := preload("res://characters/visuals/pelt.gdshader")
const GUARD := preload("res://characters/visuals/guard.gdshader")
const UNDERCOAT := preload("res://assets/textures/bear/underfur.png")
const LOCKS := preload("res://assets/textures/bear/guard.png")
const DARK := Color("#504032")
const BROWN := Color("#75604b")
const RUFF := Color("#9c876e")
const MUZZLE := Color("#ab9274")
var coat := ShaderMaterial.new()
var limb := ShaderMaterial.new()
var locks := ShaderMaterial.new()

func _init() -> void:
	coat.shader = FUR
	coat.set_shader_parameter("underfur", UNDERCOAT)
	limb = coat.duplicate()
	limb.set_shader_parameter("flowing_uv", false)
	locks.shader = GUARD
	locks.set_shader_parameter("locks", LOCKS)


func dress(parent: Node3D, profile: Array[Vector4], region: Region) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections: Array[Vector4] = []
	for index in profile.size() - 1:
		var prev := profile[maxi(0, index - 1)]
		var next := profile[mini(profile.size() - 1, index + 2)]
		for step in 4:
			var weight := step * 0.25
			var section := profile[index].cubic_interpolate(profile[index + 1], prev, next, weight)
			sections.append(section)
	sections.append(profile[-1])
	for row in sections.size():
		var p := sections[row]
		for side in range(SIDES + 1):
			var angle := TAU * side / SIDES
			var pt := _point(p, angle)
			var along := _point(sections[mini(sections.size() - 1, row + 1)], angle) - _point(sections[maxi(0, row - 1)], angle)
			var around := _point(p, angle + 0.01) - _point(p, angle - 0.01)
			surface.set_normal(around.cross(along).normalized())
			surface.set_color(_color(pt, angle, region).srgb_to_linear())
			var flow := p.x * (1.95 if region == Region.BODY else 2.8)
			flow += (1.0 - sin(angle)) * (0.78 if region == Region.BODY else 0.18)
			surface.set_uv(Vector2((float(side) / SIDES) * (5.0 if region == Region.BODY else 3.0), flow))
			surface.add_vertex(pt)
		if row == 0:
			continue
		for side in SIDES:
			var i := (row - 1) * (SIDES + 1) + side
			var down := i + SIDES + 1
			for k in [i, down, i + 1, i + 1, down, down + 1]:
				surface.add_index(k)
	var coat_mesh := MeshInstance3D.new()
	coat_mesh.name = "Undercoat"
	coat_mesh.mesh = surface.commit()
	coat_mesh.material_override = coat
	parent.add_child(coat_mesh)
	if region != Region.JAW:
		_add_guard(parent, sections, region)


func _point(p: Vector4, angle: float) -> Vector3:
	var ripple := 1.0 + 0.010 * sin(5.0 * angle + p.x * 4.0) + 0.008 * sin(7.0 * angle - p.x * 2.9)
	return Vector3(cos(angle) * maxf(0.004, p.z) * ripple, p.y + sin(angle) * maxf(0.004, p.w) * ripple, p.x)


func _color(pt: Vector3, angle: float, region: Region) -> Color:
	var dorsal := smoothstep(-0.36, 0.83, sin(angle))
	var guard := 0.5 + 0.5 * sin(pt.z * 7.5 + sin(angle * 5.0) * 0.82)
	if region == Region.HEAD:
		var snout := 1.0 - smoothstep(-0.65, -0.33, pt.z + absf(pt.x) * 0.13)
		var cheek := exp(-pow((pt.z + 0.26) / 0.22, 2.0)) * smoothstep(0.53, 0.91, absf(cos(angle)))
		var temple := DARK.lerp(BROWN, dorsal * 0.78 + guard * 0.12).lerp(RUFF, cheek * 0.34)
		return temple.lerp(MUZZLE, snout * (0.75 + dorsal * 0.25))
	if region == Region.JAW:
		return DARK.lerp(MUZZLE, clampf(-pt.z * 1.25, 0.0, 0.72))
	var shoulder := exp(-pow((pt.z + 0.41) / 0.64, 2.0))
	var frosting := dorsal * shoulder * (0.40 + guard * 0.27)
	return DARK.lerp(BROWN, 0.15 + 0.70 * dorsal).lerp(RUFF, frosting)


func _add_guard(parent: Node3D, sections: Array[Vector4], region: Region) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 62031 + region
	var head := region == Region.HEAD
	var count := 114 if head else 490
	for lock in count:
		var section := sections[rng.randi_range(2, sections.size() - 4)]
		if head and section.x < -0.48:
			continue
		var angle := rng.randf_range(0, TAU)
		var center := _point(section, angle)
		if not head and (sin(angle) < -0.29 or section.x > 1.45):
			continue
		var normal := Vector3(cos(angle), sin(angle), 0.0)
		var width := rng.randf_range(0.016, 0.045) * (0.56 if head else 1.0)
		var fall := rng.randf_range(0.058, 0.13) * (0.62 if head else 1.0)
		var direction := (Vector3.BACK * (0.36 + smoothstep(-0.4, 0.9, sin(angle))) + Vector3.DOWN * (0.45 + absf(cos(angle)))).normalized()
		var tangent := normal.cross(direction).normalized() * width
		var base := center - normal * (0.009 if head else 0.018)
		var tip := center + direction * fall + normal * (0.010 if head else 0.015)
		var tint := _color(center, angle, region).lerp(RUFF, rng.randf_range(0.0, 0.08)).srgb_to_linear()
		var points := [base - tangent, base + tangent, tip + tangent * 0.74, tip - tangent * 0.74]
		var uvs := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
		for index in [0, 2, 1, 0, 3, 2]:
			surface.set_color(tint)
			surface.set_normal(normal)
			surface.set_uv(uvs[index])
			surface.add_vertex(points[index])
	var fringe := MeshInstance3D.new()
	fringe.name = "GuardHairs"
	fringe.mesh = surface.commit()
	fringe.material_override = locks
	fringe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fringe)
