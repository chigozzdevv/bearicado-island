extends SceneTree
## Headless integration with the two real barricades and the same village/entry positions as a night.
const Pack:=preload("res://raids/night/pack/pack.gd")
const Posts:=preload("res://raids/night/posts.gd")
const Winter:=preload("res://outpost/winter.gd")
const STEP:=1./60.
const STARTS:={"gate":Vector3(0,.06,25),"river":Vector3(25.2,.09,2.03)}
const STORE:=Vector3(4,.04,4.4)
var pack:=Pack.new()
var posts:=Posts.new()
var player:=Node3D.new()
var failures:=0
var tick:=0
var first_warning:=-1
var first_contact:=-1
var hits:={"gate":0,"river":0,"storehouse":0}
var crew:={}
var elapsed:=PackedFloat32Array()
var player_hits:=0
var kills:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)

func _mark_warning(_at:Vector3) -> void:
	if first_warning<0:first_warning=tick

func _mark_contact(post:String,amount:int) -> void:
	if first_contact<0:first_contact=tick
	hits[post]+=amount

func simulate(frames:int,opened:Dictionary) -> void:
	for frame in frames:
		await physics_frame
		tick+=1
		var before:=Time.get_ticks_usec()
		pack.advance(STEP,player,opened)
		elapsed.append((Time.get_ticks_usec()-before)*.001)

func connected_entries() -> void:
	var trail := Pack.Paths.new(Vector3.ZERO)
	trail._checked = trail.WIDTH*trail.WIDTH
	var pocket := Vector2i(12,-5)
	var at := trail._point(pocket)
	for x in range(-1,2):
		for z in range(-1,2):
			if x!=0 or z!=0: trail._grid.set_point_solid(pocket+Vector2i(x,z),true)
	var entry := trail.spawn(at,Vector3.ZERO)
	var route := trail._grid.get_id_path(trail._cell(entry),Vector2i.ZERO)
	check(route.size()>5 and entry.distance_to(at)<2.33,"A clear pocket behind the mine cannot strand the last bear")
	var open := Vector3(-3.59,.05,1.43)
	check(trail.spawn(open,Vector3.ZERO)==open,"Accessible lanes keep their original approach")

func pack_reserve() -> void:
	var pool := Node3D.new()
	root.add_child(pool)
	var first := Pack.new()
	root.add_child(first)
	first.use_pool(pool)
	first.prepare([2,3,3],1)
	for i in 12: first._process(.15)
	check(pool.get_child_count()==8 and not first.is_processing(),"Territory pressure warms the extra bears before the first attack")
	first.prepare([3,5,4],1)
	for i in 4: first._process(.15)
	check(pool.get_child_count()==10 and not first.is_processing(),"A stronger SOL warning restarts preparation within the pool limit")
	first.spawn_wave(["gate","gate"],["cub","grizzly"])
	var original := first.bears[0]
	check(original.visible and original.collision_mask!=0, "A reserved bear joins the world when deployed")
	first.release_pool()
	check(not original.visible and original.collision_mask==0 and original.collision_layer==0,"Inactive bears leave the physics simulation")
	var second := Pack.new()
	root.add_child(second)
	second.use_pool(pool)
	second.spawn_wave(["river"],["grizzly"])
	check(second.bears[0]==original and original.kind=="grizzly" and original.hp==100 and original.post=="river","The next crossing reuses a rig with fresh combat state")
	check(original.landed.get_connections().size()==1 and original.landed.is_connected(second.landed.emit),"Landing sounds go only to the current encounter")
	second.release_pool()
	first.free()
	second.free()
	pool.free()

func run() -> void:
	connected_entries()
	var island:=Winter.new()
	root.add_child(island)
	await physics_frame
	pack_reserve()
	root.add_child(player)
	root.add_child(posts)
	root.add_child(pack)
	posts.configure(island)
	posts.show_markers()
	check(not posts._bar.gate.visible and not posts._bar.river.visible,"undamaged entrances keep the view clear")
	posts.sync({"gate":72,"river":100})
	check(posts._bar.gate.visible and not posts._bar.river.visible, "only the damaged entrance carries a meter")
	var eye := Camera3D.new()
	root.add_child(eye)
	var above: Vector3 = posts._bar.gate.global_position
	eye.position = above+Vector3(0,0,-6.)
	eye.look_at(above)
	await physics_frame
	var meter := posts.meter("gate",eye)
	check(meter.is_finite() and is_equal_approx(meter.z,.72),"The visible gate reports its current fraction without creating a texture")
	var occluder := island._solid(island,above+Vector3(0,0,-2.),Vector3.ONE)
	await physics_frame
	check(not posts.meter("gate",eye).is_finite(),"The gate meter stays behind walls")
	occluder.free()
	eye.free()
	posts.sync({"gate":100,"river":100})
	check(not posts._bar.gate.visible,"finishing repairs removes the meter")
	pack.configure({"gate":Posts.GATE,"river":Posts.RIVER},STARTS,STORE)
	pack.warned.connect(_mark_warning)
	pack.struck_post.connect(_mark_contact)
	pack.injured_crew.connect(func(post:String):crew[post]=true)
	pack.damaged_player.connect(func(_amount:int):player_hits+=1)
	pack.defeated.connect(func(_id:int,_kind:String):kills+=1)
	player.position=Vector3(-6,.05,4)
	await physics_frame
	pack.spawn_wave(["gate","gate","gate","gate","river","river","river","river"],
		["old_red","cub","grizzly","cub","grizzly","cub","grizzly","cub"])
	check(pack.alive()==8 and pack.alive_at("gate")==4 and pack.alive_at("river")==4,"eight simultaneous physical actors, four on each lane")
	check(pack.bears[0].hp==400 and pack.bears[1].hp==50 and pack.bears[2].hp==100 and pack.bears[1].pace>pack.bears[2].pace,"Old Red, cub and grizzly have the required health and different pace")
	await simulate(920,{})
	var outside:=true
	for b in pack.bears:
		if b.hp <= 0:
			continue
		var outward:=posts.outward(b.post)
		if (b.position-posts.position_for(b.post)).dot(outward)<.47:
			outside=false
			print("Outside depth: ", b.post, " ", b.kind, " at ", b.position, " in ", b.state)
	check(outside and crew.is_empty() and hits.storehouse==0,"standing barricades contain both packs")
	if hits.gate<100 or hits.river<100:
		for b in pack.bears:print(b.post," ",b.slot," ",b.position," ",b.state," ",b.target," ",b.left," line ",pack._visible_line(b.position+Vector3.UP*.78,b.committed+Vector3.UP*.78,b.post))
	check(hits.gate>=100 and hits.river>=100,"both unprotected posts take sustained damage, gate=%d, river=%d" % [hits.gate,hits.river])
	check(first_warning>=0 and first_contact-first_warning>=48,"audible warning precedes physical contact by at least 0.8s")
	posts.sync({"gate":0,"river":0})
	await simulate(1100,{"gate":true,"river":true})
	check(crew.has("gate") and crew.has("river"),"bears reach each crew station after the corresponding breach")
	check(hits.storehouse>=100,"bears then reach and destroy the storehouse")
	if crew.size()!=2 or hits.storehouse<100:
		for b in pack.bears:print(b.post," ",b.slot," ",b.position," ",b.state," ",b.target," ",b.crossed)
	pack.clear()
	posts.sync({"gate":100,"river":100})
	await physics_frame
	pack.spawn_wave(["gate"],["grizzly"])
	var b:=pack.bears[0]
	b.position=Vector3(0,.02,12)
	var behind:=Vector3(0,.9,8.8)
	var exposed:=b.position+Vector3(0,1.0,2.5)
	var torso:=b.position+Vector3.UP*1.0
	check(not pack.on_target(behind,behind.direction_to(torso),45.,false) and not pack.on_target(behind,behind.direction_to(torso),3.6,true),"The reticle never lights through the intact gate")
	check(pack.on_target(exposed,exposed.direction_to(torso),2.32,true) and pack.on_target(exposed,exposed.direction_to(torso),45.,false) and b.hp==100,"A visible coat lights the reticle without touching the bear")
	check(not pack.shoot(behind,behind.direction_to(torso),50,50) and not pack.strike(behind,behind.direction_to(torso),3.6,34),"sword and rifle respect actual timber cover")
	check(pack.shoot(exposed,exposed.direction_to(torso),45,50) and b.hp==50,"exposed grizzly takes one rifle round and flinches")
	check(b.pelt._flinch==1.0 and b._blood.emitting,"contact flinch and localized particles start with the hit")
	var mark: Vector4 = b.pelt._coat.get_shader_parameter("mark")
	check(b.pelt._mark_joint>=0 and mark.w>0.0, "Coat contact follows one of the moving joints")
	check(not pack.shoot(exposed,Vector3.UP,45,50),"misses do not reduce bear health")
	var edge := b.pelt.shape.entry(b.to_local(exposed)/b.size,b.global_basis.inverse()*Vector3(0,-.09,-1).normalized()/b.size,3.)
	check(absf(edge-1.007)<.035,"The contact surface follows the back of the standing grizzly")
	check(not pack.on_target(exposed,exposed.direction_to(torso),edge-.04,true),"The reticle stays clear until the swing can reach the coat")
	check(not pack.strike(exposed,exposed.direction_to(torso),edge-.04,34) and b.hp==50,"A swing short of the coat misses")
	exposed = torso + Vector3(0, 0.19, 1.65)
	check(pack.strike(exposed,exposed.direction_to(torso),2.32,34) and b.hp==16 and b.state=="stagger","close direct blade contact deals 34 and staggers the bear")
	check(pack.strike(exposed,exposed.direction_to(torso),2.32,34) and b.hp==0 and b.state=="fallen" and kills==1,"defeat starts the physical collapse and reports exactly one kill")
	await simulate(60, {})
	check(b.visible and b.collision_layer==0 and b._stain.visible,"fallen bear settles visibly and makes the lane passable")
	pack.clear()
	pack.spawn_wave(["gate"],["cub"])
	b=pack.bears[0]
	check(b.pelt._mark_joint==-1 and b.pelt._coat.get_shader_parameter("mark")==Vector4.ZERO, "A new pack does not inherit the previous contact")
	b.position=Vector3(0,.02,16)
	player.position=Vector3(0,.02,14.1)
	await simulate(20,{})
	check(b.state=="warn" and b.pelt._coil>0.08,"a nearby bear winds up before its attack")
	player.position.x+=3
	await simulate(61,{})
	check(player_hits==0,"moving out of the committed swipe avoids damage")
	player.position=b.position-b.global_basis.z*1.4
	await simulate(190,{})
	check(player_hits>0,"standing in reach takes physical damage")
	pack.clear()
	var obstacle:=StaticBody3D.new()
	var collision:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(1.72,1.75,1.26)
	collision.shape=box
	obstacle.add_child(collision)
	root.add_child(obstacle)
	obstacle.position=Vector3(0,.84,18)
	player.position=Vector3(-6,.05,4)
	pack.spawn_wave(["gate"],["grizzly"])
	await physics_frame
	var sidestep:=0.0
	var touched_inside:=false
	for step in 630:
		await simulate(1,{})
		if absf(b.position.z-obstacle.position.z)<.62:
			sidestep=maxf(sidestep,absf(b.position.x))
			if absf(b.position.x)<.86:touched_inside=true
	check(sidestep>1.12 and not touched_inside and b.position.z<15,"a stationary obstacle makes the bear flank it and resume the approach")
	obstacle.queue_free()
	await physics_frame
	await charge_trials()
	await challenge()
	await close_contact()
	await pack_reactions()
	await bridge_footing()
	await river_paths(island)
	await ridge_detour(island)
	pack.clear()
	pack.hunt = false
	pack.spawn_wave(["gate"],["grizzly"])
	b = pack.bears[0]
	var contacts: Array[float] = []
	var landings: Array[Vector3] = []
	pack.confirmed.connect(func(_here: Vector3, fraction: float): contacts.append(fraction))
	pack.landed.connect(func(here: Vector3, _weight: float): landings.append(here))
	pack._impact(b, 50, player.position, b.position + Vector3.UP)
	pack._impact(b, 50, player.position, b.position + Vector3.UP)
	check(contacts == [0.5,0.0] and landings.is_empty(),"contact reports the fraction left and finishing blow before the fall")
	await simulate(15,{})
	check(landings.is_empty(),"fall cue waits for ground contact")
	await simulate(35,{})
	check(landings.size() == 1 and landings[0].distance_to(b.position)<1.5, "one landing cue occurs at the fallen body")
	elapsed.sort()
	print("physics/behavior time, excluding rendering, p95 %.3f ms :: p99 %.3f ms" % [elapsed[roundi((elapsed.size()-1)*.95)],elapsed[roundi((elapsed.size()-1)*.99)]])
	pack.clear()
	posts.retire()
	island._wind.stop()
	posts.queue_free()
	pack.queue_free()
	island.queue_free()
	player.queue_free()
	await process_frame
	await process_frame
	# The audio thread runs in real time even when the simulation is accelerated.
	OS.delay_msec(90)
	quit(1 if failures else 0)


func close_contact() -> void:
	pack.clear()
	pack.spawn_wave(["gate"],["old_red"])
	player.position = Vector3(0,.02,16)
	var bear := pack.bears[0]
	bear.position = player.position + Vector3.BACK*3.1
	bear.rotation.y = 0.
	pack._attack(bear,"player",player.position)
	var paw: int = bear.pelt._legs[bear.pelt.striking_paw].paw
	var rig := bear.pelt._skeleton
	var initial := player_hits
	var nearest := INF
	var eye := player.position+Vector3.UP*1.65
	for frame in 112:
		await simulate(1,{})
		nearest = minf(nearest,bear.pelt.shape.entry(bear.pelt.to_local(eye),Vector3.BACK/bear.size,4.))
		if player_hits>initial: break
	var claws := rig.to_global(rig.get_bone_global_pose(paw)*Vector3(0,-.045,-.18))
	check(player_hits==initial+1 and claws.distance_to(player.position+Vector3.UP*1.2)<.5,"Old Red's paw crosses the keeper's chest on contact")
	check(nearest>.32 and nearest<1.,"The keeper can see the attack without entering the muzzle (%.2f m)" % nearest)


func pack_reactions() -> void:
	pack.clear()
	pack.hunt = true
	player.position = Vector3(0,.02,16)
	pack.spawn_wave(["gate","gate"],["grizzly","grizzly"])
	var lead := pack.bears[0]
	var second := pack.bears[1]
	lead.position = Vector3(-.72,.02,19.5)
	second.position = Vector3(.72,.02,19.5)
	await simulate(1,{})
	check(lead.state=="warn" and second.state=="flank", "Only the lead commits to the crowded line")
	var aim := lead.committed
	await simulate(42,{})
	check(second.position.x>1.7 and lead.committed==aim, "The follower moves to an open side while the first holds its line")
	await simulate(19,{})
	check(lead.state=="lunge" and second.state=="warn", "The second approach has its own warning")
	pack._impact(lead,50,player.position,lead.position+Vector3.UP)
	check(lead.state=="lunge" and lead.committed==aim,"A late impact cannot redirect an airborne swipe")

	pack.clear()
	pack.spawn_wave(["gate"],["grizzly"])
	lead.position = Vector3(0,.02,24.5)
	await simulate(23,{})
	var start := lead.position
	var at := start + Vector3(.35,1.3,-1.2)
	pack._impact(lead,50,player.position,at)
	await simulate(8,{})
	check(lead.state=="stagger" and start.distance_to(lead.position)<.2 and lead.position.x < start.x,
		"The runner checks its stride away from the contact")
	await simulate(34,{})
	check(lead.state=="approach" and lead.position.z<start.z-.7 and lead.pelt._favour < -.35,
		"The runner gets moving again with its weight shifted")
	pack.clear()
	pack.spawn_wave(["gate"],["grizzly"])
	check(lead.pelt._favour==0 and lead.pelt._wounded==0 and lead.flank_until==0, "A fresh animal inherits no injury or flank cooldown")

	lead.position=Vector3(0,.02,20)
	pack.clear()
	pack.spawn_wave(["gate","gate"],["grizzly","grizzly"])
	lead.position=Vector3(0,.02,19.)
	second.position=Vector3(0,.02,13.)
	pack._attack(lead,"player",player.global_position)
	pack._attack(second,"player",player.global_position)
	check(lead.state=="warn" and second.state=="flank","Opposite charges leave time to react")
	pack._attack(second,"player",player.global_position)
	check(second.left-lead.left>.91,"An obstruction cannot force both animals onto the same landing")
	var sight := Camera3D.new()
	root.add_child(sight)
	sight.make_current()
	sight.global_position = player.global_position+Vector3.UP*1.6
	var front := pack._attack_warning(second)
	var rear := pack._attack_warning(lead)
	check(rear-front>.36,"An attack from behind gives the keeper time to turn")
	sight.rotate_y(PI)
	check(is_equal_approx(pack._attack_warning(lead),front),"Facing the attacker restores the usual windup")
	sight.free()
	pack._impact(lead,50,player.global_position,lead.position+Vector3.UP)
	check(lead.state=="stagger" and lead.left>=.3,"A hard early hit breaks the windup before commitment")
	pack.clear()
	pack.spawn_wave(["gate"],["grizzly"])
	lead.position=Vector3(0,.02,20)
	var lamp := Vector3(0,2.4,14)
	pack.beacon(lamp,Vector3.RIGHT)
	check(lead.state=="approach","Bears outside the beacon's sweep keep moving")
	pack.beacon(lamp,Vector3.BACK)
	check(lead.state=="stagger","A passing beam briefly breaks the first approach")
	lead.state="approach"
	pack.beacon(lamp,Vector3.BACK)
	check(lead.state=="approach","The next revolution does not trap the same bear")


func bridge_footing() -> void:
	var bear := pack.bears[0]
	for fall in [false,true]:
		pack.clear()
		bear.deploy(1,"grizzly","river",0,Vector3(24.5,.018,2.03),Vector3.LEFT,0)
		var rise := 0.0
		for i in 90:
			await physics_frame
			if bear.state=="fallen": continue
			var before := bear.position.y
			bear.travel_to(Vector3(15.6,.12,2.03),3.0,STEP)
			rise = maxf(rise,absf(before-bear.position.y))
			if fall and bear.position.x<=22.45:
				bear.hit(100,Vector3(25,1,2.03),bear.position+Vector3.UP,false)
		if not fall:
			check(rise<.032 and absf(bear.position.y-.189)<.01, "The bear climbs the bridge without popping up a step")
		else:
			var ground := bear._ground(bear.global_position)
			var patch := bear._ground(bear._stain.global_position)
			check(not ground.is_empty() and absf(bear.position.y-ground.position.y-.018)<.01,
				"The body settles on the ramp after its momentum carries it off the ice")
			check(bear._stain.visible and not patch.is_empty() and absf(bear._stain.global_position.y-patch.position.y)<.015,
				"The ground mark follows the ramp and deck height")


func ridge_detour(island: Winter) -> void:
	pack.clear()
	var bear := pack.bears[0]
	var wood := Pack.Paths.new(Vector3(-7.3,0,18.3))
	for n in 140: wood.scan(island.get_world_3d().direct_space_state)
	bear.deploy(11,"old_red","gate",0,Vector3(-8.74,.018,19.01),Vector3.RIGHT,0)
	var goal := Vector3(-5.,.04,18.)
	var anchor := bear.position
	var idle := 0.
	var longest := 0.
	for i in 240:
		await physics_frame
		var point := wood.waypoint(bear,goal,STEP)
		bear.travel_to(point,bear.pace,STEP)
		if bear.position.distance_to(goal)<1.07: break
		if bear.position.distance_squared_to(anchor)<.068:
			idle+=STEP
			longest=maxf(longest,idle)
		else:
			idle=0.
			anchor=bear.position
	check(bear.position.distance_to(goal)<1.07 and longest<1.,
		"Old Red rounds the ridge boulders without pushing into the fir (%.2fs)" % longest)

func river_paths(island: Winter) -> void:
	var cart := preload("res://raids/night/convoy.gd").new()
	root.add_child(cart)
	cart.build(island)
	cart.sled.position = cart.BANK
	pack.convoy = cart.sled
	pack.delivery_safe = true
	pack.enable_river_paths()
	var start := Vector3(19.2,0.018,4.01)
	player.position = Vector3(15.5,0.1,-4.9)
	await pursue_from(13, "cub", start)
	check(pack.paths._checked == 0, "A cub taking the open flank needs no grid survey")
	await pursue_from(14, "cub", start)
	check(pack.paths.recoveries > 0, "The opposite flank recovers at the bridge rope")
	cart._ramp()
	player.position = Vector3(15.41,.06,-4.72)
	var gap := Vector3(14.346,.018,-2.247)
	var hits_before := player_hits
	await pursue_from(19,"grizzly",gap)
	var animal := pack.bears[0]
	check(animal.position.distance_to(gap)>1.,"A grizzly goes around a gap narrower than its shoulders")
	await simulate(120,{})
	check(player_hits==hits_before+1,"The bear can reach a keeper sheltering beside the ramp")
	pack.convoy = null
	pack.delivery_safe = false
	cart.free()

	var winch := preload("res://raids/trail/rescue.gd").new()
	root.add_child(winch)
	winch.build(island)
	pack.route_name = "winch"
	pack.enable_river_paths()
	player.position = Vector3(13.3,0.07,-1.45)
	await pursue_from(9, "grizzly", Vector3(13,0.07,-20))
	check(pack.paths.recoveries > 0, "A grizzly turns around the winch when the keeper retreats")
	pack.route_name = ""
	pack.paths = null
	winch.free()


func pursue_from(id: int, kind: String, start: Vector3) -> void:
	pack.clear()
	var b := pack.bears[0]
	b.deploy(id,kind,"river",2 if kind == "cub" else 0,start,start.direction_to(player.position),0)
	b.assignment = "pursue"
	var space := pack.get_world_3d().direct_space_state
	for i in 720:
		await physics_frame
		pack.paths.scan(space)
		pack.advance(STEP,player,{})
		if b.state == "warn": break
	check(b.state == "warn" and b.target == "player", "%s %d reaches the keeper within twelve seconds" % [kind,id])


func challenge() -> void:
	pack.clear()
	pack.hunt = true
	pack.route_name = "last"
	pack.spawn_wave(["gate","gate"],["old_red","cub"])
	var boss := pack.bears[0]
	var scout := pack.bears[1]
	boss.position = Vector3(0,.02,22.)
	boss.rotation.y = 0.
	scout.position = Vector3(.35,.02,18.3)
	scout.state = "rest"
	scout.left = .86
	player.position = Vector3(0,.02,14.)
	await simulate(14,{})
	player.position.x = 1.4
	await simulate(36,{})
	check(boss.challenged and boss.pelt._rise>.9 and boss.aim.x>.1,"Old Red follows movement while rising")
	var head := boss.pelt._skeleton.get_bone_global_pose(boss.pelt._head).origin
	boss.pelt.shape.dirty = true
	var distance := boss.pelt.shape.entry(head+Vector3.LEFT*3.,Vector3.RIGHT,5.)
	check(distance>2. and distance<3.,"Contact follows the raised head")
	var raised := boss.pelt.to_global(head)
	var across := raised + Vector3.LEFT*3.0
	check(pack.on_target(across,Vector3.RIGHT,45.,false) and not pack.on_target(across+Vector3.UP*2.,Vector3.RIGHT,45.,false),"The reticle follows the head through the rise")
	await simulate(8,{})
	check_marker(across,raised)
	check(scout.state=="flank","The smaller animal gives the charge room")
	var line := boss.committed
	var before := player_hits
	# Step away from the animal that peeled off to the left.
	player.position.x = 4.2
	await simulate(142,{})
	check(boss.committed==line and player_hits==before and boss.state=="recover",
		"A late step into the open space avoids the committed run")
	check(boss.pelt._rise<.005 and boss._body.position.z<.004,"The shoulder comes down with the forepaws")
	pack.clear()
	pack.route_name = ""


func check_marker(eye: Vector3, focus: Vector3) -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = eye
	camera.look_at(focus)
	var pin := preload("res://ui/waypoint.gd").new()
	root.add_child(pin)
	var area := root.get_visible_rect().size
	var line := (focus-eye).normalized()
	pin.point_to(camera,eye+line*7.,area,null)
	pin.position = camera.unproject_position(focus)-pin.size*.5
	pin.clear_foreground(camera,pack,.1)
	check(pin.self_modulate.a==0.,"A bear in the foreground obscures the destination")
	pin.point_to(camera,eye+line,area,null)
	pin.position = camera.unproject_position(focus)-pin.size*.5
	pin.clear_foreground(camera,pack,.2)
	check(pin.self_modulate.a==1.,"A bear beyond the destination leaves the marker visible")
	pin.point_to(camera,eye-line*3.,area,null)
	pin.self_modulate.a = 0.
	pin.clear_foreground(camera,pack,.01)
	check(pin.self_modulate.a==1. and pin._edge!=Vector2.ZERO,"Turning away restores the edge cue immediately")
	pin.free()
	camera.free()


func charge_trials() -> void:
	pack.hunt = true
	var stops := []
	pack.skidded.connect(func(_at: Vector3, blocked: bool): stops.append(blocked))
	for response in ["hold","evade","obstruction"]:
		pack.clear()
		pack.spawn_wave(["gate"],["old_red"])
		var boss := pack.bears[0]
		boss.position = Vector3(0,0.04,22)
		player.position = Vector3(0,0.04,14.0)
		var before := player_hits
		var start := stops.size()
		await simulate(32,{})
		check(boss.state=="brace" and boss.position.z > 21.9, "Old Red plants before charging")
		check(boss.pelt._plant>.40 and boss.pelt._foot_load.x>.95 and boss.pelt._foot_load.y>.95,
			"Old Red lowers both shoulders with both front paws grounded")
		var line := boss.committed
		var barrier: StaticBody3D
		if response == "evade":
			player.position.x += 3.1
		if response == "obstruction":
			barrier = StaticBody3D.new()
			var collision := CollisionShape3D.new()
			var bounds := BoxShape3D.new()
			bounds.size = Vector3(3.0,3.0,0.25)
			collision.shape = bounds
			barrier.add_child(collision)
			root.add_child(barrier)
			barrier.position = Vector3(0,1.5,17)
		await simulate(110,{})
		check(boss.committed==line and stops.size()==start+1 and boss.state=="recover","One committed run ends in recovery")
		check(player_hits-before == (1 if response=="hold" else 0),"Charge resolves once for "+response)
		if barrier:
			check(boss.position.z>17 and stops.back(),"A blocked run stops at solid geometry")
			barrier.queue_free()
			await physics_frame
		elif response=="evade":
			check(boss.position.z < player.position.z and absf(boss.position.x)<0.15,"Dodging leaves the attacker beyond the player")
