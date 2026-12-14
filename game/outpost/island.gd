extends Node

const Cycle := preload("res://world/island_cycle.gd")
const Warmup := preload("res://outpost/warmup.gd")
const Geometry := preload("res://world/geometry.gd")
const Menu := preload("res://ui/menu.gd")
const Profile := preload("res://outpost/profile.gd")
const VILLAGE := "res://outpost/outpost.tscn"

var _menu: Menu
var _brief := preload("res://ui/mission_scroll.gd").new()
var briefings := DisplayServer.get_name() != "headless"
var _village: Node3D
var _pending_raid: Dictionary = {}
var _poll := 0.0
var _brief_poll := 0.0
var _booting := true
var _overlook: Camera3D
var _loading_village := false
var _loading_geometry := false
var _pan := 0.0


func _ready() -> void:
	get_tree().set_quit_on_go_back(false)
	Profile.apply_audio()
	_menu = Menu.new()
	add_child(_menu)
	var page := CanvasLayer.new()
	page.layer = 32
	add_child(page)
	page.add_child(_brief)
	_brief.accepted.connect(_enter)
	_brief.closed.connect(_leave)
	_menu.page_changed.connect(_framing)
	_menu.start_requested.connect(_start)
	_menu.patrol_requested.connect(_start_patrol)
	_menu.resume_requested.connect(_resume)
	_menu.abandon_requested.connect(_leave)
	_menu.preferences_changed.connect(_apply_preferences)
	_menu.live_requested.connect(_activate_event)
	_menu.post_chosen.connect(_choose_post)
	_menu.crew_adjusted.connect(_adjust_crew)
	_menu.watch_chosen.connect(_watch)
	_menu.territories_requested.connect(_refresh_territories)
	_menu.market_receipt.connect(_sign_market_receipt)
	_load_village.call_deferred()


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or not is_inside_tree(): return
	if _booting or (_menu.visible and _menu.page in ["home","error"]):
		if Engine.has_singleton("Bearricade"):
			Engine.get_singleton("Bearricade").call("backgroundGame")
		else:
			get_tree().quit()
	elif _brief.visible:
		_brief.cancel()
	elif _menu.visible:
		if _menu._live.get("waiting",false): return
		if _menu.page=="pause": _resume()
		else: _menu._back()
	elif is_instance_valid(_village):
		_village._request_menu()


func _load_village() -> void:
	# Present the loading artwork before instantiating the island, even when the
	# resource pack is already in the OS cache.
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var err := ResourceLoader.load_threaded_request(VILLAGE)
	if err != OK:
		_menu.show_page("error")
		return
	_loading_village = true
	if ResourceLoader.exists(Geometry.FILE):
		_loading_geometry = ResourceLoader.load_threaded_request(Geometry.FILE) == OK
	var warm := OS.has_feature("mobile") and DisplayServer.get_name() != "headless"
	var progress := []
	while ResourceLoader.load_threaded_get_status(VILLAGE, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not progress.is_empty():
			_menu.progress(float(progress[0]) * (0.32 if warm else 0.9))
		await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(VILLAGE) as PackedScene
	_loading_village = false
	if _loading_geometry:
		var shapes := ResourceLoader.load_threaded_get(Geometry.FILE)
		_loading_geometry = false
		if shapes: get_tree().root.set_meta(Geometry.CACHE, shapes.get_meta("meshes"))
	if scene == null:
		_menu.show_page("error")
		return
	_menu.progress(0.38 if warm else 0.93)
	await get_tree().process_frame
	_village = scene.instantiate()
	add_child(_village)
	_overlook = Camera3D.new()
	add_child(_overlook)
	_overlook.near = 0.2
	_overlook.far = 350.0
	_village.connect("next_watch",_watch.bind("play"))
	_village.connect("map_requested", _pause)
	_village.yard_requested.connect(_open_yard)
	_village.connect("signed_night_ready", _start)
	_village.connect("orders_requested", _open_orders)
	_village.connect("chapter_requested", _chapter)
	_village.connect("territory_requested", _open_village)
	_village.connect("village_requested", _open_village)
	_menu.update_event(_village.call("live_event"))
	_village.call("set_map_open", true)
	_village.show()
	_apply_preferences()
	if warm:
		_village._player.hide()
		_overlook.make_current()
		_pan_camera()
		var preview := Warmup.new()
		_overlook.add_child(preview)
		_menu.progress(0.53)
		await RenderingServer.frame_post_draw
		preview.draw_kit(_village._player._hands)
		_menu.progress(0.71)
		await RenderingServer.frame_post_draw
		preview.draw_route(_village.get_node("Winter")._materials)
		_menu.progress(0.85)
		await RenderingServer.frame_post_draw
		preview.free()
		_village.get_node("Winter").set_evening(true)
		_menu.progress(0.97)
		await RenderingServer.frame_post_draw
	_menu.progress(1.0)
	await get_tree().process_frame
	_booting = false
	_menu.enter_home()
	if not _pending_raid.is_empty():
		var spec := _pending_raid
		_pending_raid = {}
		open_raid(spec)


func _exit_tree() -> void:
	# A quick close during the splash must finish the resource request before
	# the engine tears down the archive and the rendering server.
	if _loading_geometry:
		ResourceLoader.load_threaded_get(Geometry.FILE)
		_loading_geometry = false
	if _loading_village:
		ResourceLoader.load_threaded_get(VILLAGE)
		_loading_village = false


func _framing(page: String) -> void:
	if not is_instance_valid(_overlook) or not _overlook.is_inside_tree() or not is_instance_valid(_village): return
	var map := page == "village"
	if _menu.paused_watch and not map:
		_village._player.show()
		_village._player.view_camera().make_current()
		return
	_village.show()
	_village._player.hide()
	_overlook.make_current()
	if not _menu.paused_watch:
		_village._night.posts.hide_markers()
		_village._set_watch_crew(true)
		var world = _village.get_node("Winter")
		world.set_evening(true)
		world.set_story_weather("hearing" if map else "river")
		world.set_thaw(_menu._live.get("conditions","") == "thaw")
		world.set_landing(_village._expansion.practice_owned("river"),false)
		world.set_ridge(_village._expansion.practice_owned("ridge"),false)
		_village._expansion.settle_world(world)
		if map: world.get_node("WinterDusk").environment.fog_density = 0.002
		if not map:
			world.get_node("Snowfall").position = Vector3(-4,9,2)
			if page == "home": _village._villagers.begin_watch()
	if map:
		_overlook.projection = Camera3D.PROJECTION_ORTHOGONAL
		# Keep the overhead map legible even during a blizzard, without changing field visibility.
		_overlook.environment = _village.get_node("Winter/WinterDusk").environment.duplicate()
		_overlook.environment.fog_density = 0.002
		const Overhead := preload("res://assets/map/overhead.gd")
		_overlook.size = Overhead.SIZE.y
		var focus := Vector3(-12,0,Overhead.CENTRE.z)
		_overlook.position = focus+Overhead.TILT
		_overlook.look_at(focus)
		if _menu.paused_watch: _menu._village_map.feet = _village._player.global_position
		_menu._village_map.frame(_overlook)
	else:
		_overlook.environment = null
		_overlook.projection = Camera3D.PROJECTION_PERSPECTIVE
		_overlook.fov = 48
		_pan_camera()


func _pan_camera() -> void:
	# Pan between the stall and the bell, keeping the title clear of the sign.
	_overlook.position = Vector3(-3.65+sin(_pan*0.095)*0.32, 2.80+sin(_pan*0.125)*0.12, 7.42+cos(_pan*0.085)*0.15)
	_overlook.look_at(Vector3(0.8,1.74,-5.4+sin(_pan*0.095)*0.48))


func _process(delta: float) -> void:
	if _booting or not is_instance_valid(_village): return
	if _brief.visible:
		_brief_poll -= delta
		if _brief_poll <= 0.0:
			_brief_poll = 0.5
			_brief.refresh(Cycle.reading(_village._expansion))
		return
	if not _village.arrival.is_empty():
		var kind: String = _village.arrival
		_village.arrival = ""
		# Never abandon a checkpoint, interrupt a wallet sheet or discard an active fight.
		if _menu.visible and not _menu.paused_watch and not _village._expansion.pending and _village.weather_offer().get("kind","") == kind:
			_watch("weather")
			return
		if _menu.visible and _menu.paused_watch and _menu.page == "pause" and _village.current_raid().get("conditions","") == kind:
			_resume()
			return
	if not _menu.visible: return
	if not _menu.paused_watch and _menu.page != "village":
		_village._villagers.advance(delta, true, false, _overlook.position)
		_pan += delta
		_pan_camera()
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.5
	_menu.update_event(_village.call("live_event"))


func _start() -> void:
	if _booting or not is_instance_valid(_village):
		return
	_menu.hide()
	if briefings and _brief.present(_village.current_raid(),Cycle.reading(_village._expansion)):
		_village.set_map_open(true)
		_village.show()
		_village._player.hide()
		_overlook.make_current()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	_enter()


func _enter() -> void:
	_village.show()
	_village._player.show()
	_village._player.view_camera().make_current()
	_village.call("set_map_open", false)
	_apply_preferences()
	_village.call("begin_session")
	if _village.current_raid().get("island",false):
		_village.fade_in()


func _start_patrol() -> void:
	if not _booting and _village.open_patrol(): _start()

func _open_yard(page: String) -> void:
	if not _village.preparation.active: return
	_village.set_map_open(true)
	_menu.update_event(_village.live_event())
	_menu.from_yard = true
	_menu.paused_watch = true
	if page == "shop": _menu._open_shop()
	else: _menu.show_page("crew")

func _pause() -> void:
	_village.call("set_map_open", true)
	_menu.update_event(_village.call("live_event"))
	if _village.call("session_finished"):
		_leave()
	else:
		_menu.journal = _village.call("journal")
		_menu.enter_pause()


func _resume() -> void:
	_menu.hide()
	_village.show()
	_village._player.show()
	_village._player.view_camera().make_current()
	_village.call("set_map_open", false)
	_apply_preferences()


func _leave() -> void:
	_village.call("leave_session")
	_village.hide()
	_menu.update_event(_village.call("live_event"))
	_menu.enter_home()


func _apply_preferences() -> void:
	if is_instance_valid(_village):
		_village.call("apply_preferences", Profile.sensitivity(), Profile.finish())
		_village.get_node("Winter").apply_graphics()


func _activate_event() -> void:
	if _village.call("activate_live_event"):
		_start()
	else:
		_menu.update_event(_village.call("live_event"))


func _chapter(parcel: String, replay: bool) -> void:
	_village._expansion.selected = parcel
	if _village.current_raid().get("island",false):
		_village._open(_village.Cycle.build(_village._expansion, _village._winter_watch, parcel if replay else ""))
		_start()
	else:
		_watch("hunt_local" if not replay else ("replay_crossing" if parcel == "river" else "replay_ridge"))


func _open_orders() -> void:
	_village.call("leave_session")
	_village.hide()
	_menu.paused_watch = false
	_menu.update_event(_village.call("live_event"))
	_menu.show_page("crew")


func _open_village() -> void:
	_village.call("leave_session")
	_village.hide()
	_menu.paused_watch = false
	_menu.update_event(_village.call("live_event"))
	_menu.show_page("village")
	_refresh_territories()


func _adjust_crew(role: String, amount: int) -> void:
	_village.call("adjust_crew", role, amount)
	_menu.update_event(_village.call("live_event"))


func _watch(action: String) -> void:
	if _village.call("choose_watch", action):
		_start()
	else:
		_menu.update_event(_village.call("live_event"))


func _refresh_territories() -> void:
	if is_instance_valid(_village):
		_village.call("refresh_territory")


func _sign_market_receipt(partner: String, receipt: String) -> void:
	if is_instance_valid(_village):
		_village.call("sign_market_receipt", partner, receipt)
		_menu.update_event(_village.call("live_event"))


func _choose_post(post: String) -> void:
	_village.call("choose_live_post", post)
	_menu.update_event(_village.call("live_event"))


func open_raid(spec: Dictionary) -> bool:
	if spec.get("encounter") not in ["gate", "gate_and_river"]:
		return false
	if _booting or not is_instance_valid(_village):
		_pending_raid = spec.duplicate(true)
		return true
	if not _village.call("open_raid", spec):
		return false
	_start()
	return true


func current_raid() -> Dictionary:
	if is_instance_valid(_village):
		return _village.call("current_raid")
	return _pending_raid.duplicate(true)
