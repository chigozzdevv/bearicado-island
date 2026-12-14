extends RefCounted
## A load is six half-length logs. The saved list is a ledger of placements,
## never a running HP bonus. Rebuilding the round applies each placement once.
const Journey := preload("res://raids/trail/journey.gd")
const Bundles := preload("res://raids/night/bundles.gd")
const STRENGTH := 48
const HOLD := 1.3
var left := 0
var supplies: Bundles
var active := false
var _near := ""
var _held := 0.0
var _fitted := []
var _posts := {}
var _notice := ""
var _notice_time := 0.0
var _blocked := false
var _runners: Array[Node3D] = []

func _fit_sled(night) -> void:
	var winter = night._winter
	for side: float in [-1,1]:
		var rail := Node3D.new()
		night.convoy.cargo.add_child(rail)
		rail.name = "SledBrace"
		rail.position = Vector3(0,0.65,side*0.603)
		_runners.append(rail)
		for x: float in [-0.46,0.46]:
			winter._cylinder(rail,Vector3(x,0,0),0.073,0.075,0.92,"pale",10).rotation.z = PI/2
			winter._cylinder(rail,Vector3(x*1.7,0,0),0.079,0.079,0.082,"cloth",10).rotation.z = PI/2
		winter._cylinder(rail,Vector3.ZERO,0.079,0.079,0.11,"iron",10).rotation.z = PI/2
		if winter._mobile:
			preload("res://outpost/mobile_scenery.gd").fittings(rail,winter._materials,"moving/sled-brace")

func sled_hit(convoy: Node3D, health: int) -> void:
	var left_over := clampi(ceili((health - 100)/17.5), 0, 2)
	while _runners.size() > left_over:
		var rail: Node3D = _runners.pop_back()
		var outward := signf(rail.position.z)
		rail.reparent(convoy)
		var fall := rail.create_tween().set_parallel()
		fall.tween_property(rail,"position:z",rail.position.z+outward*0.35,0.46)
		fall.tween_property(rail,"position:y",rail.position.y-0.64,0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		fall.tween_property(rail,"rotation:y",outward*0.49,0.46)
		fall.chain().tween_callback(rail.queue_free).set_delay(2.0)

func begin(night) -> void:
	var spec: Dictionary = night._spec
	if night.convoy and night.round.sled_capacity > 100: _fit_sled(night)
	left = clampi(int(spec.get("lots", 0)), 0, 2)
	if left == 0 or night._hunt: return
	for side in spec.get("fitted", []):
		if left > 0 and side in ["gate","river"]:
			_attach(night,side,false)
	if left <= 0: return
	active = true
	night.posts.hide_markers()
	var later := maxi(0, int(spec.get("settlements",0))-2)
	night.round.remaining = 4.0 + (26.0 if night.journey == "gate" else 20.0 - later * 2.0)
	night._player.night_weapon(false,false)
	night._player.set_field_kit("lamp")
	if night.journey=="gate" and spec.get("island",false):
		supplies = Bundles.new()
		supplies.build(night,left)
		night.round.remaining = 25. + 10.*left - (5. if spec.get("conditions")=="storm" else 0.)
	night._hud.chapter_mode(true)
	for item in [night._hud._switch,night._hud._reload,night._hud._ammo,night._hud._enemy]:
		item.hide()
	advance(night,0.0)

func advance(night, delta: float) -> void:
	if not active: return
	var state = night.round
	if state.remaining <= 4.0 or state.phase != "build" or left <= 0:
		active = false
		night.action.clear()
		night.posts.show_markers()
		night._player.reach.reset()
		if supplies: supplies.stop(night._player)
		night._player.set_field_kit("")
		night._player.night_weapon(true,true)
		night.repair_held = false
		night._hud.clear_guide()
		night._hud.chapter_mode(false)
		night._hud.night_controls(true)
		return
	if supplies and not supplies.loaded():
		supplies.collect(night,delta)
		if not supplies.loaded(): return
		_near = ""
		_notice_time = 0.
	var player = night._player
	var camera: Camera3D = player.view_camera()
	var hud = night._hud
	var at: Vector3 = player.global_position
	var post: String = night.posts.closest(at, 3.25)
	night.action.offer(post,night.posts.hand_position(post,at) if post != "" else Vector3.INF)
	if post != _near:
		_held = 0.0
		_near = post
	if not night.repair_held: _blocked = false
	var working: bool = night.repair_held and not _blocked and post != ""
	if working:
		if post=="river" and absf(at.z-night.posts.RIVER.z)>0.34:
			# Enter between the bracing workers, clear of both wing rails.
			player.reach.stance = night.posts.position_for(post)-Vector3.RIGHT*1.72
		if _held==0: night.get_parent()._villagers.brace(post)
		var touching: bool = player.hold_point(night.posts.hand_position(post,at),"press")
		# Count the approach as setup. The final half-second must be on the wood.
		_held = minf(HOLD if touching else HOLD-0.50,_held+delta)
	else:
		_held = 0.0
	if supplies:
		var hand: Vector3 = night.posts.hand_position(post,at) if working else at
		supplies.place(hand,post,_held/HOLD)
	_notice_time -= delta
	if _held >= HOLD:
		_held = 0.0
		_blocked = true
		night.repair_held = false
		var available := left
		_commit(night,post)
		if supplies and left<available:
			supplies.consume()
			night.action.clear()
			if left>0:
				supplies.collect(night,0.)
				return
		if left == 0:
			state.remaining = minf(state.remaining,4.0)
			advance(night,0.0)
			return
	var target: String = state.opening_side() if _fitted.is_empty() else ("river" if _fitted[0] == "gate" else "gate")
	if working: target = post
	var goal: Vector3 = night.posts.position_for(target)
	hud.situate(at,-camera.global_basis.z,goal,false,PackedVector2Array())
	hud.guide(camera,goal+Vector3.UP*1.6,post == target)
	hud.working = working
	var action := "Brace the bridge" if target=="river" else "Brace the gate"
	if post.is_empty():
		hud.context_action("")
	else:
		action = hud.hold_prompt("brace the bridge" if post=="river" else "brace the gate", _held / HOLD, "post")
	if _notice_time > 0.0 and not working:
		action = _notice
	elif not supplies and post != "" and not working and _fitted.is_empty() and state.remaining > 26.0:
		action = "Both entrances" if state._weather == "storm" else ("River first" if target == "river" else "Gate first")
	hud._condition.text = "%s  ·  %ds" % [action, ceili(state.remaining-4.0)]

func _commit(night, post: String) -> void:
	var updated := _fitted.duplicate()
	updated.append(post)
	_notice_time = 1.5
	if night.journey == "gate":
		var record := Journey.record("river")
		record["fitted"] = updated
		if Journey.remember("river",record) != OK:
			_notice = "Couldn’t save. Try again"
			return
	night._spec["fitted"] = updated
	night.get_parent()._director.encounter["fitted"] = updated
	_attach(night,post,true)
	night._cue("gate",night.posts.position_for(post)+Vector3.UP,-7)
	_notice = post.capitalize() + " braced"

func _attach(night, side: String, animate: bool) -> void:
	var row := _fitted.count(side)
	_fitted.append(side)
	left -= 1
	var state = night.round
	state.max_health[side] += STRENGTH
	state.health[side] += STRENGTH
	night.posts.maximum = state.max_health
	night.posts.sync(state.health)
	var site := Node3D.new()
	night.posts.add_child(site)
	site.name = side.capitalize() + "Brace" + str(row)
	site.global_position = night.posts.position_for(side)
	site.rotation.y = PI/2 if side == "river" else 0.0
	if not _posts.has(side): _posts[side] = []
	_posts[side].append(site)
	var winter = night._winter
	var span := 1.45 if side == "river" else 1.81
	var y := 0.83 - row * 0.49
	# Three staggered courses, bolted on the sheltered face of the barricade.
	for course in 3:
		var part := Node3D.new()
		site.add_child(part)
		var h := y + (course-1)*0.127
		part.position = Vector3(0,h,-0.30)
		var join := 0.14 if course == 1 else -0.12
		for end: float in [-span,span]:
			var length := absf(end-join)-0.014
			var log_mesh = winter._cylinder(part,Vector3((end+join)/2,0,0),0.065,0.068,length,"pale" if course == 2 else "log",10)
			log_mesh.rotation.z = PI/2.0
			winter._cylinder(part,Vector3(end,0,0),0.058,0.058,0.012,"cut",10).rotation.z = PI/2
		if animate:
			part.position += Vector3(0.0,-0.23,-0.22)
			part.rotation.z = -0.065
			var t := site.create_tween().set_parallel()
			t.tween_property(part,"position",Vector3(0,h,-0.30),0.32).set_delay(0.09*course).set_trans(Tween.TRANS_SINE)
			t.tween_property(part,"rotation:z",0.0,0.32).set_delay(0.09*course)
	for x: float in [-span*0.80,0.0,span*0.80]:
		winter._box(site,Vector3(x,y,-0.375),Vector3(0.078,0.446,0.044),"iron")
		for dy: float in [-0.135,0.135]:
			winter._sphere(site,Vector3(x,y+dy,-0.4),Vector3(0.044,0.044,0.026),"cut")

func impact(side: String, health: int, maximum: int) -> void:
	if not _posts.has(side): return
	var rows: Array = _posts[side]
	for i in rows.size():
		var site: Node3D = rows[i]
		var lost := maximum - health
		if lost < STRENGTH*(rows.size()-i):
			if site.has_meta("fall"):
				site.get_meta("fall").kill()
				site.remove_meta("fall")
				site.position = site.get_meta("anchor")
				site.rotation.x = 0
				site.show()
			continue
		if site.has_meta("fall"): continue
		site.set_meta("anchor",site.position)
		var t := site.create_tween().set_parallel()
		site.set_meta("fall",t)
		var target := site.position - site.basis.z * (0.46+0.18*i) - Vector3.UP*(0.74-i*0.45)
		t.tween_property(site,"position",target,0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(site,"rotation:x",-1.35,0.44)
		t.chain().tween_callback(site.hide).set_delay(2.0)
