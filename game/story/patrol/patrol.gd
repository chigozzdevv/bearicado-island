extends "res://story/pilot/pilot.gd"
## An independent relief shift over the recovered pilot channel.
const Aid := preload("res://story/patrol/relief.gd")
const RACK := Vector3(-22.65,-.08,24.05)
const KELP := Vector3(-79,SEA,59.4)
const DEEP := Vector3(-75,SEA,54.4)
const WATCH := Vector3(-135.3,SEA,156.9)
const NETTER := Vector3(-146,SEA,137)
const HANDOVER := Vector3(-22.2,-.08,24.4)
const CALLS := [
	["Edda's dressing chest","the ferry infirmary","The last box got soaked in the storm. Keep this one off the water."],
	["the clinic's warmth packs","the chapel clinic","The clinic lamp is working again. Our last pack went out with the night ferry."],
	["the islander's medicine tins","the northern surgery","I promised the morning boat her tins. The ice took our steps in the night."]]
var serial:=0
var first:=""
var target:=""
var served:Array[String]=[]
var aid:=Aid.new()
var loadout:=0
var tide_cost:=0
var patients:=0
var hook:=Vector2.ZERO # x across from launch to jetty; y upwards from waterline
var _rail_speed:=Vector2.ZERO
var _sway:=0.0
var _sway_speed:=0.0
var _mistakes:=0
var _tow_velocity:=Vector2.ZERO
var _tide_offset:=Vector3.ZERO
var _arrival:=0.0
var _aboard_at:=Vector3.ZERO
var _priority_waits:=false
var _history:Dictionary

func _ready() -> void:
	super._ready()
	add_child(aid)

func configure(history:Dictionary) -> void:
	_history=history.duplicate(true)
	serial=maxi(0,int(history.get("serial",int(history.get("dispatch",1))-1)))
	loadout=posmod(serial,CALLS.size())

func begin() -> void:
	inlet.boat.global_position=BERTH
	for index in 2: inlet.mark_lit(index)
	_heading=_bearing(DEPART,KELP)
	inlet.boat.rotation.y=_heading
	stage="rack"
	aid.prepare(RACK,KELP,DEEP,WATCH,NETTER+Vector3(-3.2*loadout,0,-2.0*loadout),loadout)
	var heard:bool=_history.get("hearing",{}).get("public",false)
	transmission.emit("EDDA","I heard the eight names at the hall. One of them is out here again. There's a dry chest on your jetty." if heard else str(CALLS[loadout][2]))

func coast_target() -> Vector3:
	if target=="kelp": return DEEP if first=="watch" and not served.is_empty() else KELP
	return aid.netter.position

func destination() -> Vector3:
	match stage:
		"rack","priority":return RACK
		"carry","pier":return PIER
		"castoff","outbound","sling":return coast_target()
		"tow":return WATCH
		"transfer":return inlet.deck.to_global(Vector3(.14,.66,1.40))
		"home","docking":return HOME
		"handover":return HANDOVER
	return HANDOVER

func chart_marks() -> PackedVector2Array:
	var marks:=PackedVector2Array([Vector2(HOME.x,HOME.z)])
	if not served.has("kelp"):
		var kelp:=DEEP if first=="watch" and not served.is_empty() else KELP
		marks.append(Vector2(kelp.x,kelp.z))
	if not served.has("watch"):
		marks.append(Vector2(WATCH.x,WATCH.z) if stage=="tow" else Vector2(aid.netter.position.x,aid.netter.position.z))
	return marks

func objective() -> String:
	match stage:
		"rack": return "Take the relief dispatch"
		"priority": return "Answer one call first"
		"carry": return "Carry the chest out to the launch"
		"pier": return "Take the relief helm"
		"castoff": return "Cast off the relief launch"
		"outbound": return ("Find Edda at the tide steps" if coast_target()==DEEP else "Deliver medicine to Kelp House") if target=="kelp" else "Find Nils’s drifting netter"
		"sling": return "Land the chest on Edda’s rollers"
		"tow": return "Tow the netter to Outer Watch"
		"transfer": return "Bring Nils across the gangway"
		"home": return "Take Nils to the village infirmary"
		"docking": return "Come alongside the infirmary berth"
		"handover": return "Meet Edda’s sister on the jetty"
	return "Patrol complete"

func status() -> String:
	if stage=="sling":
		if hook.y<.32 and hook.x>.89: return "Chest at rollers  ·  Unhook"
		if OS.has_feature("mobile"): return "Stick sideways to trolley    ↑ raise    ↓ lower"
		return "A/D trolley   ·   W raise   ·   S lower"
	if stage=="transfer": return "Stick down  ·  haul Nils across" if OS.has_feature("mobile") else "Hold S  ·  haul Nils across"
	if stage=="tow":
		return "Tow line %d m   ·   ease through the turn" % roundi(aid.netter.position.distance_to(inlet.boat.position))
	if not _aboard: return "%s  ·  Dispatch %02d" % [CALLS[loadout][0],serial+1]
	if stage=="outbound" and not served.is_empty():
		return "Falling tide  ·  use the low steps" if target=="kelp" else "Ebb has set her down-channel"
	return "%.1f kn  ·  %s"%[_velocity.length()*1.94,"Patient aboard" if patients>0 else "Relief launch"]

func choices() -> PackedStringArray:
	if stage!="priority": return PackedStringArray()
	return PackedStringArray(["Kelp House · deliver Edda’s medicine","Outer Watch · reach Nils’s netter"])

func choose(index:int) -> void:
	if stage!="priority" or index not in [0,1]: return
	first="kelp" if index==0 else "watch"
	target=first
	stage="carry"
	transmission.emit("RUNA","I'll hold Nils on the radio. By the time you get here, the ebb will have him below the light." if index==0 else "Edda's upper steps will dry. She'll carry her lamp down to the low landing.")
	aid.carried.show()

func action(at:Vector3) -> String:
	match stage:
		"rack": return "OPEN DISPATCH" if at.distance_to(RACK)<2.55 else ""
		"carry": return "SECURE CHEST" if at.distance_to(PIER)<2.25 else ""
		"pier": return "TAKE HELM" if at.distance_to(PIER)<3.15 else ""
		"outbound":
			if inlet.boat.position.distance_to(coast_target())>8.7 or _velocity.length()>2.45:return ""
			return "FIX SLING" if target=="kelp" else "TAKE TOW"
		"sling": return "UNHOOK" if hook.x>.89 and hook.y<.32 and absf(_sway)<.16 else ""
		"tow": return "MAKE FAST" if aid.netter.position.distance_to(WATCH)<12 and inlet.boat.position.distance_to(WATCH)<10.6 and _velocity.length()<2.8 else ""
		"home": return "MOOR" if inlet.boat.position.distance_to(HOME)<10.5 and _velocity.length()<2.7 else ""
		"handover": return "HAND OVER NILS" if at.distance_to(HANDOVER)<2.65 else ""
	return ""

func interact(at:Vector3) -> bool:
	var use:=action(at)
	match use:
		"OPEN DISPATCH":
			stage="priority"
			aid.rack_load.hide()
			transmission.emit("NILS","The net’s in my rudder. My leg won't take my weight. I can still catch a line.")
		"SECURE CHEST":
			aid.carried.hide()
			aid.deck_crate.reparent(inlet.deck,false)
			aid.deck_crate.position=Vector3(.55,.96,-1.14)
			aid.deck_crate.show()
			stage="pier"
		"TAKE HELM":
			_heading=_bearing(DEPART,coast_target())
			inlet.boat.rotation.y=_heading
			return super.interact(at)
		"FIX SLING":
			stage="sling"
			_velocity=Vector2.ZERO
			_thrust=0
			hook=Vector2(0,.18)
			_rail_speed=Vector2.ZERO
			_sway=0
			_sway_speed=0
			aid.start_sling(inlet.deck.to_global(aid.deck_crate.position),coast_target())
			aid.deck_crate.hide()
			_face_station(coast_target())
			transmission.emit("EDDA","Lift clear of the rail. Run it across, then lower it onto my yellow rollers.")
		"UNHOOK":
			aid.finish_sling()
			transmission.emit("EDDA","Dry all the way through. My sister’s at the west pier. She'll meet you there.")
			_finish_stop("kelp")
		"TAKE TOW":
			stage="tow"
			_tow_velocity=Vector2.ZERO
			aid.tether.show()
			transmission.emit("NILS","The engine's gone. Put my bow to the light. I can cross at the keeper's landing.")
		"MAKE FAST":
			stage="transfer"
			_velocity=Vector2.ZERO
			_thrust=0
			_arrival=0
			_aboard_at=aid.person_nils.global_position
			aid.tether.hide()
			_face_station(_aboard_at)
			aid.gangway.show()
			transmission.emit("NILS","That eighth name in Iven's book was mine. I remember his mittens round my wrists.")
		"MOOR":
			stage="landing"
			_line_origin=inlet.boat.position
			_docking_time=0
			_velocity=Vector2.ZERO
		"HAND OVER NILS":
			stage="done"
			aid.finish_patient()
			transmission.emit("ADA","There you are, Nils. I've kept the kettle on.")
			completed.emit({"serial":serial,"first":first,"patient":"Nils","patients":patients,"deliveries":2,"groundings":_groundings,"tide_cost":tide_cost,"sling_recoveries":_mistakes,"ending":"A light in both windows" if first=="kelp" else "Through the low water"})
		_: return false
	return true

func _face_station(at:Vector3) -> void:
	var eye:Vector3=_player.view_camera().global_position
	var dir:=at+Vector3.UP*.65-eye
	_player.set_view(atan2(-dir.x,-dir.z),asin(clampf(dir.normalized().y,-.58,.45)),true)

func _finish_stop(id:String) -> void:
	served.append(id)
	if served.size()==2:
		stage="home"
		target=""
		aid.gangway.hide()
		transmission.emit("ADA","I'm on the west jetty. Bring him back to me.")
	else:
		tide_cost=1+loadout
		target="watch" if id=="kelp" else "kelp"
		stage="outbound"
		_tide_offset=Vector3(-6-loadout*1.5,0,-5.8-loadout*1.1) if target=="watch" else Vector3.ZERO
		aid.lower_station(target=="kelp")
		if target=="watch":
			transmission.emit("NILS","I've lost sight of the keeper's steps. My orange lamp is still going.")
		else:
			transmission.emit("EDDA","The upper steps are dry. I'll hang a lamp on the low jetty for you.")
	_player.set_view(_heading,-.10,true)

func _sling(delta:float) -> void:
	var stick:=_helm()
	var old:=_rail_speed
	_rail_speed=_rail_speed.move_toward(Vector2(stick.x*.42,-stick.y*.60),delta*.85)
	var previous:=hook
	hook=(hook+_rail_speed*delta).clamp(Vector2.ZERO,Vector2.ONE)
	_sway_speed+=(-_sway*9.3-_sway_speed*2.25-(_rail_speed.x-old.x)*4.4/maxf(.001,delta))*delta
	_sway+=_sway_speed*delta
	# The cradle cannot pass through the gunwale. Raise the cargo first.
	if hook.x>.17 and hook.x<.78 and hook.y<.59:
		hook.x=previous.x
		hook.y=maxf(hook.y, .59 if previous.x>.18 and previous.x<.77 else 0.0)
		_rail_speed.x=0
		if not _priority_waits:
			_priority_waits=true
			_mistakes+=1
			transmission.emit("EDDA","The chest is against your rail. Give the lift more height.")
	aid.move_sling(hook,_sway)

func _tow(delta:float) -> void:
	var stern:Vector3=inlet.boat.to_global(Vector3(0,.2,2.05))
	var line:=Vector2(stern.x-aid.netter.position.x,stern.z-aid.netter.position.z)
	var unit:=line.normalized()
	var tension:=clampf((line.length()-5.0)*2.3,0,9)
	_velocity-=unit*tension*delta*.19
	_tow_velocity+= (unit*tension-_tow_velocity*.78)*delta
	var movement:=Vector3(_tow_velocity.x,0,_tow_velocity.y)*delta
	var collision:KinematicCollision3D=aid.netter.move_and_collide(movement)
	if collision:
		var n:=collision.get_normal()
		var clipped:=Vector3(_tow_velocity.x,0,_tow_velocity.y).slide(n)
		_tow_velocity=Vector2(clipped.x,clipped.z)*.65
	aid.netter.position.y=SEA
	if _tow_velocity.length()>.3:
		aid.netter.rotation.y=lerp_angle(aid.netter.rotation.y,atan2(-_tow_velocity.x,-_tow_velocity.y),delta*.95)
	aid.draw_rope(stern,aid.netter.to_global(Vector3(0,.87,-1.38)))

func advance(delta:float,player:Node3D) -> void:
	_player=player
	if stage=="carry":
		aid.carried.global_transform=player.view_camera().global_transform*Transform3D(Basis.IDENTITY,Vector3(.26,-.45,-.85))
	if stage=="castoff":
		super.advance(delta,player)
		if stage=="first": stage="outbound"
		return
	_time+=delta
	inlet.deck.rotation.x=sin(_time*1.21)*.016
	inlet.deck.rotation.z=sin(_time*1.05)*.027+_rudder*_velocity.length()*.008
	aid.bob(_time)
	match stage:
		"outbound","tow","home":
			if stage=="outbound" and target=="watch" and _tide_offset.length_squared()>.01:
				var step:=_tide_offset.limit_length(delta*.48)
				aid.netter.position+=step
				_tide_offset-=step
			var current:=Vector2(-.08,.11)*(1+loadout)
			if not served.is_empty(): current*=2.7
			_velocity+=current*delta
			if stage=="tow":_tow(delta)
			_drive(_helm(),delta)
		"sling":
			_sling(delta)
			_sync_eye(0)
		"transfer":
			# Pay in the gangway line using the back stroke. Nils follows the board at walking pace.
			var haul:=maxf(0,_helm().y)
			_arrival=clampf(_arrival+haul*delta*.31,0,1)
			var seat:Vector3=inlet.deck.to_global(Vector3(.19,.62,1.52))
			aid.walk_board(_aboard_at,seat,_arrival,haul)
			if _arrival>=1:
				patients=1
				aid.board_patient(inlet.deck)
				_finish_stop("watch")
			_sync_eye(0)
		"landing":
			_docking_time=clampf(_docking_time+delta*.27,0,1)
			inlet.boat.position=_line_origin.lerp(BERTH,smoothstep(0,1,_docking_time))
			_sync_eye(0)
			if _docking_time>=1:
				_disembark()
				stage="handover"
				aid.unload_patient(HANDOVER)
				transmission.emit("ADA","The old watch hauled my brother off the ice. You've brought him back a second time.")

func retire() -> void:
	_disembark()
	stage="done"
