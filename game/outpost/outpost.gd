extends Node3D

signal chapter_requested(parcel: String, replay: bool)
signal next_watch
const Cycle := preload("res://world/island_cycle.gd")
const Preparation := preload("res://outpost/preparation.gd")
var preparation := Preparation.new()
var _passage := 0.0
var _walking_on := false
var _priming := false
var _fade := ColorRect.new()
var _arrival: Label
var _rising := 0.0
const Journey := preload("res://raids/trail/journey.gd")

signal yard_requested(page: String)
signal map_requested
signal signed_night_ready
signal orders_requested
signal territory_requested
signal village_requested

const Defender := preload("res://characters/defender/defender.gd")
const DefenderScene := preload("res://characters/defender/defender.tscn")
const Director := preload("res://raids/director.gd")
const Bear := preload("res://raids/bear.gd")
const Crew := preload("res://characters/visuals/crew.gd")
const Traces := preload("res://raids/traces.gd")
const Villagers := preload("res://outpost/villagers.gd")
const Hud := preload("res://ui/hud.gd")
const Navigation := preload("res://outpost/navigation.gd")
const Profile := preload("res://outpost/profile.gd")
const Mission := preload("res://story/night_ferry.gd")
const Night := preload("res://raids/night/night.gd")
const Campaign := preload("res://story/campaign.gd")
const WinterWatch := preload("res://outpost/winter_watch.gd")
const Deed := preload("res://platform/deed.gd")
var _deed: Deed
var _watch_record := preload("res://platform/watch.gd").new()
var _registry := preload("res://platform/registry.gd").new()
const Expansion := preload("res://outpost/expansion.gd")
const AndroidBridge := preload("res://platform/android.gd")
const PRACTICE := "res://raids/replays/practice.json"
const POSTS := ["gate","river"]

var _player: Defender
var _director: Director
var _hud: Hud
var _bridge: AndroidBridge
var arrival := ""
const Regalia := preload("res://world/regalia.gd")
var _standard: Node3D
var _appearance := -1
var _traces: Traces
var _villagers: Villagers
var _crew: Node3D
var _bear: Bear
var _mission: Mission
var _campaign: Campaign
var _night: Night
var _bear_pool: Node3D
var _guarded_case := false
const Soundscape := preload("res://outpost/soundscape.gd")
var _sounds := Node3D.new()
var _gate_reinforcement: MeshInstance3D
var _position_markers: Dictionary = {}
var _navigation := Navigation.new()
var _practice: Dictionary
var _map_open := false
var _finished := false
var _gate_damage := 0
var _recovery := 0.0
var _contact_left := -1.0
var _charged_swing := false
var _powered := false
var _save := Profile.data()
var _live_callout := {}
var _live_price := {}
var _capture_frame := -10
var _mouse_look := false
var _live_feed := ""
var _wallet_fixture := false
var _live_post := "gate"
var _live_notice := ""
var _seal_pending := false
var _sealed_id := ""
var _sealed_plan := {}
var _expansion := Expansion.new()
var _winter_watch := WinterWatch.new()

func _ready() -> void:
	add_child(_sounds)
	Soundscape.prepare()
	_practice = _read_practice()
	_position_markers = {
		"player": _marker("PlayerStart",Vector3(-1.5,0.05,14.0)),
		"gate": _marker("GatePost",Vector3(0,0,8.1)),
		"river": _marker("RiverPost",Vector3(9.3,0,2)),
		"front_start": _marker("BearStart",Vector3(0,0,25)),
		"river_start": _marker("RiverStart",Vector3(24,0,2)),
		"pier": Mission.Harbor.BEACON,
		"pier_start": Vector3(-6.8,0.02,21.0)
	}
	_player = DefenderScene.instantiate()
	add_child(_player)
	_player.footstep.connect(_on_footstep)
	_traces = Traces.new()
	add_child(_traces)
	_villagers = Villagers.new()
	add_child(_villagers)
	_villagers.bell_struck.connect(func(): _play("bell",_villagers.scout.global_position+Vector3.UP*1.6,-3))
	_crew = Crew.new()
	_crew.set("role","wall")
	add_child(_crew)
	_bear = Bear.new()
	add_child(_bear)
	_build_reinforcement()
	_hud = Hud.new()
	add_child(_hud)
	preparation.attach(self)
	_fade.color = Color("#08141b")
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud._root.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arrival = _hud._label("",24,_hud.GOLD)
	_arrival.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arrival.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fade.add_child(_arrival)
	_arrival.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.hide()
	_hud.attack_pressed.connect(_attack.bind(&"button"))
	_hud.attack_released.connect(_release_attack.bind(&"button"))
	_hud.reload_pressed.connect(func():
		if _night and not _map_open: _night.reload())
	_hud.switch_pressed.connect(func():
		if _night and not _map_open: _night.switch_weapon())
	_hud._touch_pad.tap_target = _tap_target
	_hud.power_pressed.connect(_power)
	_hud.action_pressed.connect(_interact)
	_hud.face_objective.connect(_face_objective)
	_hud.menu_pressed.connect(_request_menu)
	_hud.retry_pressed.connect(_next_session)
	_hud.story_choice.connect(_choose_story)
	_hud.moved.connect(func(v: Vector2): _player.touch_input = v if _player.active else Vector2.ZERO)
	_hud.looked.connect(func(v: Vector2):
		if _player.active: _player.look_delta(v,true))
	add_child(_registry)
	_bridge = AndroidBridge.new()
	_bridge.island_weather.connect(_receive_island)
	_bridge.island_signed.connect(_island_signed)
	_bridge.callout_received.connect(_on_callout)
	_bridge.seal_received.connect(_on_seal)
	_bridge.night_received.connect(_receive_daily)
	_bridge.night_signed.connect(_daily_signed)
	_bridge.territories_received.connect(_expansion.load_standings)
	_bridge.expedition_opened.connect(_launch_expedition)
	add_child(_bridge)
	_expansion.available = _bridge.daily_active
	if OS.has_feature("macos"):
		_deed = Deed.new()
		add_child(_deed)
		_deed.completed.connect(_deed_finished)
	if (OS.has_feature("macos") or not _bridge.price_origin.is_empty()) and DisplayServer.get_name() != "headless":
		var quotes := Expansion.SolPrice.new()
		if not _bridge.price_origin.is_empty():
			quotes.origin = _bridge.price_origin
			quotes.native_snapshot = true
			_bridge.follow_prices(quotes)
		quotes.updated.connect(func(quote: Dictionary): _receive_island({"quote": quote}))
		add_child(quotes)
	_open(_practice)

func _open(spec: Dictionary, keep_position := false) -> void:
	_walking_on = false
	preparation.clear()
	_passage = 0.0
	_rising = 0.0
	_fade.hide()
	_player.reach.reset()
	if is_instance_valid(_night):
		_night.retire()
		remove_child(_night)
		_night.queue_free()
		_night = null
	_hud.dialogue.stop()
	_hud.dialogue.lines.clear()
	for cue: AudioStreamPlayer3D in _sounds.get_children():
		cue.stop()
		cue.queue_free()
	if is_instance_valid(_director):
		remove_child(_director)
		_director.queue_free()
	_director = Director.new()
	add_child(_director)
	_director.configure(spec)
	_setup_mission()
	_director.impact.connect(_on_impact)
	_director.finished.connect(_on_finished)
	_director.phase_changed.connect(_on_phase)
	_director.blade_hit.connect(_hit_bear)
	_director.defender_hit.connect(_hurt_player)
	_finished = false
	_recovery = 0
	_contact_left = -1
	_charged_swing = false
	_powered = false
	_gate_damage = 0
	_crew.global_position = _crew_destination(_director.crew_post)
	_villagers.reset()
	_traces.reset()
	_bear.reset()
	_player.active = false
	_player.set_alert(false)
	_player.set_powered(false)
	_player.touch_input = Vector2.ZERO
	if not keep_position:
		_player.velocity = Vector3.ZERO
		_spawn_player()
	if not is_instance_valid(_night): _winter_call("reset_gate")
	_sync_reinforcement()
	_hud.battle()

func _setup_mission() -> void:
	_navigation.reset()
	_player.set_carrying_lens(false)
	_player.set_field_kit("")
	if is_instance_valid(_campaign):
		remove_child(_campaign)
		_campaign.queue_free()
		_campaign = null
	if is_instance_valid(_mission):
		remove_child(_mission)
		_mission.queue_free()
		_mission = null
	_guarded_case = false
	_set_watch_crew(true)
	_winter_call("set_evening", _director.night_ferry)
	var patrol: bool = _director.encounter.get("mode") == "training" and _director.encounter.get("mission") == "relief_patrol"
	if patrol or (_director.night_ferry and _director.encounter.get("mission") == "second_light"):
		_campaign = Campaign.new()
		_campaign.relief_patrol = patrol
		add_child(_campaign)
		_campaign.chapter_entered.connect(_on_chapter)
		_campaign.transmission.connect(_on_transmission)
		_campaign.concluded.connect(_on_campaign_ending)
		return
	if _director.night_ferry:
		_create_ferry()
	if _director.encounter.get("mission") == "winter_night":
		_set_watch_crew(false)
		_night = Night.new()
		add_child(_night)
		_night.configure(_player,_hud,get_node("Winter"),_director.encounter)
		if _night.pack and get_node("Winter")._mobile:
			if not _bear_pool:
				_bear_pool = Node3D.new()
				_bear_pool.name = "Bears"
				add_child(_bear_pool)
			_night.pack.use_pool(_bear_pool)
		_night.finished.connect(_on_night_end)
		_night.trade_opened.connect(func(): territory_requested.emit.call_deferred())

func _create_ferry() -> void:
	if not is_instance_valid(_mission):
		_mission = Mission.new()
		add_child(_mission)
		_mission.transmission.connect(_on_transmission)
		_mission.carrying_changed.connect(_player.set_carrying_lens)
		_mission.sound_requested.connect(_on_story_sound)
	_mission.reset_mission()
	_mission.harbor.water = get_node("Winter")._materials.ocean

func animate_crew(active: bool) -> void:
	_villagers.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	_crew.process_mode = _villagers.process_mode if _crew.visible else Node.PROCESS_MODE_DISABLED


func _set_watch_crew(on: bool) -> void:
	for actor: Node3D in [_villagers.runner,_villagers.scout,_crew]:
		actor.visible = on
		actor.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		var body := actor.get_node_or_null("VillagerBody") as CollisionObject3D
		if body: body.collision_layer = 4 if on else 0

func _on_chapter(id: String, restoring: bool) -> void:
	_navigation.reset()
	_hud._radar.sea_marks.clear()
	_bear.reset()
	_player.set_alert(false)
	_set_watch_crew(id == "ferry")
	_hud.chapter_mode(id != "ferry")
	_winter_call("set_story_weather",id)
	if id == "ferry":
		_create_ferry()
		var manifest: Dictionary = _campaign.history.get("provisions",{})
		_mission.tide += clampf(float(manifest.get("tide_bonus",0)),0,60)
		if _campaign.history.get("pilot",{}).get("early_return",false): _mission.tide += 15.0
		_guarded_case = int(manifest.get("cargo_guard",0)) > 0
		_player.set_field_kit("")
		_villagers.begin_watch()
		_director.start_ferry()
		_mission.begin(true)
	else:
		_director.story_watch()
		if id in ["pilot","patrol"]: _campaign.active_chapter._water = get_node("Winter")._materials.ocean
		_player.set_field_kit("lamp")
		if id == "hearing":
			if not is_instance_valid(_mission): _create_ferry()
			_mission.stage = "secured"
			_mission.cargo = int(_campaign.history.get("ferry",{}).get("cargo",3))
			_mission.harbor.set_stage("secured")
			_mission.harbor.set_cargo(_mission.cargo)
			_player.set_carrying_lens(false)
	if restoring:
		_player.global_position = _campaign.entry_position()
		var offset := _campaign.entry_look() - _player.global_position
		_player.set_view(atan2(-offset.x,-offset.z),-0.055)
	_hud.chapter_title(Campaign.title(id))

func _on_campaign_ending() -> void:
	var result: Dictionary = _campaign.history.get("hearing",{})
	var cases := int(_campaign.history.get("ferry",{}).get("cargo",0))
	_finished = true
	_player.active = false
	_player.touch_input = Vector2.ZERO
	_set_capture(false)
	var timber := 10 + cases*2
	if _campaign.relief_patrol:
		var report: Dictionary = _campaign.history.patrol
		var landings := int(report.get("deliveries",0))
		var survivor := str(report.get("patient","Survivor"))
		var detail := "%s ashore   ·   %d deliveries   ·   +%d timber" % [survivor,landings,landings*2]
		_hud.show_result(true,_director.player_health,0,landings*2,str(report.get("ending","Relief watch complete")),detail,"Next patrol")
		return
	var venue := "Village testimony" if result.get("public",false) else "Private testimony"
	_hud.show_result(true,_director.player_health,_director.defeated,timber,str(result.get("ending","The watch restored")),"%s   ·   %d cases ashore   ·   +%d timber" % [venue,cases,timber],"Take the relief watch")

func open_patrol() -> bool:
	if not Campaign.patrol_unlocked() or (not _map_open and not _finished): return false
	_open({"id":"relief_patrol","encounter":"gate_and_river","mode":"training","mission":"relief_patrol","label":"Relief Patrol"})
	return true

func _next_session() -> void:
	if _finished and is_instance_valid(_night):
		var spec := current_raid()
		if spec.has("sortie"):
			if _night.round.held:
				next_watch.emit()
			else:
				var offer := weather_offer()
				if offer.get("kind","") == spec.sortie.kind and offer.get("site","") == spec.sortie.site:
					_open(Cycle.excursion(_expansion,_winter_watch))
					begin_session()
				else:
					map_requested.emit()
			return
		if spec.has("secured_now"):
			_expansion.selected = spec.secured_now
			territory_requested.emit()
			return
		if spec.has("journey"):
			if not _night.round.held:
				begin_session()
			elif spec.leg == 2:
				_expansion.selected = spec.territory
				territory_requested.emit()
			else:
				chapter_requested.emit(spec.territory, spec.replay)
		elif spec.get("mode") == "daily" and _expansion.can_hunt():
			territory_requested.emit()
		elif spec.get("hunt", false) and (_night.round.held or spec.get("mode") == "expedition"):
			territory_requested.emit()
		elif spec.get("mode") == "daily":
			orders_requested.emit()
		elif spec.get("mode") == "winter":
			if spec.get("island", false):
				next_watch.emit()
			else:
				village_requested.emit()
		else:
			begin_session()
		return
	if _finished and is_instance_valid(_campaign) and _campaign.id == "complete":
		if not open_patrol(): return
	begin_session()

func _choose_story(index: int) -> void:
	if not _map_open and not _finished and is_instance_valid(_campaign):
		_campaign.choose(index)
		_update_hud()

func _on_transmission(speaker: String, words: String) -> void:
	if is_instance_valid(_campaign) and _campaign.entering:
		_hud.after_current_line(speaker,words)
	else:
		_hud.transmit(speaker,words)

func _on_story_sound(cue: String) -> void:
	if cue == "bell":
		_play(cue, Mission.Harbor.BEACON + Vector3.UP * 2, -3)
	else:
		_play(cue, _player.global_position + Vector3.UP, -9 if cue == "ferry_horn" else -7)

func _attack_origin(post: String) -> Vector3:
	if post == "gate":
		return _position_markers.front_start
	return _position_markers[post + "_start"]

func _begin_night() -> void:
	_night.begin()
	_watch_record.begin(_director.encounter,_registry)

func begin_session() -> void:
	if _director.phase != "prep" or _finished:
		var spec := current_raid()
		if spec.get("mode") == "live":
			spec["mode"] = "historical"
		elif spec.get("mode") in ["daily", "expedition"]:
			spec["mode"] = "training"
		_open(spec)
	_sync_reinforcement()
	set_map_open(false)
	_player.active = true
	_set_capture(_mouse_look)
	_hud.battle()
	if is_instance_valid(_night):
		_director.story_watch()
		var spec := _director.encounter
		if spec.get("gather",false):
			preparation.begin()
			return
		if spec.get("island",false) and not spec.get("equipped",false):
			Cycle.equip(spec, spec.get("stores",{}), spec.get("conditions","offline"))
			_night._spec = current_raid()
		_begin_night()
		_update_regalia()
		_hud.forecast(Cycle.reading(_expansion))
		return
	if is_instance_valid(_campaign):
		_campaign.begin()
		_update_hud()
		return
	_villagers.begin_watch()
	_director.start()
	if is_instance_valid(_mission):
		_mission.begin()
	_update_hud()

func leave_session() -> void:
	_open(_practice)
	set_map_open(true)

func apply_preferences(sensitivity: float, finish: String) -> void:
	_player.set_sensitivity(sensitivity)
	_player.set_finish(finish)
	_sync_reinforcement()

func open_raid(spec: Dictionary) -> bool:
	if spec.get("encounter") not in ["gate","gate_and_river"] or _director.phase not in ["prep","complete"]:
		return false
	_open(spec)
	return true

func current_raid() -> Dictionary:
	return _director.encounter.duplicate(true)

func session_finished() -> bool:
	return _finished

func _spawn_player() -> void:
	_player.global_position = _position_markers.player
	var toward: Vector3 = _position_markers.front_start-_player.global_position
	if is_instance_valid(_mission):
		toward = Mission.Harbor.SLED - _player.global_position
	_player.set_view(atan2(-toward.x,-toward.z),-0.045,true)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_director) or _map_open or _director.phase == "prep":
		return
	if _priming: return
	if _walking_on:
		_walk_on()
		return
	if _passage > 0.0:
		if preparation.active:
			_villagers.advance(delta, true, false, _player.global_position)
		_passage = maxf(0.0, _passage-delta)
		_fade.modulate.a = smoothstep(0.0,0.38,(0.65 if _arrival.text.is_empty() else 1.55)-_passage)
		if _passage <= 0.0:
			if preparation.active:
				preparation.depart()
				_player.velocity = Vector3.ZERO
				_player.active = true
				_begin_night()
				fade_in()
				if get_node("Winter")._mobile and _night.pack and DisplayServer.get_name()!="headless":
					_prime_pack()
			else:
				_next_session()
		return
	if _finished: return
	if not _hud.is_touch:
		var local := _player._head.global_basis.inverse() * _player._movement_target()
		_hud._touch_pad.preview_stick(Vector2(local.x,local.z)/Defender.RUN_SPEED)
	if _rising > 0:
		_rising = maxf(0.0,_rising-delta)
		_fade.modulate.a = smoothstep(0.0,0.36,_rising)
		if _rising <= 0: _fade.hide()
	if is_instance_valid(_night):
		if _player.global_position.y < -1.55:
			# A disappearing deck must not strand the keeper below the map,
			# including when the preparation clock is still running.
			var anchor := _player.last_ground
			if not anchor.is_finite() or anchor.distance_squared_to(_player.global_position)>256.:
				anchor = _night.entry_point() if _night.round.hunting or _night.visiting else Night.GATE_IN
			_player.velocity = Vector3.ZERO
			_player.global_position = anchor+Vector3.UP*.07
		if _director.encounter.get("island",false):
			preparation.poll(delta)
			if preparation.active:
				if preparation.advance(delta):
					if _night.on_foot:
						var follow: bool = _hud._guided or (_player.reach._manual<=0. and _player._movement_target().is_zero_approx())
						preparation.depart()
						_begin_night()
						if follow: _face_objective()
						return
					_transition("")
				return
		_villagers.advance_defense(delta)
		_night.advance(delta)
		if _hud._guided: _hud.follow_turn(_player,not _approaching())
		_watch_record.sample(_night,_registry)
		return
	if _player.global_position.y < -5.5:
		_player.velocity = Vector3.ZERO
		if is_instance_valid(_campaign):
			_player.global_position = _campaign.entry_position()
		else:
			_spawn_player()
	if is_instance_valid(_campaign):
		_campaign.advance(delta,_player)
		if _finished: return
		if _campaign.id != "ferry":
			if _campaign.id == "hearing" and is_instance_valid(_mission):
				_mission.harbor.advance(delta)
				_player.set_field_kit("case" if _campaign.active_chapter.stage == "clinic" else "lamp")
			_hud.advance_radio(delta)
			_update_hud()
			return
	_update_crew(delta)
	var river := _director.target_post == "river"
	_bear.advance(delta,_director,_player,_attack_origin(_director.target_post),_position_markers[_director.target_post])
	if _finished:
		return
	_recovery = maxf(0,_recovery-delta)
	if _contact_left >= 0:
		_contact_left -= delta
		if _contact_left <= 0:
			_contact_left = -1
			if _director.can_hit_bear() and _bear.can_strike(_player,_player.view_camera()):
				_director.strike(_charged_swing)
	_director.update(delta)
	if not _finished and is_instance_valid(_mission):
		_mission.advance(delta, _director)
	if _finished:
		return
	var luminous := _director.power_left > 0
	if _powered != luminous:
		_powered = luminous
		_player.set_powered(luminous)
	_traces.advance(delta,_bear,_director.phase,river)
	_villagers.advance(delta,false,_director.supply_ready,_player.global_position)
	_hud.advance_radio(delta)
	_update_hud()

func _update_hud() -> void:
	if is_instance_valid(_campaign) and is_instance_valid(_campaign.active_chapter):
		_update_chapter_hud()
		return
	var next_post := _director.waves[mini(_director.wave,_director.waves.size()-1)]
	var objective: Vector3 = _position_markers[next_post] + (Vector3.RIGHT * 7.0 if next_post == "river" else Vector3.BACK * 9.0)
	var story := is_instance_valid(_mission)
	if story:
		objective = _mission.destination(_director)
	elif _director.can_hit_bear() and _bear.visible:
		objective = _bear.global_position
	var walk_to := _mission.approach_point(_director) if story else objective
	_navigation.advance(1.0/Engine.physics_ticks_per_second,get_world_3d().direct_space_state,_player.global_position,walk_to)
	var waypoint := _navigation.next_point
	var offset := Vector3(waypoint.x,0,waypoint.y)-_player.global_position
	var forward := -_player.view_camera().global_basis.z
	var angle := Vector2(forward.x,forward.z).angle_to(Vector2(offset.x,offset.z))
	_hud.situate(_player.global_position,forward,objective,_director.can_hit_bear() and not story,_navigation.path())
	_hud.mark_bear(_bear.global_position, story and _bear.visible and _director.can_hit_bear())
	var threat_position := _bear.global_position - _player.global_position
	_hud.set_threat_direction(Vector2(forward.x,forward.z).angle_to(Vector2(threat_position.x,threat_position.z)), _bear.visible and _director.can_hit_bear() and threat_position.length() < 7.5)
	var in_range := _director.can_hit_bear() and _bear.can_strike(_player,_player.view_camera())
	_hud.update_battle(_director,angle,objective.distance_to(_player.global_position),in_range,_recovery,_bear.windup > 0)
	if story:
		_hud.story_objective(_mission.objective(_director), angle, objective.distance_to(_player.global_position), _mission.tide)
		var action := _mission.action(_player.global_position, _director)
		if not action.is_empty():
			_hud.context_action("bell" if action == "RING BELL" else ("line" if action == "TIE LINE" else "lens"), action)
			return
	if _can_heal():
		_hud.context_action("heal","HEAL")
	else:
		var post := _nearest_post()
		if post == "gate" and _director.brace_cooldown() <= 0:
			_hud.context_action("post","BRACE")
		elif post == "river" and _director.target_post == "river" and _director.phase == "charge":
			_hud.context_action("post","WINCH")
		else:
			_hud.context_action("")

func _update_chapter_hud() -> void:
	var chapter = _campaign.active_chapter
	var objective: Vector3 = chapter.destination()
	var at := _player.global_position
	var forward := -_player.view_camera().global_basis.z
	var path := PackedVector2Array()
	var origin := Vector2(at.x,at.z)
	var direction := Vector2(objective.x,objective.z) - origin
	if _player.at_helm:
		_hud._radar.vessel_yaw = chapter.inlet.boat.rotation.y
		_hud._radar.sea_marks = chapter.chart_marks()
		path = PackedVector2Array([origin,origin+direction])
	else:
		_hud._radar.sea_marks.clear()
		_navigation.advance(1.0/Engine.physics_ticks_per_second,get_world_3d().direct_space_state,at,objective)
		direction = _navigation.next_point-origin
		path = _navigation.path()
	var bearing := Vector2(forward.x,forward.z).angle_to(direction)
	_hud.situate(at,forward,objective,false,path)
	var readout := str(chapter.status()) if chapter.has_method("status") else ""
	_hud.explore(chapter.objective(),bearing,at.distance_to(objective),readout)
	var options := _campaign.choices()
	if options.is_empty() != _hud._options.is_empty() and _player.active:
		_set_capture(_mouse_look and options.is_empty())
	_hud.show_choices(options)
	var verb: String = chapter.action(at) if options.is_empty() else ""
	_hud.context_action("use" if not verb.is_empty() else "",verb)

func _release_attack(source: StringName) -> void:
	if is_instance_valid(_night): _night.release_action(source)

func _attack(source: StringName = &"") -> void:
	if is_instance_valid(_night):
		if not _map_open and not _finished: _night.press_action(source)
		return
	if _map_open or _finished or _director.phase in ["prep","story"] or _recovery > 0:
		return
	_charged_swing = _director.power_left > 0
	_player.swing_sword(_charged_swing)
	_contact_left = Director.CONTACT_TIME
	_recovery = Director.SWING_TIME

func _power() -> void:
	if is_instance_valid(_night):
		if not _map_open and not _finished: _night.trigger_power()
		return
	if not _map_open and not _finished and _director.phase != "story" and _director.activate_power():
		_powered = true
		_player.set_powered(true)
		_play("aurora",_player.global_position+Vector3.UP,-11)

func _hit_bear(_amount: int) -> void:
	_player.confirm_sword_contact()
	_hud.contact()
	if _director.bear_health > 0:
		_bear.damage_reaction()
	_play("blade_hit",_bear.global_position+Vector3.UP*1.2,-7.0)
	if _charged_swing:
		_traces.flash(_player.global_position+Vector3.UP*1.35,_bear.global_position+Vector3.UP*1.1)

func _hurt_player(_amount: int) -> void:
	_hud.hurt()
	_play("bear",_bear.global_position,-6.0)

func _can_heal() -> bool:
	return _director.can_resupply() and _villagers.can_hand_over() and _player.global_position.distance_squared_to(_villagers.runner.global_position) < 6.0

func _interact() -> void:
	if _map_open or _finished or _director.phase == "prep":
		return
	if is_instance_valid(_night):
		_night.interact()
		return
	if is_instance_valid(_campaign) and is_instance_valid(_campaign.active_chapter):
		if _campaign.active_chapter.interact(_player.global_position):
			_player.react()
		_update_hud()
		return
	if is_instance_valid(_mission) and _mission.interact(_player.global_position, _director, _bear.windup > 0):
		_player.react()
		_update_hud()
		return
	if _can_heal() and _director.collect_resupply():
		_villagers.handed_over()
		_player.react()
		return
	var post := _nearest_post()
	if not post.is_empty() and _director.interact(post):
		_player.react()
		if post == "river":
			_play("ice",_position_markers.river,-7.0)

func _tap_target(screen: Vector2) -> bool:
	if _map_open or _finished or not is_instance_valid(_night) or not _player.active: return false
	if _hud._waypoint.is_visible_in_tree() and _hud.is_touch:
		var radar := _hud._radar.get_global_rect()
		var pin := _hud._waypoint
		if screen.distance_to(radar.get_center()) < radar.size.x*0.5 or pin.get_global_rect().grow(13).has_point(screen):
			_face_objective()
			return true
	if not _hud._action.visible or _hud._action.disabled: return false
	if not _night.action.hit(_player.view_camera(),screen): return false
	_interact()
	return true

func _face_objective() -> void:
	if not _player.active or not (_hud._compass.visible or _hud._waypoint.visible): return
	_hud.face_route(_player,_approaching())


func _approaching() -> bool:
	if not is_instance_valid(_night): return false
	if preparation.active: return preparation._near.is_empty()
	if _hud._action.visible or _night.repair_held or _night.round.wave_number>1: return false
	return _night.round.phase=="build" and (_night.departure!=null or _night.on_foot)

func _input(event: InputEvent) -> void:
	if not is_instance_valid(_director) or _map_open or _director.phase == "prep":
		return
	if _finished:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_request_menu()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_release_attack(&"mouse")
	if event is InputEventKey and not event.echo:
		if event.physical_keycode == KEY_F and not event.pressed: _release_attack(&"key")
		_hud.reflect_key(event.physical_keycode,event.pressed)
	if event is InputEventKey and is_instance_valid(_night):
		if event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_R: _night.reload()
				KEY_1,KEY_2,KEY_X: _night.switch_weapon()
				_: pass
	if event is InputEventKey and event.pressed and not event.echo:
		if is_instance_valid(_campaign) and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_9 and not _campaign.choices().is_empty():
			_choose_story(event.physical_keycode-KEY_1)
			get_viewport().set_input_as_handled()
			return
		match event.physical_keycode:
			KEY_ESCAPE, KEY_M: _request_menu()
			KEY_F: _attack(&"key")
			KEY_Q: _power()
			KEY_E: _interact()
			KEY_C: _face_objective()
			KEY_1:
				if not is_instance_valid(_night): _director.assign("gate")
			KEY_2:
				if not is_instance_valid(_night): _director.assign("river")
			KEY_TAB:
				if not _hud.is_touch and _hud._options.is_empty():
					_mouse_look = not _mouse_look
					_hud.reset_navigation()
					if is_instance_valid(_night):
						_night.repair_held = false
						_night.cancel_action()
					_set_capture(_mouse_look)
			_: return
		get_viewport().set_input_as_handled()
	elif _player.active and not _hud.is_touch and event is InputEventMouseMotion:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not (event.button_mask & MOUSE_BUTTON_MASK_RIGHT):
			return
		# Discard the system warp generated when returning from the menu.
		if Engine.get_process_frames() > _capture_frame + 1:
			_player.look_delta(event.relative)
		get_viewport().set_input_as_handled()

# The pad and GUI consume their clicks first. Never activate the primary action through a button.
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	if not is_processing_input() or _map_open or _finished or not _player.active or _hud.is_touch or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and _tap_target(event.position):
		get_viewport().set_input_as_handled()
		return
	if preparation.active or not _hud._options.is_empty(): return
	if _director.phase == "story" and not is_instance_valid(_night):
		_interact()
	else:
		_attack(&"mouse")
	get_viewport().set_input_as_handled()

func _request_menu() -> void:
	if not _map_open and _passage <= 0.0:
		map_requested.emit()

func _pause_for_background() -> void:
	if is_instance_valid(_director) and not _map_open and not _finished and _director.phase != "prep":
		_request_menu()

func _notification(what: int) -> void:
	# Embedded game windows take keyboard focus while the application stays in front.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_pause_for_background()

func _set_capture(on: bool) -> void:
	if not _hud.is_touch and DisplayServer.get_name() != "headless":
		if on and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_capture_frame = Engine.get_process_frames()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func set_map_open(opened: bool) -> void:
	_map_open = opened
	if opened: _hud.dialogue.stop()
	for cue: AudioStreamPlayer3D in _sounds.get_children():
		cue.stream_paused = opened
	_hud.reset_navigation()
	_player.active = not opened and not _finished and _director.phase != "prep"
	_hud.visible = not opened
	_hud.process_mode = Node.PROCESS_MODE_DISABLED if opened else Node.PROCESS_MODE_INHERIT
	animate_crew(not opened)
	_bear.process_mode = Node.PROCESS_MODE_DISABLED if opened else Node.PROCESS_MODE_INHERIT
	if is_instance_valid(_night):
		_night.repair_held = false
		_night.cancel_action()
		_night.process_mode = Node.PROCESS_MODE_DISABLED if opened else Node.PROCESS_MODE_INHERIT
	_player.process_mode = Node.PROCESS_MODE_DISABLED if opened else Node.PROCESS_MODE_INHERIT
	if is_instance_valid(_campaign):
		_campaign.process_mode = Node.PROCESS_MODE_DISABLED if opened else Node.PROCESS_MODE_INHERIT
	_set_capture(_mouse_look and _player.active and (not is_instance_valid(_campaign) or _campaign.choices().is_empty()))

func journal() -> Dictionary:
	if not is_instance_valid(_campaign): return {}
	var current := str(_campaign.active_chapter.objective()) if is_instance_valid(_campaign.active_chapter) else ""
	if _campaign.id == "ferry" and is_instance_valid(_mission): current = _mission.objective(_director)
	var lines := _hud.dialogue.lines
	var history := _campaign.history
	var notes := PackedStringArray()
	var carbon: bool = history.has("signal") or (_campaign.id=="signal" and _campaign.active_chapter.stage in ["chart","identify","receiver","tune","decide","sent"])
	if carbon: notes.append("21:13 · Iven signed for the relief line, three minutes after the entry that says he left.")
	if history.has("signal"):
		notes.append("Runa’s call went out across the village." if history.signal.get("disclosure")=="broadcast" else "Runa’s call stayed on the private channel.")
	if history.has("crossing"): notes.append("North Cut · Runa handed over the brass shoe tag.")
	if history.has("pilot"):
		notes.append("Wreck locker · Eight names on the watch roll." if history.pilot.get("watch_roll",false) else "The outer lights were burning when Kestrel came in.")
	if history.has("ferry"): notes.append("Kestrel manifest · %d cases ashore." % int(history.ferry.get("cargo",0)))
	return {"title":Campaign.title(_campaign.id),"objective":current,"lines":lines.slice(maxi(0,lines.size()-4)),"notes":notes,"carbon":carbon}

func chart_pose() -> Transform3D:
	return Transform3D(_player.view_camera().global_basis,_player.global_position)

func _on_footstep(at: Vector3) -> void:
	var strength: float = clampf(_player._speed/6.65,0.0,1.0)
	var cue: String = "snow_step"
	if _player.footing == "snow":
		var ground := get_node_or_null("Winter")
		if ground and ground.has_method("track_footstep"):
			ground.track_footstep(at,_player._yaw-0.068*_player.gait.side)
	else:
		cue = "board_step" if _player.footing == "boards" else "ice_step"
	var gain := lerpf(-23.0,-14.0,strength) + (0.0 if cue=="snow_step" else 1.5)
	var pitch: float = 0.91+0.17*strength+0.018*_player.gait.side
	Soundscape.play(_sounds,cue,at,gain,pitch)

func _on_phase(phase: String, post: String) -> void:
	var start := _attack_origin(post)
	_bear.on_phase(phase,start,post)
	if phase == "dark_pier" or phase == "harbor":
		_bear.reset()
	_player.set_alert(phase in ["approach","duel","windup","charge","breakaway"])
	if phase == "approach":
		_villagers.spot(post,start)
		if post == "pier" and is_instance_valid(_mission):
			_hud.transmit("MARA", "Bear at the pier! Ring the fog bell when it lunges.")
			_on_story_sound("radio_key")
	elif phase == "charge" and post == "pier" and is_instance_valid(_mission):
		_hud.transmit("MARA", "Now! Ring it!")
	elif phase == "windup":
		_play("ice" if post == "river" else "bear",_bear.global_position,-6.0)

func _on_impact(post: String, damage: int, _reduced: int) -> void:
	if post == "gate":
		_gate_damage += damage
		_winter_call("impact_gate",float(_gate_damage)/100)
		_play("gate",_position_markers.gate,-4.0)
	elif post == "pier" and damage > 0 and is_instance_valid(_mission):
		if _guarded_case:
			_guarded_case = false
			_hud.transmit("DECKHAND","There goes the rail! Your cargo sling held all three cases.")
			_play("gate",_position_markers.pier,-4.0)
			return
		_mission.cargo -= 1
		_mission.harbor.set_cargo(_mission.cargo)
		_hud.transmit("DECKHAND", "Lost one case over the side. We've still got two.")
		_play("gate",_position_markers.pier,-4.0)
	elif post == "river" and damage > 0:
		_play("ice",_position_markers.river,-4.0)

# Compile the skinned material behind the opaque fade, before the clock runs.
func _prime_pack() -> void:
	if _night.pack.bears.is_empty(): return
	var bear = _night.pack.bears[0]
	if bear.hp > 0 or bear.visible: return
	var camera: Camera3D = _player.view_camera()
	var origin: Vector3 = bear.global_position
	bear.global_position = camera.to_global(Vector3(0,-1.15,-3))
	bear.show()
	_priming = true
	await RenderingServer.frame_post_draw
	if is_instance_valid(bear) and bear.hp == 0:
		bear.hide()
		bear.global_position = origin
	_priming = false


# Move the people and equipment to the next checkpoint after the last hit.
func _walk_on() -> void:
	var spec := current_raid()
	_expansion.selected = spec.territory
	var next := Cycle.build(_expansion,_winter_watch,spec.territory if spec.replay else "")
	var survivors: Node3D = _night.convoy if _night.convoy else _night.field
	survivors.reparent(self)
	var stick: Vector2 = _player.touch_input
	_open(next,true)
	_night.on_foot = true
	if spec.journey=="crossing":
		_night.field.crossing = survivors
		survivors.reparent(_night.field)
		_player.collision_mask |= 16
	elif spec.journey=="winch":
		survivors.north.gate.reparent(_night)
		_night.returning["Iven"] = survivors.cargo.iven
		if survivors.crossing: _night.returning["Mara"] = survivors.crossing.runner
		survivors.queue_free()
	else:
		_night.field.continue_patrol(survivors)
		survivors.queue_free()
	begin_session()
	_player.touch_input = stick


func _transition(message: String) -> void:
	_passage = 0.65 if message.is_empty() else 1.55
	_player.active = false
	_player.touch_input = Vector2.ZERO
	_arrival.text = message
	_fade.modulate.a = 0.0
	_fade.show()

func fade_in() -> void:
	_rising = 0.36
	_arrival.text = ""
	_fade.modulate.a = 1.0
	_fade.show()

func _finish_chapter(spec: Dictionary, result) -> void:
	var id: String = spec.territory
	var title: String = spec.label
	var total: int = spec.trail_kills + result.bears_stopped
	var detail := "%d bears stopped" % total
	var next := "Retry section"
	if not result.held:
		title = "Watchkeeper down"
		if result.loss_reason == "escort":
			title = result.escort_name + " was lost"
			detail = "Step between the bear and " + result.escort_name + " to block its attack."
		elif result.loss_reason in ["sled", "ice"]:
			title = "Sled lost"
			detail = "Free the sled before the ice breaks." if result.loss_reason == "ice" else "Stay beside Mara and protect the timber."
		elif result.loss_reason == "fire":
			title = "The fire went out"
			detail = "Carry timber to the fire before it burns out."
		elif result.loss_reason == "rescue":
			title = "The line gave way"
			detail = "Use the winch before the ice breaks apart."
		else:
			detail = "%s   ·   Section %d of 3" % [spec.label, spec.leg + 1]
	elif spec.leg < 2:
		var status := Journey.checkpoint(spec, result)
		if status != OK:
			_player.active = false
			_player.touch_input = Vector2.ZERO
			_set_capture(false)
			title = "Checkpoint unavailable"
			detail = "Could not save this section. Check available storage."
			result.held = false
		elif spec.get("island",false):
			_walking_on = true
			return
		else:
			title = {"crossing":"Timber ashore", "winch":"Iven rescued", "lamps":"Patrol found", "guide":"Tova is safe"}[spec.journey]
			next = "Next   ·   " + Journey.TITLES[Journey.LEGS[id][spec.leg+1]]
			detail = ("Bridge held   ·   12 timber" if result.cargo_reward == 12 else "Bridge breached   ·   6 timber") if spec.journey == "crossing" else detail
			detail += "\nCheckpoint saved"
	else:
		if spec.get("island",false) and Cycle.settle(spec, result, _winter_watch) == OK:
			_transition("East Bank cleared" if id == "river" else "Pine Ridge cleared")
			return
		var saved := ERR_CANT_CREATE if spec.get("island",false) else OK
		if not spec.replay and not spec.get("island",false):
			saved = _expansion.practice_clear(id, spec.cargo)
		if saved == OK:
			var cleared := Journey.remember(id, {})
			title = "River route secured" if id == "river" else "Pine Ridge secured"
			detail += "   ·   %d m²" % Expansion.Territories.area(id)
			next = "Claim territory" if _expansion.practice_can_claim(id) else "Village"
			if cleared != OK:
				detail += "\nReplay checkpoint retained"
		else:
			title = "Could not save your territory"
			detail = "Check storage, then retry this section."
			result.held = false
	_hud.show_result(result.held, result.player_health, total, 0, title, detail, next, Journey.stamp(id, spec.leg))


func _on_night_end(held: bool) -> void:
	if held: _watch_record.finish(_night,_registry)
	_finished = true
	var spec := current_raid()
	if not (held and spec.get("island",false) and spec.get("journey","") in ["crossing","winch","lamps","guide"]):
		_player.active = false
		_player.touch_input = Vector2.ZERO
		_set_capture(false)
	var result = _night.round
	if spec.get("verification",false) and held:
		_expansion.selected = spec.territory
		if Profile.persist()==OK:
			_director.encounter["secured_now"] = spec.territory
			_transition("Route cleared")
		else:
			_hud.show_result(false,0,0,0,"Could not save your route","Check storage, then retry.","Retry")
		return
	if spec.has("sortie"):
		var expedition: bool = spec.sortie.kind == "thaw"
		var heading := ("Expedition complete" if expedition else "Village held") if held else ("Expedition lost" if expedition else "Village breached")
		var bonus := Cycle.reward(spec.sortie) if held else 0
		var report := "%d bears stopped" % result.bears_stopped
		if bonus > 0: report += "   ·   +%d timber" % bonus
		if bonus < 0: report += "   ·   Save failed"
		_hud.show_result(held,result.player_health,result.bears_stopped,maxi(0,bonus),heading,report,"Continue" if held else ("Retry expedition" if expedition else "Retry defense"))
		return
	if spec.has("journey"):
		_finish_chapter(spec, result)
		return
	var loss := "Watchkeeper down" if result.loss_reason == "watchkeeper" else "Village lost"
	var title := "Village held" if held else "Night lost"
	var detail := "%d bears stopped  ·  Gate %d  ·  River %d" % [result.bears_stopped,result.health.gate,result.health.river]
	if not held:
		detail = loss + "\n" + detail
	if result.storehouse_health == 0:
		detail += "\nStorehouse destroyed · Supplies lost"
	var next := "Replay night"
	var payoff: int = result.supplies_delivered + result.landing_yield if held else 0
	if result.hunting and not spec.has("relief"):
		title = "Den cleared" if held else "Hunt lost"
		detail = "%d bears defeated · %s" % [result.bears_stopped, spec.label]
		next = "Replay hunt"
		if result.crossing:
			title = "Crossing secured" if held else "Crossing lost"
			next = "Retry crossing"
			if held:
				var bridge := "Bridge breached" if "river" in result.broken_posts else "Bridge held"
				detail = "%s   ·   %d timber recovered\n%d bears stopped" % [bridge, result.cargo_reward, result.bears_stopped]
			elif result.loss_reason == "escort":
				detail = result.escort_name + " was lost."
			elif result.loss_reason == "ice":
				detail = "The sled went through the ice. Free it before the thaw."
			elif result.loss_reason == "sled":
				detail = "The pack destroyed the sled."
			else:
				detail = "Watchkeeper down"
		if spec.get("mode") == "expedition":
			if held:
				if _expansion.remember_expedition(spec, result.bears_stopped) != OK:
					detail += "\nCould not save the expedition."
			next = "Claim territory" if held else "Return to village"
	elif spec.get("mode") == "winter":
		var saved := _expansion.record_winter(_winter_watch, spec, result, payoff)
		payoff += int(spec.get("trade_income",0))
		if not result.wounded.is_empty():
			detail += "\nInjured: " + ", ".join(result.wounded)
		if not result.lost.is_empty():
			detail += "\nLost: " + ", ".join(result.lost)
		if payoff > 0:
			detail += "\n+%d timber" % payoff
		if saved != OK:
			detail += "\nDawn report could not be saved."
		next = "Next watch" if spec.get("island", false) else ("Village" if _expansion.practice_owned("river") else "River crossing")
		if spec.get("island",false):
			title = "Dawn" if held else "Village breached"
			if not _winter_watch.ready_to_play():
				title = "Winter survived" if _winter_watch.villagers_alive() > 0 else "Village lost"
				next = "Next season" if _winter_watch.villagers_alive()>0 else "Rebuild"
			var report: PackedStringArray = []
			for side: String in _winter_watch.state.get("closed",[]):
				report.append("River trade cut" if side=="river" else "Gate trade cut")
			if not result.lost.is_empty(): report.append("Lost " + ", ".join(result.lost))
			elif not result.wounded.is_empty(): report.append("Wounded  " + ", ".join(result.wounded))
			if saved==OK and held and spec.has("relief") and result.objective_done: report.append("SOLdium restocked")
			if payoff > 0: report.append("+%d timber" % payoff)
			if _winter_watch.ready_to_play():
				title = ("Dawn" if held else "Village breached") + "   ·   S%d / N%d" % [_winter_watch.season(),spec.winter_night]
				if spec.has("relief"):
					title = spec.label + ("   ·   Held" if held else "   ·   Lost")
					if not held:
						var failure := "Watchkeeper down"
						if result.loss_reason == "cargo": failure = "Lost the " + _night.field.cargo_name
						if result.loss_reason == "escort": failure = result.escort_name + " was lost"
						report.insert(0, failure)
				elif result.storehouse_health == 0: report.append("Supplies lost")
			else:
				report = PackedStringArray(["%d nights held" % _winter_watch.state.held, "%d survivors" % _winter_watch.villagers_alive()])
			if saved != OK: report.append("Save failed")
			detail = "   ·   ".join(report) if not report.is_empty() else "%d survivors" % _winter_watch.villagers_alive()
		if saved == OK and spec.get("secured_now","") != "":
			_director.encounter["secured_now"] = spec.secured_now
			_transition(Expansion.Territories.plot(spec.secured_now).name + " cleared   ·   SOLdium restored")
			return
		if not _expansion.practice_owned("river"):
			_expansion.selected = "river"
	elif spec.get("mode") == "daily":
		var saved := _expansion.record_dawn(str(spec.id), held, payoff)
		if payoff > 0:
			detail += "\nRunners +%d timber  ·  Landing +%d" % [result.supplies_delivered, result.landing_yield]
		if saved != OK:
			detail += "\nDawn report could not be saved."
		next = "Village" if _expansion.can_hunt() else "Crew"
	elif spec.get("id") == "crew_practice" and result.landing_yield > 0:
		var saved := _expansion.practice_income(int(result.landing_yield))
		if saved == OK:
			detail += "\nRiver outpost delivered +%d practice timber." % result.landing_yield
	elif payoff > 0:
		detail += "\nRunners +%d timber in practice" % payoff
	_hud.show_result(held,result.player_health,result.bears_stopped,payoff,title,detail,next)


func _on_finished(held: bool) -> void:
	if held and is_instance_valid(_campaign) and _campaign.id == "ferry":
		_campaign.finish_chapter({"cargo":_mission.cargo,"health":_director.player_health})
		_player.set_powered(false)
		_player.set_carrying_lens(false)
		_director.story_watch()
		return
	_finished = true
	_player.active = false
	_player.touch_input = Vector2.ZERO
	_set_capture(false)
	var best := maxi(int(_save.get_value("outpost","best",0)),_director.integrity if held else 0)
	var timber := 6 + floori(float(_director.integrity)/10) if held and _director.encounter.get("mode") == "training" else 0
	var title := ""
	var detail := ""
	if is_instance_valid(_mission):
		if held:
			timber += _mission.cargo * 2
			title = "The ferry made it"
			detail = "%d of 3 medicine cases ashore    ·    +%d timber" % [_mission.cargo, timber]
			_save.set_value("story","night_ferry",maxi(_mission.cargo, int(_save.get_value("story","night_ferry",0))))
		elif _mission.expired:
			title = "The tide ran out"
			detail = "The Kestrel turned back with the medicine."
	_save.set_value("outpost","best",best)
	_save.set_value("outpost","timber",int(_save.get_value("outpost","timber",0))+timber)
	Profile.persist()
	_hud.show_result(held,_director.player_health,_director.defeated,timber,title,detail)

func _sync_reinforcement() -> void:
	_director.gate_reinforced = _director.encounter.get("mode") == "training" and bool(_save.get_value("outpost","gate_reinforced",false))
	_gate_reinforcement.visible = _director.gate_reinforced

func _nearest_post() -> String:
	var closest := ""
	var distance_squared := 10.8
	for post: String in POSTS:
		var marker: Vector3 = _position_markers[post]
		var test := _player.global_position.distance_squared_to(marker)
		if test < distance_squared:
			closest = post
			distance_squared = test
	return closest



func _crew_destination(post: String) -> Vector3:
	var home: Vector3 = _position_markers[post]
	return home + (Vector3(-1.4, 0.0, -0.55) if post == "river" else Vector3(-1.7, 0.0, -0.42))


func _update_crew(delta: float) -> void:
	var target := _crew_destination(_director.crew_post)
	var movement := target - _crew.global_position
	_director.crew_in_position = movement.length_squared() <= 0.014
	if movement.length_squared() > 0.014:
		_crew.global_position = _crew.global_position.move_toward(target, 2.7 * delta)
		_crew.rotation.y = lerp_angle(_crew.rotation.y, atan2(-movement.x, -movement.z), minf(1.0, 8.0 * delta))
		_pose(_crew, "walk", 1.0, 2.7)
	else:
		var turn := PI if _director.crew_post == "gate" else -PI / 2.0
		_crew.rotation.y = lerp_angle(_crew.rotation.y, turn, minf(1.0, 8.0 * delta))
		var working := _director.crew_post == _director.target_post and _director.phase in ["windup", "charge"]
		_pose(_crew, "work" if working else "idle", 1.0, 0.0)



func _build_reinforcement() -> void:
	_gate_reinforcement = MeshInstance3D.new()
	var beam := BoxMesh.new()
	beam.size = Vector3(3.67, 0.19, 0.22)
	_gate_reinforcement.mesh = beam
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#77503d")
	wood.roughness = 0.94
	_gate_reinforcement.material_override = wood
	add_child(_gate_reinforcement)
	var gate: Vector3 = _position_markers.gate
	_gate_reinforcement.global_position = gate + Vector3(0.0, 0.47, 1.65)
	for side: float in [-1.0, 1.0]:
		var strap := MeshInstance3D.new()
		var plate := BoxMesh.new()
		plate.size = Vector3(0.13, 0.26, 0.03)
		strap.mesh = plate
		strap.position = Vector3(side * 1.35, 0.0, -0.12)
		var iron := StandardMaterial3D.new()
		iron.albedo_color = Color("#454f59")
		iron.metallic = 0.59
		strap.material_override = iron
		_gate_reinforcement.add_child(strap)


func _marker(marker_name: String, fallback: Vector3) -> Vector3:
	var marker := find_child(marker_name, true, false) as Node3D
	return fallback if marker == null else marker.global_position



func _pose(actor: Node3D, pose: String, weight: float, motion: float) -> void:
	if actor.has_method("set_motion"):
		actor.call("set_motion", motion)
	if actor.has_method("set_pose"):
		actor.call("set_pose", pose, weight)


func _play(asset: String, at: Vector3, gain: float) -> void:
	Soundscape.play(_sounds,asset,at,gain)


func _winter_call(method: String, value: Variant = null) -> void:
	var winter := get_node_or_null("Winter")
	if winter == null or not winter.has_method(method):
		return
	if value == null:
		winter.call(method)
	else:
		winter.call(method, value)


func _read_practice() -> Dictionary:
	var decoded: Variant = null
	if FileAccess.file_exists(PRACTICE):
		decoded = JSON.parse_string(FileAccess.get_file_as_string(PRACTICE))
	if decoded is Dictionary:
		if (OS.has_feature("android") or OS.is_debug_build()) and OS.get_cmdline_user_args().has("--night-benchmark"):
			decoded["soak"] = true
			decoded["label"] = "Performance test"
		return decoded
	return {
		"id": "winter_post_practice",
		"mode": "training",
		"label": "Training night",
		"mission": "winter_night",
		"encounter": "gate_and_river",
		"rulesVersion": 1,
		"seed": 17,
		"source": "Authored scenario",
	}

func _update_regalia() -> void:
	var gold := _expansion.seeker()
	var glow: bool = Cycle.reading(_expansion).kind == "thaw"
	if not _map_open and not preparation.active and is_instance_valid(_night):
		glow = _night._spec.get("thaw",false)
	glow = glow or _expansion.perk()!=""
	var key := int(glow) + 2*int(gold)
	if key == _appearance: return
	_appearance = key
	_player._hands._blade.set_season(glow,gold)
	if gold and not is_instance_valid(_standard):
		_standard = Regalia.new()
		get_node("Winter").add_child(_standard)
	if is_instance_valid(_standard): _standard.visible = gold

func weather_offer() -> Dictionary:
	return {} if _expansion.pending_plot()!="" else Cycle.dispatch(_expansion,_winter_watch)


func _receive_island(payload: Dictionary) -> void:
	var quote: Dictionary = payload.get("quote",{})
	# Android rechecks the snapshot when a player taps a notification.
	# Its corrected range can share a second with the cached observation.
	if not quote.is_empty() and quote.get("at",0) >= _expansion.quote.get("at",0) and quote != _expansion.quote:
		_expansion.quote = quote
		if is_instance_valid(_night) and _director.encounter.get("island",false):
			preparation.price_changed()
		else:
			_hud.forecast(Cycle.reading(_expansion))
	if Cycle.arrival(payload,weather_offer(),int(Time.get_unix_time_from_system())):
		arrival = payload.destination


func _island_signed(payload: Dictionary) -> void:
	if payload.has("submitted"):
		await _confirm_deed(str(payload.submitted))
		return
	_expansion.pending = false
	var prior := Cycle.next_land(_expansion)
	if _expansion.restore(payload):
		_winter_watch.reconcile(_expansion)
		_expansion.settle_world(get_node("Winter"))
		_update_regalia()
		refresh_territory()
		if preparation.active and prior!="" and prior!=Cycle.next_land(_expansion):
			# Restoring on a new device can complete the route being prepared.
			_expansion.selected = prior
			territory_requested.emit()


func _confirm_deed(parcel: String) -> void:
	_expansion.pending = true
	_expansion.notice = "Confirming on Devnet…"
	var result: Dictionary = await _registry.confirm(_expansion,parcel)
	_island_signed(result)


func _open_browser(kind: String, partner := "", receipt := "", plan := {}) -> void:
	if not _deed or _deed.begin(kind,_expansion.owner,partner,receipt,plan)!=OK:
		_expansion.notice = "Could not open the wallet."
		return
	_expansion.wallet_open = true
	_expansion.notice = "Waiting for your browser…"


func _deed_finished(kind: String, signed: Dictionary, error: String) -> void:
	_expansion.wallet_open = false
	if error!="":
		_expansion.notice = error
		return
	if kind in ["link","reward"]:
		_expansion.pending = true
		_expansion.notice = "Verifying signature…"
		var result: Dictionary = await _registry.request("/island/confirm" if kind=="link" else "/nights/rewards/confirm",signed)
		if kind=="link": _island_signed(result)
		else:
			result["action"] = "rewards"
			_daily_signed(result)
	else:
		_confirm_deed(kind)


func _link_wallet() -> void:
	if _bridge.island_active:
		_expansion.pending = true
		_bridge.sign_island("",_expansion.owner)
	elif _deed:
		_open_browser("link")
	else:
		_expansion.notice = "Wallet unavailable."


func _claim_territory() -> void:
	var id := _expansion.selected
	if not _expansion.signable(id): return
	if not _expansion.linked():
		_link_wallet()
		return
	if _expansion.pending or _expansion.wallet_open: return
	var session := _expansion.session
	_expansion.pending = true
	_expansion.notice = "Checking the route…"
	var request := {"parcel":id,"session":session}
	var proof := request.duplicate()
	proof["parts"] = _watch_record.history(id)
	var result: Dictionary = await _registry.request("/island/qualify",proof)
	if session!=_expansion.session: return
	if result.get("verified",false):
		_expansion.notice = "Preparing Devnet claim…"
		if _bridge.island_active:
			_bridge.submit_deed(id,_expansion.owner,session)
			return
		result = await _registry.request("/island/plan",request)
		if session!=_expansion.session: return
		if result.get("existing",false):
			await _confirm_deed(id)
			return
		if result.has("signature"):
			_expansion.pending = false
			_open_browser(id,"","",result)
			return
	_expansion.pending = false
	_expansion.notice = result.get("error","Claim unavailable. Try again.")
	if result.get("expired",false): _expansion.session = ""


func _receive_daily(payload: Dictionary) -> void:
	_expansion.update(payload)
	_hud.forecast(Cycle.reading(_expansion))


func _daily_signed(payload: Dictionary) -> void:
	_expansion.pending = false
	if not bool(payload.get("success", false)):
		_expansion.notice = str(payload.get("error", "Wallet approval did not complete."))
		return
	var seal: Dictionary = payload.get("seal", {})
	if payload.get("action") == "rewards":
		var finish := str(seal.get("finish", ""))
		if str(seal.get("playerId",""))!=_expansion.owner:
			_expansion.notice = "Use the linked wallet."
			return
		_expansion.grant_finish(finish)
		_expansion.notice = "%s unlocked" % finish.capitalize()
		return
	if payload.get("action") == "claims":
		var parcel := str(seal.get("territoryId", "river"))
		var saved := _expansion.record_claim(str(seal.get("playerId", "")), parcel)
		_expansion.notice = "Claim registered." if saved == OK else "The claim was signed, but this device could not save it."
		refresh_territory()
		return
	if payload.get("date") != _expansion.date():
		_expansion.notice = "The UTC night changed. Refresh the watch."
		return
	_expansion.locked = true
	_expansion.wallet = str(seal.get("playerId", ""))
	_save.set_value("landing", "last_wallet", _expansion.wallet)
	_expansion.online_claims = seal.get("ownedPlots", [])
	refresh_territory()
	Profile.persist()
	_open(_expansion.defense(seal.get("plan", {}), true))
	signed_night_ready.emit()


func _launch_expedition(payload: Dictionary) -> void:
	_expansion.expedition_pending = false
	if not payload.get("success", false):
		_expansion.notice = str(payload.get("error", "Expedition unavailable."))
		return
	if payload.get("date") != _expansion.date():
		_expansion.notice = "The next Daily Watch has started."
		return
	var id := str(payload.get("territoryId", "river"))
	_open(_expansion.expedition(true, id, str(payload.expeditionId)))
	signed_night_ready.emit()


func sign_market_receipt(partner: String, receipt: String) -> void:
	if _expansion.pending or _expansion.wallet_open or partner not in ["jupiter","marinade"]: return
	if not _expansion.linked():
		_link_wallet()
		return
	var base58 := RegEx.create_from_string("^[1-9A-HJ-NP-Za-km-z]{64,88}$")
	if not base58.search(receipt):
		_expansion.notice = "Paste a public transaction signature."
		return
	_expansion.notice = ""
	if _bridge.island_active:
		_expansion.pending = true
		_bridge.sign_night("rewards", _expansion.date(), {}, {"partner":partner,"receipt":receipt,"owner":_expansion.owner})
	else:
		_open_browser("reward",partner,receipt)


func refresh_territory() -> void:
	if DisplayServer.get_name()!="headless": _registry.ranking(_expansion)


func adjust_crew(role: String, amount: int) -> void:
	_expansion.adjust(role,amount)


func choose_watch(action: String) -> bool:
	if _expansion.wallet_open:
		if action == "cancel_wallet":
			_deed.cancel()
			_expansion.wallet_open = false
			_expansion.notice = ""
		return false
	if _expansion.pending or _expansion.expedition_pending:
		return false
	_expansion.notice = ""
	if action.begins_with("parcel/"):
		var id := action.get_slice("/", 1)
		if not Expansion.Territories.plot(id).is_empty():
			_expansion.selected = id
		return false
	match action:
		"weather":
			if _expansion.pending_plot()!="": return false
			var trip := Cycle.excursion(_expansion,_winter_watch)
			if trip.is_empty(): return false
			_open(trip)
			return true
		"alerts":
			_bridge.toggle_alerts()
		"link":
			_link_wallet()
		"deed":
			_claim_territory()
		"proof":
			var link := _expansion.proof()
			if link != "": OS.shell_open(link)
		"verify_route":
			var id := _expansion.selected
			if not _expansion.practice_can_claim(id) or _expansion.pending: return false
			_expansion.notice = ""
			if id in ["river","ridge"]:
				if Journey.remember(id,{})!=OK: return false
				_open(Cycle.build(_expansion,_winter_watch,id))
			else:
				var spec := Cycle.build(_expansion,_winter_watch)
				_expansion.assign_route(spec,id)
				spec["verification"] = true
				_open(spec)
			return true
		"play", "replay":
			if _expansion.pending_plot()!="":
				_expansion.selected = _expansion.pending_plot()
				territory_requested.emit()
				return false
			if not _winter_watch.ready_to_play() and _winter_watch.restart() != OK:
				return false
			var parcel := _expansion.selected if action == "replay" else ""
			if parcel != "" and parcel not in ["river","ridge"]: return false
			if parcel != "" and not (_expansion.practice_owned(parcel) or _expansion.practice_can_claim(parcel)):
				return false
			_open(Cycle.build(_expansion, _winter_watch, parcel))
			return true
		"winter":
			if not _winter_watch.ready_to_play():
				return false
			if _expansion.crew_left() != 0:
				_expansion.notice = "Assign the rest of your crew."
				return false
			_open(_winter_watch.defense(_expansion.plan, _expansion.defense(_expansion.plan, false)))
			return true
		"new_winter":
			if _winter_watch.restart() == OK:
				_open(_winter_watch.defense(_expansion.plan, _expansion.defense(_expansion.plan, false)))
				return true
		"hunt_local", "replay_crossing", "replay_ridge":
			var replay := action != "hunt_local"
			if replay:
				_expansion.selected = "ridge" if action == "replay_ridge" else "river"
			var id := _expansion.selected
			var earned := _expansion.practice_owned(id) or _expansion.practice_can_claim(id)
			if id in ["river","ridge"] and _local_hunt() and earned == replay:
				_open(Journey.prepare(_expansion.expedition(false, id), replay))
				return true
		"practice":
			if _expansion.crew_left() == 0:
				_open(_expansion.defense(_expansion.plan, false))
				return true
		"visit_landing":
			if _expansion.owns_plot(_expansion.selected, false) or _expansion.owns_plot(_expansion.selected, true):
				_open(_expansion.visit())
				return true
		"trade_brace":
			if _expansion.buy_trade_brace() == OK:
				_expansion.notice = "Bridge brace fitted for daily defenses."
		"river_brace":
			if _expansion.buy_river_brace() == OK:
				_expansion.notice = "Bridge brace fitted."
		"hunt":
			if _expansion.can_hunt() and _bridge.territories_active:
				_expansion.expedition_pending = true
				_bridge.start_expedition(_expansion.date(), _expansion.selected)
		"orders":
			if _expansion.available and not _expansion.locked and not _expansion.date().is_empty() and _expansion.crew_left() == 0:
				_expansion.pending = true
				_bridge.sign_night("orders", _expansion.date(), _expansion.plan)
		"claims":
			if _expansion.can_claim():
				_expansion.pending = true
				_bridge.sign_night("claims", _expansion.date(), {}, _expansion.claim_evidence())
	return false


func _on_callout(payload: Dictionary) -> void:
	_live_feed = str(payload.get("feed",""))
	_wallet_fixture = str(payload.get("fixture","")) == "SYNTHETIC SIGNING CHECK — no market data"
	var price: Variant = payload.get("price")
	var item: Variant = payload.get("callout")
	_live_price = price if price is Dictionary else {}
	_live_callout = item if item is Dictionary else {}
	if payload.get("seal") is Dictionary:
		_remember_seal(payload.seal)

func _on_seal(payload: Dictionary) -> void:
	_seal_pending = false
	if payload.get("success",payload.get("ok",false)):
		var seal: Variant = payload.get("seal",payload)
		if seal is Dictionary:
			_remember_seal(seal)
		_live_notice = ""
	else:
		_live_notice = str(payload.get("error","Wallet approval did not complete."))
	_bridge.refresh()

func _remember_seal(seal: Dictionary) -> void:
	if seal.get("plan") is Dictionary and not str(seal.get("calloutId","")).is_empty():
		_sealed_id = str(seal.calloutId)
		_sealed_plan = seal.plan.duplicate(true)

func _seal_seconds() -> float:
	var deadline := str(_live_callout.get("sealDeadline",""))
	if deadline.length() < 19:
		return 0.0
	return float(Time.get_unix_time_from_datetime_string(deadline.left(19)))-Time.get_unix_time_from_system()

func choose_live_post(post: String) -> void:
	if post in POSTS and not _seal_pending:
		_live_post = post

func _local_hunt() -> bool:
	var required := str(Expansion.Territories.plot(_expansion.selected).get("parent", ""))
	return required.is_empty() or _expansion.practice_owned(required)


func live_event() -> Dictionary:
	if _bridge.daily_active or not _bridge.active:
		var info := _expansion.view()
		var conditions := Cycle.reading(_expansion)
		info.price_text = Cycle.ticker(conditions, true)
		info.price_tick = conditions
		info["dispatch"] = weather_offer().get("label","")
		info["mobile_wallet"] = _bridge.island_active
		info["wallet_available"] = _bridge.island_active or _deed!=null
		info["alerts"] = _bridge.alerts
		info["linked"] = _expansion.owner.right(4) if _expansion.linked() else ""
		info["seeker"] = _expansion.seeker()
		info["season"] = _winter_watch.season()
		info["kit_id"] = Profile.kit_id(current_raid()) if preparation.active else ""
		info["routes"] = _winter_watch.state.get("closed",[])
		if _bridge.island_active: _bridge.update_widget(info.secured_area,_winter_watch.state.night)
		_update_regalia()
		info.merge({
			"conditions": conditions.kind, "focus": Cycle.next_land(_expansion),
			"in_progress": Journey.index("river") + Journey.index("ridge") > 0,
			"secured": _expansion.secured_plots(),
			"yard": preparation.active, "winter_ready": _winter_watch.ready_to_play(), "winter_night": int(_winter_watch.state.night),
			"nights_held": int(_winter_watch.state.held), "villagers": _winter_watch.villagers_alive(),
			"local_hunt": _local_hunt(), "shared_available": _bridge.island_active or _deed!=null,
		})
		return info
	var title := "Live event"
	var info := {"title":title,"detail":"","action":"","waiting":_seal_pending,"post":_live_post}
	if _live_callout.is_empty() or not _bridge.active:
		return info
	var id := str(_live_callout.get("id",""))
	var line := "Breach line $%.2f" % float(_live_callout.get("thresholdUsd",0))
	if _wallet_fixture:
		line = "Synthetic signing check. No market data."
	elif _live_price.has("usd"):
		line = "SOL $%.2f   ·   " % float(_live_price.usd) + line
	match _live_callout.get("state"):
		"warning":
			if _sealed_id == id:
				var post := "river" if int(_sealed_plan.get("riverCrew",0)) > int(_sealed_plan.get("gateCrew",0)) else "gate"
				info.post = post
				line += "\nCrew sealed at the " + post + "."
			elif _live_feed != "fresh":
				line += "\nWaiting for a fresh quote."
			elif _seal_seconds() <= 0:
				line += "\nOrders closed."
			else:
				info.action = "Waiting for wallet" if _seal_pending else "Seal crew order"
				line += "\nOrders close in %d min." % ceili(_seal_seconds()/60)
		"breach": line += "\nBreach confirmed."
		"held": line += "\nThe village held."
		"raid": info.action = "Play live raid"
		_: return info
	info.detail = line + ("\n"+_live_notice if not _live_notice.is_empty() else "")
	return info

func activate_live_event() -> bool:
	if not _bridge.active or _live_callout.is_empty():
		return false
	var id := str(_live_callout.get("id",""))
	var state := str(_live_callout.get("state",""))
	if state == "raid" and _live_callout.get("raid") is Dictionary:
		var spec: Dictionary = _live_callout.raid.duplicate(true)
		if spec.get("encounter") not in ["gate","gate_and_river"]:
			return false
		spec["plan"] = _sealed_plan.duplicate(true) if _sealed_id == id else {"gateCrew":1,"riverCrew":0}
		_open(spec)
		return true
	if state == "warning" and _live_feed == "fresh" and _seal_seconds() > 0 and _sealed_id != id and not _seal_pending:
		_live_notice = ""
		_seal_pending = true
		_bridge.seal(id,_live_post)
	return false
