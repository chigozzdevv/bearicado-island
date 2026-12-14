extends RefCounted
## Only immediate danger can interrupt work. Navigation keeps its destination.
var source
var warning := ""
var interrupted := false
var interruptions := 0
var _actor
var _name := ""

func update(night,_delta:float) -> void:
	var before := interrupted
	var prior=source
	source=null
	interrupted=false
	warning=""
	var field=night.field
	var convoy=night.convoy
	if not field and not convoy:
		for bear in night.pack.bears:
			if bear.hp <= 0 or bear.target != "person" or bear.state not in ["warn", "lunge", "rest"]: continue
			if not is_instance_valid(bear.victim): continue
			var id: String = bear.victim.identity
			if night.round.roster.get(id,2) == 2: continue
			source = bear
			warning = "Protect " + id
			if id in night.round.wounded: warning += " · Wounded"
			if bear.state != "rest": break
		return
	var feet:Vector3=night._player.global_position
	var protects := Vector3.INF
	var job := Vector3.INF
	var previous=_actor
	_actor=null
	if convoy:
		if not night.round.delivered:
			_actor=convoy.runner
			_name="Mara"
			protects=_actor.global_position
			job=convoy.sled.global_position
	elif night.journey=="winch" and not night.round.objective_done:
		_actor=field.cargo.iven
		_name="Iven"
		protects=_actor.global_position
	elif (night.journey=="guide" or (night.journey=="lamps" and field.stage==field.LIGHTS.size())) and not night.round.objective_done:
		_actor=field.tova
		_name="Tova"
		protects=_actor.global_position
	elif night.district=="harbour" and night.pack.worksite and field.stage in [5,6,7]:
		_actor=field.runner.person
		_name=_actor.identity
		protects=_actor.global_position
	elif night.district=="harbour" and not night.pack.worksite and not night.round.objective_done:
		_actor=field._worker
		_name=_actor.identity
		protects=_actor.global_position
	if previous and previous!=_actor: previous.watch_pack(Vector3.INF,false)
	if field and not night.round.objective_done:
		job=field.objective
	var pinned := false
	var closest := INF
	var raider
	var urgency:=0
	var facing := Vector3.INF
	for bear in night.pack.bears:
		if bear.hp<=0: continue
		var at:Vector3=bear.global_position
		var attacking:bool=bear.state in ["warn","lunge","brace","drive"]
		# Keep the more vulnerable cargo marked through recovery. A second
		# bear at the bridge must not pull the marker away every other second.
		var regrouping:bool=prior==bear and (bear.state=="rest" or (bear.state=="approach" and bear.committed.distance_squared_to(at)<8))
		if attacking or regrouping:
			var rank:=0
			match bear.target:
				"person":
					if _actor and bear.victim == _actor: rank=3
				"post":
					if night.round.health.river>0: rank=1
				"cargo","sled":
					if not night.round.delivered: rank=2
			if rank>urgency or (rank>0 and rank==urgency and prior==bear):
				urgency=rank
				raider=bear
		if _actor and protects.distance_squared_to(at)<65 and (not facing.is_finite() or at.distance_squared_to(protects)<facing.distance_squared_to(protects)):
			facing=at
		if bear.state not in ["approach","warn","lunge","drive","brace"]: continue
		var guarding := protects.distance_squared_to(at)<8.4
		var face_to_face := feet.distance_squared_to(at)<9 and (attacking or at.distance_squared_to(job)<8)
		if convoy and night.round.delivered and not night.repair_held: face_to_face=false
		if not guarding and not face_to_face: continue
		var point := protects if guarding else feet
		if not night.pack._visible_line(at+Vector3.UP*0.94, point+Vector3.UP*1.16,"",_actor if guarding else null): continue
		if guarding and not pinned:
			pinned = true
			closest = INF
		if pinned and not guarding: continue
		var dist := at.distance_squared_to(point)
		if dist>=closest: continue
		closest=dist
		source=bear
		warning="Protect "+_name if guarding else "Drive back the bear"
	if source:
		interrupted=true
		if not before: interruptions+=1
	elif raider:
		source=raider
		match raider.target:
			"person": warning="Protect "+_name
			"post": warning="Protect the bridge"
			"sled": warning="Protect the sled"
			"cargo": warning="Protect the "+field.cargo_name
	if _actor and warning == "Protect "+_name and night.round.escort_health < 100:
		warning += " · %d%%" % night.round.escort_health
	if _actor:
		night.pack.escort=_actor
		_actor.watch_pack(facing,pinned)
	else: night.pack.escort=null
	if convoy: convoy.endangered=pinned
	elif night.district=="harbour" or (field and not night.pack.worksite and night.district!="pass"):
		field.endangered=pinned
	if interrupted and not before:
		night.release_work()

func draw(night,camera:Camera3D) -> void:
	if not is_instance_valid(source) or source.hp<=0 or warning.is_empty(): return
	var hud=night._hud
	if interrupted:
		var working: bool = hud._action.visible
		hud.context_action("")
		if not working and warning=="Drive back the bear": return
	elif hud._action.visible or (hud._waypoint.visible and source.target != "person"): return
	if interrupted and _actor and warning.begins_with("Protect "+_name):
		var at: Vector3 = _actor.global_position + Vector3.UP * 2.15
		var close := camera.global_position.distance_squared_to(at)<10.0 and camera.is_position_in_frustum(at)
		hud.guide(camera,at,close)
	# Preserve cargo and bridge condition when the threat points at the same job.
	if not hud._condition.text.begins_with(warning+" "):
		hud._condition.text=warning
	hud._condition.add_theme_color_override("font_color",hud.GOLD)
