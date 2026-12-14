extends RefCounted
## Daytime activity in the same yard as the fight. Only the running world advances this clock.
const Cycle := preload("res://world/island_cycle.gd")
const STATIONS := {
	"timber": Vector3(-6.1, 0, 3.95),
	"stock": Vector3(5.19, 0, -1.60),
	"bell": Vector3(5.79, 0, 4.42)
}
const HEIGHTS := {"timber":1.93, "stock":2.15, "bell":2.62}
const TASKS := {"timber":"Collect timber for repairs", "stock":"Collect supplies  ·  +12 reserve", "bell":"Ring the bell"}
var delivery := preload("res://outpost/delivery.gd").new()
var active := false
var stores := {}
var remaining := 60.0
var _pickups := {}
var _waiting := false
var _progress := 0.0
var _held_item: Node3D
var _origin := Transform3D.IDENTITY
var _grip := Vector3.ZERO
var _lift := 0.0
var _draw_length := 0.0
var _toward := Vector3.ZERO
var _near := ""
var _service := ""
var _last_pickup := ""
var _guided := false
var _look_revision := 0
var _scroll := preload("res://ui/river_scroll.gd").new()
var _poll := 0.0
var _kind := ""
var _forecast := {}
var _outlook := {}
var _ice := 0.0
var _goal_ice := 0.0
var _hud
var _game

func attach(game) -> void:
	_game = game
	_hud = game._hud
	_hud._play.add_child(_scroll)
	_hud.note = _scroll

func clear() -> void:
	_put_back()
	delivery.clear()
	active = false
	_kind = ""
	_poll = 0
	_scroll.dismiss()
	if _hud: _hud.clear_guide()
	for item in _pickups.values(): item.hide()

func price_changed() -> void:
	# The next gameplay frame updates the price, pack impact and warning
	# together. Keep the current message intact while the game is paused.
	_poll = 0.0

func poll(delta: float) -> void:
	_poll -= delta
	if _poll <= 0:
		_poll = 0.5
		_forecast = Cycle.reading(_game._expansion)
		var spec: Dictionary = _game._director.encounter
		if active:
			_outlook = Cycle.Ice.plan(spec,_forecast.kind)
			if _kind != _forecast.kind and _game._night: _game._night.prepare_pack(_outlook.waves)
		var shift := int(_outlook.change) if active else int(spec.get("weather_bears",0))
		var upcoming: bool = not active and spec.get("conditions",_forecast.kind)!=_forecast.kind
		_hud.forecast(_forecast,shift,upcoming,int(_outlook.count) if active else 0)
		_game._update_regalia()
		if _kind != _forecast.kind:
			var entering := _kind.is_empty()
			_kind = _forecast.kind
			if active:
				_goal_ice = Cycle.ice_cover(_kind)
				if entering:
					_ice = minf(_goal_ice,0.16)
					_game.get_node("Winter").show_channel(_ice)
				_game.get_node("Winter").set_market_storm(0.5 if _kind=="thaw" else (_forecast.drop if _forecast.fresh else 1.0))
				if not entering and _kind in ["red","storm","frost"]:
					remaining = maxf(remaining, 30.0)
			if _kind == "offline" or _kind == "calm":
				_scroll.dismiss()
			elif active or not entering:
				var message := Cycle.Ice.warning(_forecast,spec,_outlook) if active else Cycle.alert(_forecast,false)
				_scroll.begin(message,_kind == "thaw")
				if active and _kind in ["red","storm"]:
					_game._villagers.spot("river", Vector3(19, 0, 2))
	if active and _ice != _goal_ice:
		_ice = move_toward(_ice,_goal_ice,delta*0.18)
		_game.get_node("Winter").show_channel(_ice)
	_scroll.advance(delta)

func begin() -> void:
	clear()
	active = true
	remaining = 60.0
	_progress = 0
	_near = ""
	_service = ""
	_last_pickup = ""
	_guided = false
	var spec: Dictionary = _game._director.encounter
	stores = Cycle.provisions(spec)
	var winter = _game.get_node("Winter")
	if _pickups.is_empty():
		_pickups["timber"] = winter.timber_bundle(STATIONS.timber + Vector3.UP*0.871)
		var kit := preload("res://outpost/watch_bell.gd").supply_tin()
		winter.add_child(kit)
		kit.scale = Vector3.ONE*2.0
		kit.position = STATIONS.stock + Vector3.UP*1.45
		kit.rotation.y = -0.29
		_pickups["stock"] = kit
	for key in _pickups: _pickups[key].visible = not stores.has(key)
	winter.set_evening(true)
	winter.set_story_weather("ferry")
	winter.set_landing(_game._expansion.practice_owned("river"), false)
	winter.set_ridge(_game._expansion.practice_owned("ridge"), false)
	var site: String = _game._director.encounter.get("route","")
	_game._expansion.settle_world(winter,"",site if site!="harbour" else "")
	_game._night.stage_district()
	delivery.prepare(_game, winter)
	_game._set_watch_crew(true)
	_game._villagers.reset()
	_game._villagers.begin_watch()
	_game._night.posts.hide_markers()
	var player = _game._player
	var start := Vector3(-1.6,0.08,6.75)
	var target: Vector3 = STATIONS.timber
	if stores.has("timber"):
		start = Vector3(1.4,0.08,1.8)
		target = STATIONS.stock
		if stores.has("stock"):
			target = _station("bell")
			if not delivery.trail_site.is_empty():
				start = delivery.trailhead()
				target = delivery.guide(start,target)
				winter.set_route_light(delivery.trail_site)
				winter.get_node("Snowfall").position = start + Vector3.UP*7.0
	player.global_position = start
	var look := target - start
	player.set_view(atan2(-look.x,-look.z),-0.11)
	_waiting = _game._director.encounter.get("journey","") == "crossing" and not _game._director.encounter.get("replay",false)
	player.night_weapon(false,false)
	player.set_field_kit("lamp")
	_hud.night_controls(true)
	_hud.chapter_mode(true)
	for item in [_hud._switch,_hud._reload,_hud._power,_hud._ammo,_hud._enemy]:
		item.hide()
	poll(0.0)
	_draw(0.0)

func advance(delta: float) -> bool:
	if _waiting:
		var player = _game._player
		_waiting = remaining >= 60 and player._movement_target().is_zero_approx() and not _game._night.repair_held
	if not _waiting:
		remaining = maxf(0,remaining-delta)
	_game._villagers.advance(delta, true, false, _game._player.global_position)
	if not delivery.trail_site.is_empty():
		_game.get_node("Winter/Snowfall").position = _game._player.global_position + Vector3.UP*7.0
	_draw(delta)
	return remaining == 0

func _station(key: String) -> Vector3:
	return _game._villagers.bell_position() if key == "bell" else STATIONS[key]

func _put_back() -> void:
	if is_instance_valid(_held_item):
		_held_item.global_transform = _origin
	_held_item = null
	_lift = 0
	if _game and is_instance_valid(_game._villagers):
		_game._villagers._bell.cord.scale.y = 1.0
		_game._villagers._bell.cord.rotation.x = 0

func _grip_at(item: Node3D, feet: Vector3) -> Vector3:
	if _near == "timber":
		return Vector3(clampf(item.to_local(feet).x,-0.256,0.256),0.482,0)
	return Vector3(0,0.117,0)


func _offer(at: Vector3) -> void:
	var action = _game._night.action
	if _near == "bell":
		var bell = _game._villagers._bell
		action.offer(_near,bell.cord.to_global(bell.KNOT),bell.cord)
	elif not _near.is_empty():
		var item: Node3D = delivery.kit if _near=="parcel" else _pickups[_near]
		action.offer(_near,item.to_global(_grip_at(item,at)),item)
	else:
		action.offer(_service,Vector3.INF)


func _take(delta: float, player) -> void:
	var bell := _near == "bell"
	var point: Vector3
	if bell:
		point = _game._villagers._bell.tug(smoothstep(0.0,0.78,_lift))
	else:
		if not is_instance_valid(_held_item):
			_held_item = delivery.kit if _near=="parcel" else _pickups[_near]
			_origin = _held_item.global_transform
			_grip = _grip_at(_held_item,player.global_position)
		point = _held_item.to_global(_grip)
	# Approach the long face of the bench rather than reaching through its
	# solid end. The bell uprights leave a similar opening on either side.
	if _lift==0 and (_near=="timber" or bell):
		var centre := _station(_near)
		var feet: Vector3 = player.global_position
		var side := 1.0 if feet.z>=centre.z else -1.0
		var deep := 0.73 if bell else 0.86
		var end := 0.62 if bell else 1.08
		var across := point.x
		if absf(feet.x-centre.x)>end and absf(feet.z-centre.z)<deep-0.04:
			across = feet.x
		player.reach.stance = Vector3(across, centre.y, centre.z+side*deep)
	var mode := "pull" if bell else ("timber" if _near=="timber" else "tin")
	var ready: bool = player.hold_point(point,mode)
	if not bell: player.reach.grip_axis = _held_item.global_basis.x.normalized()
	if _lift == 0: _progress = player.reach.weight * 0.25 + player.reach.grasp * 0.15
	if not ready or player.reach.grasp < 0.86: return
	var before := _lift
	_lift = minf(1.0,_lift+delta/0.59)
	if before==0:
		_toward = player.global_position - point
		_toward.y = 0
		_draw_length = minf(0.65,_toward.length()*0.73)
		_toward = _toward.normalized()
		_game._play("thud",point,-20.0)
	if not bell: _move_load(player)
	_progress = 0.40+0.6*_lift

func _move_load(player) -> void:
	# Clear the stack before lowering to the left hip. Keep both the prop
	# and the palm attached to the same pivot as the wrist turns.
	var up := smoothstep(0.0,0.38,_lift)
	var draw := smoothstep(0.19,0.85,_lift)
	var lower := smoothstep(0.64,1.0,_lift)
	var offset := _toward*(_draw_length*draw) + _toward.cross(Vector3.UP)*0.34*smoothstep(0.44,1.0,_lift)
	offset.y = (0.19 if _near=="parcel" else 0.116)*up - 0.46*lower
	var turn := Basis(_toward,0.11*draw) * Basis(Vector3.UP,0.13*draw)
	_held_item.global_transform = Transform3D(turn*_origin.basis,_origin*_grip+offset-turn*(_origin.basis*_grip))
	player.reach.point = _held_item.to_global(_grip)

func face_route() -> void:
	_guided = active and _near.is_empty()
	_look_revision = _game._player.look_revision

func _follow_turn(player) -> void:
	if not _guided: return
	var stick: Vector2 = player.touch_input
	if not _near.is_empty() or _look_revision != player.look_revision or absf(stick.x) > 0.21 or stick.y > 0.1:
		_guided = false
		return
	if stick.y > -0.28: return
	var toward: Vector2 = _hud._turn_at - _hud._radar.feet
	if not toward.is_finite() or toward.length_squared() < 0.16: return
	var yaw := atan2(-toward.x,-toward.y)
	# Follow bends only while pushing straight ahead. Never turn around
	# to chase a marker the player has already passed.
	var angle := absf(wrapf(yaw-player._yaw_goal,-PI,PI))
	if angle > 1.6:
		_guided = false
	elif angle > 0.04:
		player.turn_toward(yaw,-0.11)

func _draw(delta: float) -> void:
	var player = _game._player
	var at: Vector3 = player.global_position
	var camera: Camera3D = player.view_camera()
	# Suggest timber first. A player who walks directly to another station
	# can still take supplies or ring the bell early.
	var closest := ""
	var shortest := 1.94
	for key: String in STATIONS:
		if stores.has(key): continue
		var distance := at.distance_to(_station(key))
		if distance < shortest:
			shortest = distance
			closest = key
	var optional := not delivery.parcel.is_empty() and stores.has("timber") and stores.has("stock")
	if optional and not delivery.carried and at.distance_to(delivery.destination) < 1.85:
		closest = "parcel"
	# Returning to the bench is deliberate. A second tap during the
	# handoff must never open a menu behind the player.
	var service := ""
	if closest.is_empty():
		var forward := -camera.global_basis.z
		var facing := Vector2(forward.x,forward.z).normalized()
		for key: String in ["timber","stock"]:
			if not stores.has(key): continue
			var to := _station(key) - at
			if to.length_squared() >= 2.25 * 2.25 or facing.dot(Vector2(to.x,to.z).normalized()) < 0.79:
				if key == _last_pickup: _last_pickup = ""
				continue
			if key == _last_pickup or player._turning: continue
			service = "shop" if key == "timber" else "crew"
			break
	if service != _service:
		_service = service
		_progress = 0
	if closest != _near:
		_put_back()
		_progress = 0
		_near = closest
	_game._night.action.tick(delta,player)
	_offer(at)
	var follow := false
	var holding: bool = (_near != "" or _service != "") and _game._night.repair_held
	if not holding:
		_progress = 0
		if _lift>0:
			_lift = maxf(0.0,_lift-delta*4.4)
			if _held_item:
				_move_load(player)
			else:
				_game._villagers._bell.tug(smoothstep(0.0,0.78,_lift))
		if _lift==0 and _held_item: _put_back()
	elif _service != "":
		_progress = 1.0
	else:
		_take(delta,player)
	if _progress >= 1.0 and (not _service.is_empty() or _lift >= 1.0):
		if not _service.is_empty():
			_game._night.repair_held = false
			_progress = 0.0
			player.reach.reset()
			_game.yard_requested.emit(_service)
			return
		if _near == "bell":
			_put_back()
			if delivery.carried and remaining > 0.0:
				stores["delivery"] = delivery.parcel
			if _game._night.journey in ["crossing","lamps"]:
				_game._night.on_foot = true
			_game._villagers.spot("gate", at)
			_game._villagers.advance(0.0, true, false, at)
			remaining = 0.0
			return
		_put_back()
		if _near == "parcel":
			delivery.collect()
			player.set_field_kit("case")
		else:
			follow = player.reach._manual <= 0.0 and player._movement_target().is_zero_approx()
			_last_pickup = _near
			stores[_near] = true
			_pickups[_near].hide()
			player.set_field_kit("stock" if stores.has("stock") else "timber")
			_game._play("board_step" if _near=="timber" else "lens_latch",at,-12.0)
		optional = not delivery.parcel.is_empty() and stores.has("timber") and stores.has("stock")
		_game._night.repair_held = false
		_progress = 0.0
		_near = ""
		_game._night.action.clear()
	var target := _near
	if target.is_empty():
		for key: String in ["timber","stock","bell"]:
			if not stores.has(key):
				target = key
				break
	var hike := not delivery.trail_site.is_empty() and stores.has("timber") and stores.has("stock")
	if hike and (at.distance_to(delivery.destination)<1.23 or at.distance_to(_game._night.field.objective)<2.5):
		_game._night.on_foot = true
		remaining = 0
		return
	var running := target == "bell" and (optional or hike) and _near.is_empty()
	var pos: Vector3 = delivery.destination if target == "parcel" else _station(target)
	if running:
		pos = delivery.guide(at,pos)
	_hud.situate(at,-camera.global_basis.z,pos,false,PackedVector2Array())
	_hud.guide(camera, pos + Vector3.UP * (1.75 if running else HEIGHTS.get(target,1.45)), not _near.is_empty())
	if follow: _game._face_objective()
	if not running: _follow_turn(player)
	var task: String = delivery.prompt() if running else TASKS.get(target,"")
	var plan: Dictionary = _game._director.encounter
	if target=="timber":
		if _game._night.convoy: task = "Collect timber to brace the sled"
		elif _game._night.pack.worksite: task = "Collect timber to protect cargo"
		elif plan.get("journey")=="lamps": task = "Collect timber for the fires"
	elif target=="bell" and not running and not stores.is_empty():
		task = "Bring supplies to the bell"
	_hud.working = _game._night.action.busy and _game._night.repair_held
	if _service != "":
		_hud.context_action("use","")
		_hud._action.legend = "CREW" if _service=="crew" else "TRADE"
		_hud._action.accessibility_name = "Assign crew" if _service=="crew" else "Open Trading Post"
		_hud._action.fill = _progress
		_hud._action.disabled = false
	elif _near.is_empty():
		_hud.context_action("")
	elif target == "bell":
		var route: String = _game._director.encounter.get("relief","")
		var depart := "ring the bell"
		if route != "": depart = "leave for " + plan.label
		elif _game._night.convoy: depart = "set out for Mara"
		elif plan.get("journey")=="lamps": depart = "leave for Pine Ridge"
		task = _hud.hold_prompt("deliver and ring" if delivery.carried else depart, _progress, "bell")
	elif target == "parcel":
		var goods: String = delivery.GOODS[delivery.parcel]
		if delivery.parcel == "ridge" and not _game._director.encounter.roster.values().has(1):
			goods = "4 repair timber"
		task = _hud.hold_prompt("collect " + goods, _progress)
	else:
		task = _hud.hold_prompt("pack 12 rounds" if target=="stock" else task.to_lower(), _progress)
	if not _waiting:
		task += "   ·   Dusk in %d:%02d" % [ceili(remaining)/60, ceili(remaining)%60]
	_hud.objective(task)

func depart() -> void:
	_game._night.action.clear()
	_game._night.repair_held = false
	_game._player.reach.reset()
	_game._player.set_field_kit("")
	_game._set_watch_crew(false)
	_hud.chapter_mode(false)
	_hud.context_action("")
	var spec: Dictionary = _game._director.encounter
	if not spec.has("journey"):
		var staffed: Dictionary = _game._winter_watch.defense(_game._expansion.plan, {})
		spec.plan = staffed.plan
		spec.crew_members = staffed.crew_members
		# Upgrades bought while in the yard apply to this defense too.
		var base: Dictionary = _game._expansion.defense(_game._expansion.plan, false)
		spec.gate_brace = int(base.get("gate_brace",0)) + (25 if "pass" in _game._expansion.secured_plots() and "gate" not in spec.get("closed",[]) else 0)
		spec.river_brace = int(base.get("river_brace",0))
	spec["perk"] = _game._expansion.perk()
	# Use the reading shown in the yard, rechecking its age before locking.
	_forecast = Cycle.reading(_game._expansion)
	Cycle.equip(spec, stores, _forecast.kind)
	_game._night._spec = _game.current_raid()
	clear()
