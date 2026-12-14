extends RefCounted
## Motion in local metres. A stance moves the foot backwards at a constant
## rate. The return crosses above the snow and eases into the next plant.


static func foot(cycle: float, stance: float, reach: float, clearance: float) -> Vector2:
	var phase := fposmod(cycle, 1.0)
	if phase < stance:
		return Vector2(lerpf(reach, -reach, phase / stance), 0.0)
	var swing := (phase - stance) / (1.0 - stance)
	var eased := swing * swing * (3.0 - 2.0 * swing)
	return Vector2(lerpf(-reach, reach, eased), sin(swing * PI) * clearance)


# A paw peels away from the back of the print. The wrist folds first, then
# reaches forward and starts sweeping back before the next contact.
static func paw(phase: float, stance: float, stride: float, run: float, fore: bool) -> Vector3:
	var reach := stride*stance*.5
	if phase <= stance:
		return Vector3(reach-stride*phase,0.,0.)
	var t := (phase-stance)/(1.0-stance)
	var lift := lerpf(.113, .234 if fore else .188, run)
	var crest := .42 if fore else .35
	var sweep := stride*(1.-stance)
	var folded := Vector3(-reach*.19,lift,-.47 if fore else -.52)
	if t < crest:
		return Vector3(-reach,0,0).bezier_interpolate(
			Vector3(-reach-sweep*crest/3.,lift*.25,-.28),
			folded-Vector3(reach*.71,0,.065),folded,t/crest)
	var remaining := (1.-crest)/crest
	return folded.bezier_interpolate(folded+Vector3(reach*.71,0,.065)*remaining,
		Vector3(reach+sweep*(1.0-crest)/3.,lift*.11,.23),
		Vector3(reach,0,0),(t-crest)/(1.-crest))


# Running boot track in metres forward, sole clearance and pitch. During
# support the toe stays over the same patch of ground as the heel rolls up.
# In flight the heel folds first, then the knee leads the foot through.
static func running_foot(phase: float, stance: float, stride: float, sprint: float) -> Vector3:
	var support := stride * stance
	var landing := support * .375
	var strike := Vector3(landing, 0, .065)
	var push := Vector3(landing - support, 0, -.61)
	if phase < stance:
		var contact := phase / stance
		var roll := strike.z * (1.0 - smoothstep(0, .23, contact))
		var release := maxf(0.0, (contact - .75) / .25)
		roll += push.z * release * release * (2.5 - 1.5*release)
		return Vector3(landing - stride * phase, 0, roll)

	var t := (phase - stance) / (1.0 - stance)
	var recovery := Vector3(-.627 - .031*sprint, .142 + .043*sprint, -1.22)
	var pass_under := Vector3(.015, .087 + .055*sprint, -.55)
	var reach := Vector3(landing + .069 + .014*sprint, .060 + .036*sprint, .018)
	# Match ground velocity at both ends. The boot is already travelling
	# backwards relative to the hips by the time it meets the snow.
	var sweep := stride * (1.0 - stance)
	if t < .24:
		return push.bezier_interpolate(push + Vector3(-.08*sweep, .041, -.22),
			recovery + Vector3(-.071,-.022,.024), recovery, t/.24)
	if t < .60:
		return recovery.bezier_interpolate(recovery + Vector3(.1065,.033,-.036),
			pass_under - Vector3(.209,-.059,.334), pass_under, (t-.24)/.36)
	if t < .86:
		return pass_under.bezier_interpolate(pass_under + Vector3(.151,-.043,.241),
			reach + Vector3(0,.019,-.066), reach, (t-.60)/.26)
	return reach.bezier_interpolate(reach + Vector3(0,-.010,.036),
		strike + Vector3(sweep*.14/3.,.014,0), strike, (t-.86)/.14)


static func joint_angles(forward: float, down: float, upper: float, lower: float, bend := 1.0) -> Vector2:
	var distance := clampf(Vector2(forward, down).length(), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var knee := acos(clampf((upper * upper + lower * lower - distance * distance) / (2.0 * upper * lower), -1.0, 1.0))
	var hip := acos(clampf((upper * upper + distance * distance - lower * lower) / (2.0 * upper * distance), -1.0, 1.0))
	return Vector2(atan2(forward, down) + bend * hip, -bend * (PI - knee))


# Keep the sole over one patch of ground through the supported part of a
# stride. Each actor has two locks, including actors following curved paths.
var plants := [Vector3.INF,Vector3.INF]
var _last := Vector3.INF
var _travelling := false

func travelled(actor: Node3D, expected: float) -> float:
	var root := actor.global_position
	var jump := not _last.is_finite() or root.distance_squared_to(_last)>0.65
	if jump or expected <= 0.0:
		plants.fill(Vector3.INF)
		_travelling = false
	var distance := 0.0 if jump else Vector2(root.x-_last.x,root.z-_last.z).length()
	_last = root
	if distance > 0.00001 and expected>0: _travelling = true
	# Portraits and animation previews also run the cycle in place.
	return distance/maxf(0.1,actor.global_basis.z.length()) if _travelling else expected

func ankle(actor: Node3D, index: int, nominal: Vector3, phase: float, stance: float, amount: float) -> Vector3:
	if not _travelling or phase>=stance or amount<0.24:
		plants[index] = Vector3.INF
		return nominal
	if not plants[index].is_finite(): plants[index] = actor.to_global(nominal)
	var target: Vector3 = actor.to_local(plants[index])
	var offset := target - nominal
	# Blend out to the toe on release. Limit the correction for sudden turns.
	var pin := smoothstep(0.24,0.75,amount)*(1.0-smoothstep(stance*0.79,stance,phase))
	offset.y = 0
	offset.x = clampf(offset.x,-0.105,0.105)
	return nominal + offset.limit_length(0.19)*pin

# Only actors crossing a bank or a step need surface probes. A plant stays
# in the same patch of snow until the boot lifts or the actor turns.
class Grade:
	const TOE := .203
	const HEEL := .096
	var height := [0.,0.]
	var angle := [0.,0.]
	var _toe := [Vector3.INF,Vector3.INF]
	var _heel := [Vector3.INF,Vector3.INF]
	var _samples := [Vector2.ZERO,Vector2.ZERO]
	var _ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.DOWN,1)

	func _level(space: PhysicsDirectSpaceState3D, at: Vector3) -> float:
		_ray.from = at+Vector3.UP*.172
		_ray.to = at-Vector3.UP*.19
		var hit := space.intersect_ray(_ray)
		if hit.is_empty() or hit.normal.y<.76: return 0.
		return hit.position.y-at.y

	func adapt(actor: Node3D, foot: int, ankle: Vector3, delta: float) -> void:
		var frame := actor.global_transform
		var toe := frame*Vector3(ankle.x,0.,ankle.z-TOE)
		var heel := frame*Vector3(ankle.x,0.,ankle.z+HEEL)
		if _toe[foot].distance_squared_to(toe)>.000144 or _heel[foot].distance_squared_to(heel)>.000144:
			_toe[foot] = toe
			_heel[foot] = heel
			var space := actor.get_world_3d().direct_space_state
			var front := _level(space,toe)
			var back := _level(space,heel)
			var pitch := clampf(atan2(front-back,TOE+HEEL),-.339,.339)
			_samples[foot] = Vector2(maxf(front-TOE*sin(pitch),back+HEEL*sin(pitch)),pitch)
		var sample: Vector2 = _samples[foot]
		height[foot] = move_toward(height[foot],sample.x,delta*1.72)
		angle[foot] = move_toward(angle[foot],sample.y,delta*6.58)
