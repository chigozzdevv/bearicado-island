extends Node3D
## The ordinary first-person entry for one night. Pricing and persistent winter state live outside combat.
signal finished(held: bool)
signal trade_opened

const Field := preload("res://raids/trail/field.gd")
const Relief := preload("res://raids/trail/relief.gd")
const Iron := preload("res://raids/trail/iron.gd")
const Site := preload("res://raids/sites/site.gd")
const WORK := {
	"harbour": preload("res://raids/sites/harbour.gd"),
	"pine": preload("res://raids/sites/woods.gd"),
	"cove": preload("res://raids/sites/cove.gd"),
	"flats": preload("res://raids/sites/flats.gd"),
	"wharf": preload("res://raids/sites/wharf.gd")
}
var field
var district := ""
var journey := ""
const Convoy := preload("res://raids/night/convoy.gd")
var convoy: Convoy
const Round := preload("res://raids/night/round.gd")
const Territories := preload("res://world/territories.gd")
const Storehouse := preload("res://raids/night/storehouse.gd")
const Posts := preload("res://raids/night/posts.gd")
const GATE_IN := Vector3(0,0.10,7.15)
const LOAD_SECONDS := 1.5
const SWITCH_SECONDS := 0.22
const RIFLE_COOLDOWN := 0.26
const SWING_SECONDS := 0.54
const SWING_CONTACT := 0.19
const BLADE_REACH := 2.32
const LANDING_START := Vector3(23.6, 0.12, 2.03)
const TRADING_POST := Vector3(23.0, 0.1, 3.35)
const CARRY := 20
const MAGAZINE := 5
const HEARTBEAT := preload("res://assets/audio/heartbeat.wav")
const MUFFLED_BUS := &"Night World"

var braces := preload("res://raids/night/braces.gd").new()
var round := Round.new()
var posts := Posts.new()
var storehouse: Storehouse
var pack
var mag := MAGAZINE
var reserve := CARRY
var rifle := true
var repair_held := false
var action := preload("res://characters/defender/interaction.gd").new()

var _player
var _hud
var _winter
var _spec: Dictionary
var _reload := 0.0
var _cooldown := 0.0
var _buffered := false
var _primary: StringName
var _switch := 0.0
var _swing := 0.0
var _timber_hold := 0.0
var _hurt_perception := 0.0
var _aurora := 0
var _power := 0.0
var _hitstop := 0.0
var _clock := 0.0
var _surface := preload("res://raids/night/contact.gd").new()
var _drag_distance := 0.0
var _loading_audio: Node
var _pulse_at := 0.0
var _bell_left := 0.0
var _bell_count := 0
var _bell_at := Vector3.ZERO
var _started := false
var _aftermath := 0.0
var _hunt := false
var _parcel := Territories.RIVER
var visiting := false
var _benchmark := false
var _tracing := false
var _isolation := false
var _measure_at := 0.0
var _hud_frame := -1
var _pulse := AudioStreamPlayer.new()
var _muffle: AudioEffectLowPassFilter

func configure(player: Node3D, hud: CanvasLayer, winter: Node3D, spec: Dictionary) -> void:
	_player = player
	_hud = hud
	_winter = winter
	_spec = spec.duplicate(true)
	district = str(spec.get("relief",""))
	_hunt = bool(_spec.get("hunt", false)) or not district.is_empty()
	journey = str(spec.get("journey", ""))
	_parcel = str(_spec.get("territory", Territories.RIVER))
	visiting = bool(_spec.get("visit", false))
	_benchmark = bool(_spec.get("soak",false))
	_isolation = _benchmark and OS.get_cmdline_user_args().has("--night-isolation")
	_tracing = _benchmark or ((OS.has_feature("android") or OS.is_debug_build()) and OS.get_cmdline_user_args().has("--night-trace"))
	add_child(action)
	add_child(posts)
	add_child(_surface)
	if visiting:
		add_child(_pulse)
		return
	posts.configure(winter)
	if not _hunt:
		storehouse = Storehouse.new()
		storehouse.name = "Storehouse"
		add_child(storehouse)
		storehouse.build(winter._materials)
	var script := load("res://raids/night/pack/pack.gd") as Script
	pack = script.new()
	add_child(pack)
	var anchors := {"gate":posts.position_for("gate"),"river":posts.position_for("river")}
	if _benchmark:
		# Eight bodies on one view for the rendering measurement only.
		_spec["fronts"] = "gate"
	var river_entry := Territories.position_of(_parcel, "den") if _hunt and district.is_empty() else Vector3(25.2, 0.09, 2.03)
	var front_entry := Vector3(0, 0.06, 21.5 if _spec.get("quick_start", false) else 25.0)
	pack.configure(anchors, {"gate": front_entry, "river": river_entry}, Storehouse.ENTRY)
	pack.hunt = _hunt
	prepare_pack(Array(_spec.get("wave_sizes",[6])))
	if not district.is_empty():
		if district == "pass":
			field = Iron.new()
			field.founding = spec.has("route")
		elif district in Territories.FRONTIER or (district == "harbour" and spec.has("route")):
			field = WORK[district].new()
		else:
			field = Relief.new()
		add_child(field)
		pack.route_name = district
		if field is Site and (spec.has("route") or district in Territories.FRONTIER):
			pack.worksite = field
			field.startled.connect(pack.scatter)
			if district == "harbour": field.swept.connect(pack.beacon)
	elif Field.START.has(journey):
		field = Field.new()
		add_child(field)
		pack.route_name = journey
	elif _hunt and _parcel == Territories.RIVER:
		convoy = Convoy.new()
		convoy.story = journey == "crossing"
		add_child(convoy)
		convoy.build(winter)
		pack.convoy = convoy.sled
	pack.paw_step.connect(func(at:Vector3,mass:float,ice:bool):
		_cue("ice_step" if ice else "snow_step",at,-16.0 if mass<.9 else -12.0,clampf(.69/mass,.58,.91)))
	pack.trapped.connect(func(at: Vector3): _cue("ice", at, -5))
	pack.struck_post.connect(round.hit_post)
	pack.injured_crew.connect(round.crew_breached)
	pack.struck_person.connect(_struck_person)
	pack.set_old_red_scars(int(_spec.get("old_red_scars", 0)))
	pack.damaged_player.connect(_hurt)
	pack.knockback.connect(_player.shove)
	pack.confirmed.connect(_contact)
	pack.landed.connect(_landed)
	pack.skidded.connect(_skid)
	pack.stamped.connect(_stamp)
	pack.defeated.connect(func(_id: int, kind: String): round.bear_down(kind))
	round.bell.connect(_bell)
	round.wave.connect(pack.spawn_wave)
	round.impact.connect(_impact)
	round.completed.connect(_finish)
	_setup_audio()

var danger := preload("res://raids/night/danger.gd").new()
const Departure := preload("res://raids/night/departure.gd")
var departure: Departure
var on_foot := false
var returning := {}
var _staged := false

func prepare_pack(waves: Array) -> void:
	if pack and _winter._mobile and not _benchmark:
		pack.prepare(waves,int(_spec.get("pressure",0)))


func stage_district() -> void:
	# Build the machines while the player is still in the yard. Walking
	# across the last bend must not spawn a building on top of the player.
	if _staged or district.is_empty(): return
	_staged = true
	if field is Site:
		field.start(_winter,_cue,_spec)
	else:
		field.configure(district,_winter,_cue,_spec.roster)

func begin() -> void:
	_started = true
	if visiting:
		_player.global_position = entry_point()
		_player.set_view(PI - 0.38 if _parcel == Territories.RIVER else PI, -0.05)
		_player.night_weapon(false, false)
		_winter.set_night_watch(false)
		_winter.set_thaw(_parcel == Territories.RIVER)
		_winter.set_landing(_parcel == Territories.RIVER, false)
		_winter.set_ridge(_parcel == Territories.RIDGE, false)
		_hud.chapter_mode(true)
		_visit_post()
		return
	if not on_foot:
		_player.global_position = entry_point() if _hunt else (Vector3(0,0.10,12.7) if _benchmark else GATE_IN)
		_player.set_view(0.46 if convoy else PI, -0.15 if convoy else -0.065)
	_player._hands.set_night_lantern(not _hunt)
	if _spec.has("sortie") and not _hunt:
		_player.global_position = Vector3(9.2,0.10,2.03)
		_player.set_view(-PI*0.5,-0.065)
	rifle = not (_spec.has("sortie") and _spec.get("thaw",false))
	_player.night_weapon(true,rifle)
	_player._hands.haul = field.haul if field else null
	_winter.set_night_watch(not _hunt)
	_winter.set_thaw((_hunt and _parcel == Territories.RIVER) or bool(_spec.get("thaw", false)))
	_winter.set_landing(bool(_spec.get("landing", false)), _hunt and _parcel == Territories.RIVER)
	_winter.set_ridge(bool(_spec.get("ridge", false)), _hunt and _parcel == Territories.RIDGE)
	if _hunt:
		if _parcel == Territories.RIDGE: reserve = 12
		if convoy:
			_winter.set_evening(true)
			_winter.set_story_weather("river")
			convoy.launch(_player,not on_foot)
			posts.hide_markers()
		else:
			posts.retire()
	elif _spec.has("range"):
		_winter.set_market_storm(float(_spec.range))
	if journey != "":
		reserve = 28
		if field:
			field.stocked = bool(_spec.get("stores", {}).get("timber", false))
			field.configure(journey, _winter, _cue)
			if not on_foot:
				var goal: Vector3 = field.objective - _player.global_position
				_player.set_view(atan2(-goal.x,-goal.z), -0.08)
	if not district.is_empty():
		_winter.set_route_light(district)
		_winter.get_node("Snowfall").position = entry_point()+Vector3.UP*7.0
		stage_district()
		if field is Site: field.supply(_spec)
		pack.paths = pack.Paths.new(Territories.position_of(district,"entry"))
		if pack.worksite: field.rebuilt.connect(pack.paths.refresh)
		if not on_foot:
			var face: Vector3 = field.objective - _player.global_position
			_player.set_view(atan2(-face.x,-face.z),-0.09)
		reserve += 18
	elif convoy or journey == "winch":
		pack.enable_river_paths()
	elif journey in ["lamps","guide","last"]:
		pack.paths = pack.Paths.new(Vector3(-7.3,0,18.3))
	if _spec.get("island",false):
		if district.is_empty():
			if convoy or journey in ["winch","gate"]: _winter.set_route_light("river")
			elif journey in ["lamps","guide","last"]: _winter.set_route_light("ridge")
		pack.freeze = str(_spec.get("conditions", "offline"))
		var visiting_site := district if _spec.has("route") and district!="harbour" else ""
		get_parent()._expansion.settle_world(_winter, _parcel if _hunt and district.is_empty() else "", visiting_site)
		reserve += int(_spec.get("extra_stock",0))
		_winter.set_market_storm(_spec.get("range",2.0))
		if not _hunt:
			posts.show_markers()
		if convoy or journey == "winch":
			var surface := _winter.get_node("FrozenRiver/Channel") as MeshInstance3D
			if surface.material_override is ShaderMaterial:
				surface.material_override.set_shader_parameter("ice_cover", _spec.ice_cover)
				surface.material_override.set_shader_parameter("tow_path", convoy != null)
		else:
			_winter.show_channel(_spec.ice_cover,district=="cove")
	_hud.night_controls(true)
	round.configure(_spec,int(_spec.get("timber",6)))
	posts.maximum = round.max_health
	posts.sync(round.health)
	get_parent()._villagers.begin_defense(self)
	if on_foot and journey in ["crossing","lamps"]:
		departure = Departure.new(_winter,posts,convoy!=null)
		departure.advance(self,0.)
	braces.begin(self)
	if not braces.active: _show()

func advance(delta: float) -> void:
	if _aftermath > 0.0:
		_aftermath = maxf(0.0, _aftermath - delta)
		if _aftermath == 0.0:
			finished.emit(false)
		return
	if not _started or round.phase == "complete":
		return
	if visiting:
		_visit_post()
		return
	action.tick(delta,_player)
	_clock += delta
	if pack.paths: pack.paths.scan(get_world_3d().direct_space_state)
	if _isolation: _winter.visible = _clock<2.0 or _clock>=6.0
	if _bell_count>0:
		_bell_left -= delta
		if _bell_left<=0.0:
			_bell_count-=1
			_bell_left=.31
			_cue("bell",_bell_at,-2.5)
	if braces.active:
		braces.advance(self,delta)
		if braces.active:
			round.advance(delta)
			return
	_handle_audio()
	if _hitstop > 0.0:
		_hitstop -= delta
		return
	_cooldown = maxf(0.0,_cooldown-delta)
	_switch = maxf(0.0,_switch-delta)
	var power_running := _power > 0.0
	_power = maxf(0.0,_power-delta)
	if power_running and _power <= 0.0: _player.set_powered(false)
	if _reload > 0.0:
		_reload = maxf(0.0,_reload-delta)
		if _reload == 0.0:
			var next := mini(MAGAZINE-mag,reserve)
			mag += next
			reserve -= next
	if (_buffered or _primary != &"") and _cooldown <= 0.0 and _reload <= 0.0 and _switch <= 0.0:
		_buffered = false
		fire()
	if _swing > 0.0:
		_swing = maxf(0.0,_swing-delta)
		if _swing == 0.0 and round.phase != "complete":
			var camera: Camera3D = _player.view_camera()
			if pack.strike(camera.global_position,-camera.global_basis.z,BLADE_REACH,56 if _power>0.0 else 34):
				_player.confirm_sword_contact()
				_player._hands.freeze_contact()
				_player.impact(.052)
				_hitstop = 0.05
				if _power <= 0.0: _aurora = mini(3,_aurora+1)
	if departure:
		departure.advance(self,delta)
		if departure.travelling:
			# Record the whole journey, starting the rescue clock at the bank.
			round.elapsed += delta
			_show()
			return
	danger.update(self,delta)
	if convoy and round.delivered:
		convoy.threat = _nearest_bear(convoy.runner.global_position)
	elif journey=="winch" and field.cargo.ashore:
		field.cargo.threat = _nearest_bear(field.cargo.iven.global_position)
	var using := repair_held and not danger.interrupted and _cooldown <= 0 and _reload <= 0 and _switch <= 0
	if convoy:
		var was_free := round.sled_freed
		var waiting := convoy.needs_ramp() or convoy.can_lower(_player.global_position)
		var sled_x: float = convoy.sled.position.x
		var take := false
		var feet: Vector3 = _player.global_position
		if using and ((waiting and convoy.near_latch(feet)) or (not round.sled_freed and convoy.near_sled(feet))):
			var grip: Vector3 = convoy.hand_position(feet,round.sled_freed)
			if waiting:
				# Work across the sweep of the lever rather than chasing its tip.
				var face := 0.75 if feet.z>=convoy.LATCH.z else -0.57
				_player.reach.stance = convoy.LATCH + Vector3(0,0,face)
			else:
				_player.reach.stance = convoy.release_stance(feet,grip)
			take = _player.hold_point(grip)
		convoy.advance(delta, round, _player, take)
		if take and waiting==(convoy.needs_ramp() or convoy.can_lower(feet)) and was_free==round.sled_freed:
			_player.reach.point = convoy.hand_position(feet,round.sled_freed)
		_drag_distance += maxf(0.0, sled_x - convoy.sled.position.x)
		if _drag_distance >= 0.7:
			_drag_distance = fmod(_drag_distance, 0.7)
			var channel := sled_x > 16.7 and sled_x < 25.0
			_cue("ice_step" if channel else "snow_step", convoy.sled.position, -19 if channel else -18, 0.70 if channel else 0.83)
		if waiting and convoy.lowered:
			_cue("gate", convoy.ramp.position, -6)
		if not was_free and round.sled_freed:
			_cue("ice", convoy.sled.position, -5)
			if convoy.story and _player.reach._manual <= 0.0 and _player._movement_target().is_zero_approx():
				var path_ahead := convoy.runner.global_position + Vector3.LEFT * 0.45 - feet
				_player.turn_toward(atan2(-path_ahead.x,-path_ahead.z),-0.16)
		if not pack.delivery_safe and round.delivered:
			pack.delivery_safe = true
			_cue("bell", convoy.sled.position, -6)
	if field:
		var operating: bool = using and _hud._action.visible and not _hud._action.disabled
		var stage: int = field.stage
		if operating:
			var point: Vector3 = field.hand_position(_player.global_position)
			if field is Field and field.task=="winch" and stage==1:
				_player.reach.stance = field.objective+Vector3(0,0,1.49)
			if journey=="winch" and stage==2:
				_player.reach.pivot = field.north.gate.crank.global_position
				_player.reach.stance = Field.North.Gate.TURN
			if field is Site: _player.reach.pivot = field.focus()
			var gesture: String
			if field is Site:
				gesture = "press" if field is Iron and stage==1 else field.gesture
				_player.reach.stance = field.stance(_player.global_position)
			else:
				var pressing: bool = field.task in ["lamps","ridge","harbour"] or (field.task=="last" and field.loaded) or (field.task=="river" and stage==2)
				gesture = "press" if pressing else "grip"
			var assist = null
			if stage==0:
				if journey=="guide": assist = field.tova
				elif field is Relief and district=="harbour": assist = field._worker
			if assist: gesture = "assist"
			using = _player.hold_point(point,gesture)
			if assist:
				_player.reach.support(assist._elbows[0],assist.WRIST,assist._head.to_global(Vector3(0,.104,-.069)))
		else:
			using = false
		field.advance(delta, round, _player, using)
		if journey=="winch":
			if not pack.on_trail and field.cargo.ashore:
				pack.follow_north()
			if field.stage==3 and stage==2: pack.paths.refresh(Field.North.Gate.SILL)
		if journey=="last" and field.stage>stage and not field.loaded:
			# A burst of heat buys breathing room. Old Red stands his ground.
			pack.scatter(field.FIRE,6.8)
			round.player_health=mini(100,round.player_health+10)
		if journey=="lamps":
			if field.stage>stage:
				var lit: Vector3 = field.LIGHTS[stage]
				pack.scatter(lit,5.6)
				_cue("aurora",lit,-11.0,0.87)
			if field.stage==field.LIGHTS.size():
				var light: Vector3 = field.tova.patrol.flash()
				if light.is_finite(): pack.ward_scout(light)
		if district: round.work_changed(field.stage,round.objective_done)
		elif journey in ["lamps","guide","winch"]: round.work_changed(field.ambush_step(),round.objective_done)
		if operating and stage == field.stage:
			var followed: Vector3 = field.hand_position(_player.global_position)
			if followed.is_finite(): _player.reach.point = followed
		if round.phase == "complete":
			return
	else:
		if using: _repair(delta)
		else: _timber_hold = 0.0
	round.crew_repair(delta)
	round.advance(delta)
	if round.phase in ["rush","peak"]:
		pack.advance(delta,_player,{"gate":round.health.gate<=0,"river":round.health.river<=0,"storehouse":round.storehouse_health<=0})
	_hud.advance_radio(delta)
	if round.phase != "complete":
		_show()
		_trace()

func entry_point() -> Vector3:
	if field is Site: return field.START
	if not district.is_empty(): return Relief.ARRIVAL[district]
	if convoy and _spec.get("island",false): return Convoy.DEPARTURE
	if field: return Field.START[journey]
	return Territories.position_of(_parcel, "entry")


func _trade_point() -> Vector3:
	return TRADING_POST if _parcel == Territories.RIVER else Vector3(-9.0, 0.1, 16.65)


func interact() -> void:
	if visiting:
		if _player.global_position.distance_to(_trade_point()) < 2.15:
			trade_opened.emit()
	elif _hud._action.visible and not _hud._action.disabled and (not _started or not danger.interrupted):
		cancel_action()
		action.start()


func _visit_post() -> void:
	var at: Vector3 = _player.global_position
	var forward: Vector3 = -_player.view_camera().global_basis.z
	var target := _trade_point()
	var bearing := Vector2(forward.x, forward.z).angle_to(Vector2(target.x - at.x, target.z - at.z))
	var name := str(Territories.plot(_parcel).name)
	_hud.explore("Trading post" if _parcel == Territories.RIVER else "Logging camp", bearing, at.distance_to(target), name.to_upper())
	_hud.situate(at, forward, target, false, PackedVector2Array())
	_hud.context_action("supply" if at.distance_to(target) < 2.15 else "", "Open territory")


func release_work() -> void:
	repair_held = false
	action.busy = false
	_timber_hold = 0.0
	_player.reach.release()
	if _player._turning:
		_player.set_view(_player._yaw,_player._pitch)

func release_action(source: StringName) -> void:
	if _primary == source: _primary = &""


func cancel_action() -> void:
	_primary = &""
	_buffered = false


func press_action(source: StringName = &"") -> void:
	if not _started or visiting or braces.active or round.phase=="complete": return
	release_work()
	_primary = source
	# Let a slightly early tap survive the last frames of an animation.
	# Holding or repeating it never builds a backlog across the next action.
	var recovery := maxf(maxf(_switch,_cooldown),_reload)
	if recovery > 0.0:
		if recovery <= 0.105: _buffered = true
		return
	fire()

func fire() -> void:
	if visiting or braces.active:
		return
	if not _started or round.phase == "complete" or maxf(_cooldown,_switch)>0.0:
		return
	if not rifle:
		_cooldown = SWING_SECONDS
		_swing = SWING_CONTACT
		_player.swing_sword(_power > 0.0)
		return
	if _reload > 0.0:
		return
	if mag <= 0:
		_primary = &""
		_cooldown = .17
		_cue("empty",_player.global_position,-9)
		return
	_cooldown = RIFLE_COOLDOWN
	mag -= 1
	if mag == 0: _primary = &""
	var camera: Camera3D = _player.view_camera()
	_player._hands.rifle_discharge()
	_player.impact(.042)
	_cue("rifle",camera.global_position,-5)
	if not pack.shoot(camera.global_position,-camera.global_basis.z,45,50):
		_surface.scatter(camera.global_position, -camera.global_basis.z, _cue)

func reload() -> void:
	if visiting or braces.active:
		return
	if not _started or round.phase == "complete" or not rifle or mag>=MAGAZINE or reserve<=0 or maxf(_reload,_switch)>0.0:
		return
	release_work()
	cancel_action()
	_reload = LOAD_SECONDS
	_player._hands.rifle_reload()
	_loading_audio = preload("res://outpost/soundscape.gd").play(self,"reload",_player.global_position,-9,1.0,MUFFLED_BUS)

func switch_weapon() -> void:
	if visiting or braces.active:
		return
	if not _started or round.phase == "complete" or _switch>0.0:
		return
	release_work()
	cancel_action()
	rifle = not rifle
	if is_instance_valid(_loading_audio): _loading_audio.queue_free()
	_reload = 0.0
	_cooldown = 0.0
	_swing = 0.0
	_switch = SWITCH_SECONDS
	_player.night_weapon(true,rifle,true)

func trigger_power() -> void:
	if _aurora < 3 or _power > 0.0 or rifle or round.phase == "complete":
		return
	_aurora = 0
	_power = 8.0
	_player.set_powered(true)
	_cue("aurora",_player.global_position+Vector3.UP,-10)

func _repair_time() -> float:
	return 0.36 if _spec.get("perk","")=="ember" else 0.60

func _repair(delta:float) -> void:
	var at: Vector3 = _player.global_position
	var post := posts.closest(at)
	if post.is_empty() or round.health[post]>=round.max_health[post] or round.timber<=0 or not posts.can_restore(post):
		_timber_hold = 0.0
		return
	if not _player.hold_point(posts.hand_position(post,at),"press"): return
	_timber_hold += delta
	if _timber_hold >= _repair_time():
		_timber_hold = 0.0
		if round.repair(post):
			if action.busy: repair_held = false
			_cue("gate",posts.position_for(post)+Vector3.UP,-20)

func _show() -> void:
	# Catch-up physics steps share one on-screen update on phones.
	if _winter._mobile:
		var frame := Engine.get_process_frames()
		if frame == _hud_frame: return
		_hud_frame = frame
	var camera: Camera3D = _player.view_camera()
	var look := -camera.global_basis.z
	var aim: bool = pack.on_target(camera.global_position,look,45. if rifle else BLADE_REACH,not rifle)
	_player.focused = aim
	_hud.working = action.busy and repair_held
	_hud.update_night(round,rifle,mag,reserve,_reload,maxf(_cooldown,_switch),_aurora,_power,aim,false)
	_hud.show_pack(pack.positions(),_player.global_position,look)
	_hud.low_health(round.player_health,_clock)
	_indicator(look)
	_hud._aim.integrity(posts.meter("gate",camera),posts.meter("river",camera))
	_guide_player(camera)
	_hud._waypoint.clear_foreground(camera,pack,get_process_delta_time())

func _guide_player(camera: Camera3D) -> void:
	if departure and departure.travelling:
		departure.guide(_hud,camera)
		return
	if field:
		field.draw_status(_hud, camera, _player.global_position)
		danger.draw(self,camera)
		_offer_action()
		if round.phase == "objective":
			_hud._enemy.hide()
		return
	if not (convoy and (convoy.needs_ramp() or convoy.can_lower(_player.global_position) or (not round.sled_freed and convoy.near_sled(_player.global_position)))):
		var near := posts.closest(_player.global_position)
		var can_fix: bool = (not _hunt or convoy != null) and not near.is_empty() and round.health.get(near,100)<round.max_health.get(near,100)
		_hud.context_action("post" if can_fix else "", "Repair" if round.timber > 0 else "No timber")
		_hud._action.fill = _timber_hold / _repair_time()
		_hud._action.disabled = round.timber<=0
		_hud._action.queue_redraw()
	if convoy:
		_hud.crossing(round, convoy, camera, _player.global_position)
		danger.draw(self,camera)
		_hud.sled_status(round)
	elif _hunt:
		_hud._condition.text = str(Territories.plot(_parcel).name).to_upper() + "   ·   Clear the den"
	else:
		_defense_guide(camera)
		danger.draw(self,camera)
	_offer_action()


func _offer_action() -> void:
	var at: Vector3 = _player.global_position
	if not _hud._action.visible or _hud._action.disabled or danger.interrupted:
		action.offer("",Vector3.INF)
	elif field:
		var key: String = field.grip_key() if field is Site else "work%d" % field.stage
		action.offer(key,field.hand_position(at))
	elif convoy and (convoy.needs_ramp() or convoy.can_lower(at) or not round.sled_freed):
		var point := convoy.hand_position(at,round.sled_freed)
		if convoy.needs_ramp() or convoy.can_lower(at):
			action.offer("ramp",point,convoy._lever)
		else:
			action.offer("sled",point,convoy._loops[convoy._pulling])
	else:
		var post := posts.closest(at)
		action.offer(post,posts.hand_position(post,at) if post != "" else Vector3.INF)

func _defense_guide(camera: Camera3D) -> void:
	# One goal at a time. Keep it stable while working, and remove it when
	# a healthy entrance needs nothing from the player.
	var feet: Vector3 = _player.global_position
	var side := ""
	if round.phase == "repair":
		var near := posts.closest(feet)
		var lowest := 1.0
		if round.wave_number < round.wave_count and round.timber > 0:
			for key: String in ["gate", "river"]:
				var ratio: float = float(round.health[key]) / round.max_health[key]
				if ratio >= 1.0: continue
				if key == near or ratio < lowest:
					side = key
					lowest = ratio
				if key == near: break
		if side != "":
			var label := "Repair the gate" if side == "gate" else "Repair the bridge"
			if near == side:
				if posts.can_restore(side):
					label = _hud.hold_prompt("repair",_timber_hold / _repair_time(),"post")
				else:
					label = "Clear the opening"
					_hud.context_action("")
			_hud._condition.text = "%s   ·   %ds" % [label,ceili(round.remaining)]
		elif round.wave_number < round.wave_count:
			_hud._condition.text = "Regroup   ·   %ds" % ceili(round.remaining)
		else:
			_hud.objective("Village clear")
	else:
		var split: bool = round._sides.has("gate") and round._sides.has("river")
		var defending_bridge: bool = round._sides.has("river")
		var label := "Hold both entrances" if split else ("Hold the bridge" if defending_bridge else "Hold the gate")
		side = str(_spec.get("route_side", "")) if split else ("river" if defending_bridge else "gate")
		if round.phase == "build":
			label += "   ·   %ds" % ceili(round.remaining)
		elif split:
			var gate: int = pack.alive_at("gate")
			var river: int = pack.alive_at("river")
			if gate and not river: side = "gate"
			if river and not gate: side = "river"
		_hud.objective(label)
		if round.health.gate == 0 or round.health.river == 0:
			side = "river" if round.health.river == 0 else "gate"
			_hud._condition.text = "Stop the breach" if round.storehouse_health == 100 else ("Protect supplies" if round.storehouse_health > 0 else "Defend the village")
			_hud._condition.add_theme_color_override("font_color", Color("#ffae82"))
		elif _spec.has("route_side") and _spec.route_side not in round.broken_posts:
			_hud._condition.text = _spec.route_objective
	if side == "":
		_hud.clear_guide()
	else:
		var goal := posts.position_for(side)
		_hud.guide(camera,goal+Vector3.UP*1.9,feet.distance_to(goal)<3.5)

func _stamp(at: Vector3) -> void:
	_cue("thud",at,-6,.73)
	_cue("snow",at,-9,.82)
	var weight := 1.-smoothstep(2.8,8.2,at.distance_to(_player.global_position))
	if weight>0.: _player.impact(.035*weight)


func _skid(at: Vector3, blocked: bool) -> void:
	_cue("snow", at, -4, 0.72)
	if blocked: _cue("thud", at, -6, 0.74)

func _landed(at: Vector3, mass: float) -> void:
	# Called at shoulder contact with the ground, after the body rolls.
	_cue("thud", at, -7 if mass >= 1 else -10, clampf(1.5 - mass * 0.5, 0.78, 1.16))
	_cue("snow", at, -13)

func _contact(at: Vector3, remaining: float) -> void:
	var fatal := remaining <= 0
	_hud.contact(remaining)
	if rifle:
		_cue("thud", at, -5 if fatal else -8, randf_range(0.82,1.04))
		_cue("snow", at, -14 if fatal else -17, randf_range(1.09,1.31))
	else:
		_cue("blade_hit", at, -7 if fatal else -11, 0.74 if fatal else 0.91)
	if fatal:
		if OS.has_feature("mobile"): Input.vibrate_handheld(30, 0.48)

func _bell(sides:Array[String]) -> void:
	pack.river_traps = round.river_crew if sides.has("river") and not _hunt else 0
	if convoy:
		_bell_at = posts.position_for("river") + Vector3.UP
		_bell_count = 2
		_bell_left = 0.0
	if _hunt:
		return
	var gate := sides.has("gate")
	var river := sides.has("river")
	if gate:
		_cue("bell",posts.position_for("gate")+Vector3.UP*1.9,-2)
	if river:
		_bell_at = posts.position_for("river")+Vector3.UP*1.9
		_bell_left = .58 if gate else 0.0
		_bell_count = 2

func _nearest_bear(at: Vector3) -> Vector3:
	var best := 12.0 * 12.0
	var threat := Vector3.INF
	for bear in pack.bears:
		if bear.hp <= 0: continue
		var distance := at.distance_squared_to(bear.global_position)
		if distance < best:
			best = distance
			threat = bear.global_position
	return threat

func _indicator(look: Vector3) -> void:
	var forward := Vector2(look.x,look.z)
	var earliest := INF
	var crowd := 0.
	var angle := 0.0
	for bear in pack.bears:
		if bear.hp<=0 or bear.target!="player": continue
		if bear.state not in ["warn","lunge","brace","drive"]: continue
		var offset: Vector3 = bear.global_position - _player.global_position
		if offset.length_squared()>=100.: continue
		var bearing := forward.angle_to(Vector2(offset.x,offset.z))
		if absf(bearing)<=.8:
			var space: float = offset.length() - 1.4*bear.size
			var weight := (1.-smoothstep(.59,1.26,space))*(1.-smoothstep(.32,.8,absf(bearing)))
			crowd = maxf(crowd,weight)
			continue
		var arrival: float = bear.left - .076
		match bear.state:
			"warn": arrival = bear.left + .404
			"brace","drive":
				arrival = maxf(0.,offset.length()-2.0) / pack.RUN_SPEED
				if bear.state=="brace": arrival += bear.left
		if arrival < earliest:
			earliest = arrival
			angle = bearing
	_player._hands.guard = crowd
	var hit: Vector3 = pack.hit_direction
	var urgency := 1.0-smoothstep(0.0,1.3,earliest)
	_hud.set_threat_direction(angle,is_finite(earliest),urgency,forward.angle_to(Vector2(hit.x,hit.z)))

func _impact(post: String, damage: int) -> void:
	if post == "sled":
		braces.sled_hit(convoy,round.sled_health)
		convoy.hit(round.sled_health)
		_cue("gate", convoy.sled.position, -4)
		return
	if post == "storehouse":
		storehouse.damage_to(round.storehouse_health)
	else:
		posts.sync(round.health)
		braces.impact(post,round.health[post],round.max_health[post])
	if damage <= 0: return
	var at := Storehouse.ENTRY + Vector3.UP if post == "storehouse" else posts.position_for(post)+Vector3.UP
	_cue("ice" if post=="river" else "gate",at,-8)
	if OS.has_feature("mobile"): Input.vibrate_handheld(28,0.5)
	var distance: float = _player.global_position.distance_to(at)
	if distance < 10.0: _player.impact(.034*(1.0-distance/10.0))
	if convoy and post == "river" and round.health.river == 0:
		_cue("break", at, -5, 0.98)
	elif post in round.broken_posts and round.health.get(post,1)==0:
		_cue("break", at, -5, 0.98)
	if post == "storehouse" and round.storehouse_health == 0:
		_cue("break", at, -4, 0.84)

func _struck_person(person: Node3D, kind: String) -> void:
	if round.phase not in ["rush","peak"]: return
	_cue("hurt", person.global_position, -5.5)
	person.alarm.recoil()
	if person == pack.escort:
		if person.has_method("jolt"): person.jolt()
		round.hurt_escort(danger._name, 20 if kind=="cub" else 30)
		if round.escort_health == 0:
			person.set_motion(0.0)
			person.set_pose("injured")
	else:
		round.hurt_worker(person.identity)


func _hurt(amount: int) -> void:
	if round.phase == "complete": return
	if repair_held or action.busy: release_work()
	_hud.hurt()
	_cue("hurt",_player.global_position,-7)
	_player.impact(.10)
	if OS.has_feature("mobile"): Input.vibrate_handheld(55,0.85)
	round.hurt(amount)

func _setup_audio() -> void:
	var index := AudioServer.get_bus_index(MUFFLED_BUS)
	if index<0:
		AudioServer.add_bus()
		index = AudioServer.bus_count-1
		AudioServer.set_bus_name(index,MUFFLED_BUS)
		_muffle = AudioEffectLowPassFilter.new()
		AudioServer.add_bus_effect(index,_muffle)
	else:
		_muffle = AudioServer.get_bus_effect(index,0) as AudioEffectLowPassFilter
	_muffle.cutoff_hz = 20500
	_pulse.stream = HEARTBEAT
	_pulse.volume_db = -9
	add_child(_pulse)
	if pack.has_method("set_audio_bus"): pack.set_audio_bus(MUFFLED_BUS)

func _handle_audio() -> void:
	_hurt_perception = move_toward(_hurt_perception,float(round.player_health<30),4.0/60.0)
	_muffle.cutoff_hz = lerpf(20500.0,1450.0,_hurt_perception)
	if round.player_health<30 and _clock>=_pulse_at and DisplayServer.get_name() != "headless":
		_pulse_at = _clock+.78
		_pulse.play()

func _cue(name: String, at: Vector3, level: float, pitch := 1.0) -> void:
	preload("res://outpost/soundscape.gd").play(self,name,at,level,pitch,MUFFLED_BUS)

func _trace() -> void:
	if not _tracing or _clock<_measure_at: return
	_measure_at = _clock+1.0
	var camera: Camera3D = _player.view_camera()
	var seen := 0
	for pos: Vector3 in pack.positions():
		if camera.is_position_in_frustum(pos+Vector3.UP): seen+=1
	print("BEARICADO_FRAME ",Time.get_ticks_msec()," ",pack.alive()," ",seen," ",round.phase,
		" ",Engine.get_frames_per_second()," ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," ",OS.has_feature("mobile")," ",_winter.visible)

func _finish(held: bool) -> void:
	_started = false
	action.clear()
	cancel_action()
	repair_held = false
	_player.set_powered(false)
	_muffle.cutoff_hz = 20500
	if round.loss_reason == "escort":
		_aftermath = 1.2
		_hud.clear_guide()
		_hud._condition.text = round.escort_name + " was lost"
		_hud.context_action("")
	elif round.loss_reason == "cargo":
		_aftermath = 0.92
		_hud.clear_guide()
		_hud._condition.text = "Lost the "+field.cargo_name
		_hud.context_action("")
	elif convoy and round.loss_reason in ["ice", "sled"]:
		_aftermath = 0.95
		_hud.clear_guide()
		_hud._condition.text = "Sled lost"
		_hud.context_action("")
	else:
		finished.emit(held)

func retire() -> void:
	if departure: departure.close()
	if pack != null: pack.release_pool()
	if not visiting:
		posts.retire()
	_player.reach.reset()
	_player.night_weapon(false,false)
	_player.set_powered(false)
	_winter.show()
	_winter.set_night_watch(false)
	if convoy:
		convoy.retire(_player)
	if journey=="winch" and field.crossing:
		field.crossing.retire(_player)
	if convoy or field:
		_winter.set_evening(false)
	_winter.set_thaw(false)
	_winter.set_landing(false, false)
	_winter.set_ridge(false, false)
