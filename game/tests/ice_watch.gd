extends SceneTree
## Market -> ground conditions -> pack -> supply carried into the next watch.
## Uses only the memory profile. No wallet session or quote provider.
const Land := preload("res://outpost/expansion.gd")
const Winter := preload("res://outpost/winter_watch.gd")
const Profile := preload("res://outpost/profile.gd")
const Cycle := preload("res://world/island_cycle.gd")
const Round := preload("res://raids/night/round.gd")
const Deeds := preload("res://tests/deeds.gd")
const Island := preload("res://outpost/island.tscn")
var failures:=0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok:bool, label:String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	failures+=int(not ok)

func count_waves(base:Dictionary,kind:String) -> int:
	var plan:=base.duplicate(true)
	var preview:=Cycle.Ice.plan(plan,kind)
	Cycle.equip(plan,{},kind)
	var raid:=Round.new()
	raid.configure(plan,6)
	var count:=0
	for size in raid._sizes: count+=size
	return count if count==plan.expected and count==preview.count else -1

func run() -> void:
	var land:=Land.new()
	var winter:=Winter.new()
	var first:=Cycle.build(land,winter)
	var totals:={}
	for kind in ["offline","calm","frost","red","storm","thaw"]:
		totals[kind]=count_waves(first,kind)
	check(totals=={"offline":14,"calm":14,"frost":15,"red":17,"storm":19,"thaw":12},"Crossing packs "+str(totals))
	check(first.wave_sizes==[2,3,3,3,3],"Previewing weather never mutates the next run")
	var almost_full:={"wave_sizes":[7,6,6],"pressure":1,"salt":true}
	var capped:=Cycle.Ice.plan(almost_full,"storm")
	check(capped.count==22 and capped.blocked==2,"Salt can only block bears that could have crossed")
	almost_full.wave_sizes=[7,7,7]
	check(Cycle.Ice.plan(almost_full,"storm").blocked==0,"Full groups leave the reserve alone")
	check(Cycle.Ice.plan({"wave_sizes":[1,2]},"thaw").count==3,"A thaw cannot increase a small group")
	var orders:=["river","ridge","harbour","pass","pine","cove","flats","wharf"]
	check(land.restore(Deeds.profile(orders.slice(0,2))),"Set up the two starting territories")
	winter.state.night=3
	var job:=Cycle.build(land,winter)
	check(Cycle.provisions(job) == {"timber":true,"stock":true},"Open roads supply a departing crew")
	for cut in ["gate","river"]:
		var closed := job.duplicate(true)
		closed.closed = [cut]
		check(Cycle.provisions(closed)==({"stock":true} if cut=="river" else {"timber":true}),"Closing "+cut+" stops its provisions")
	var signals := Round.new()
	signals.configure({"journey":"lamps","island":true,"hunt":true,"old_red":false,"wave_sizes":[1,1,1]},6)
	for i in 3:
		signals.advance(18.0)
		check(signals.phase=="build" and signals.bears_stopped==i,"No ambush before signal "+str(i+1))
		signals.work_changed(i+1,false)
		signals.advance(1.0)
		check(signals.phase=="rush" and signals._arrived==1,"Fire draws one group")
		signals.bear_down(signals._kinds[0])
	for task in ["winch","guide"]:
		var party := Round.new()
		party.configure({"journey":task,"island":true,"hunt":true,"old_red":false,"wave_sizes":[1,1,1,1]},6)
		for index in 4:
			party.advance(23.)
			if task=="winch" and index==0:
				check(party._arrived==1,"The first pack attacks at the winch")
			else:
				check(party.phase=="build" and party.bears_stopped==index,"No pack before the next " + task + " milestone")
				party.work_changed(index if task=="winch" else index+1,false)
				party.advance(4.5)
				check(party.phase=="rush" and party._arrived==1,"A rescue under way draws the next group")
			party.bear_down(party._kinds[0])
	var gate := Round.new()
	gate.configure({"journey":"gate","island":true,"old_red":false,"wave_sizes":[1,1]},6)
	gate.advance(6.1)
	gate.bear_down(gate._kinds[0])
	check(gate.phase=="repair" and gate.remaining<=2,"An undamaged gate needs no long repair break")
	Cycle.equip(job,{},"red")
	var result:=Round.new()
	result.configure(job,6)
	result.objective_done=true
	result._end(true,"")
	check(job.get("relief","")=="harbour" and land.record_winter(winter,job,result,0)==OK,"A supply boat returned with the roads open")
	winter=Winter.new()
	check(winter.state.get("salt",false) and winter.state.night==4,"SOLdium survives a profile reload")
	check(Deeds.confirm(land,"harbour")==OK,"The wallet confirms the harbour before the next defense")
	var post:=Cycle.build(land,winter)
	var neutral:=count_waves(post,"offline")
	check(count_waves(post,"red")==neutral+1 and count_waves(post,"frost")==neutral,"A reserve keeps two red-night bears off the ice")
	check(count_waves(post,"thaw")==neutral-2 and winter.state.salt,"A thaw won't drain reserves in the yard")
	Cycle.equip(post,{},"red")
	result.configure(post,6)
	result._end(true,"")
	check(post.salt_used==2 and land.record_winter(winter,post,result,0)==OK and not Winter.new().state.salt,"A frozen defense spends the reserve once")
	check(land.record_winter(winter,post,result,0)!=OK,"Retrying the same dawn cannot double spend")
	var matrix:=0
	land.restore(Deeds.profile(orders))
	for year in [1,2,6,8]:
		winter.state.season=year
		for n in range(1,15):
			winter.state.night=n
			var spec:=Cycle.build(land,winter)
			for mode in ["frost","red","storm","thaw","offline"]:
				if count_waves(spec,mode)>0: matrix+=1
	check(matrix==280,"All 280 seasonal forecasts match their playable groups")
	await interference()
	quit(1 if failures else 0)

func interference() -> void:
	Profile.data().clear()
	var app:=Island.instantiate()
	root.add_child(app)
	while app._menu.page=="loading": await process_frame
	var game=app._village
	game._expansion.quote={"price":47,"high":50,"low":46,"at":int(Time.get_unix_time_from_system())}
	app._watch("play")
	var prep=game.preparation
	var forecast:=int(prep._outlook.count)
	prep.remaining=.002
	for frame in 138: await physics_frame
	var night=game._night
	check(night._spec.expected==forecast and night.round._weather=="red","Bell locks the exact displayed forecast")
	game._expansion.quote={"price":50,"high":50,"low":46,"at":int(Time.get_unix_time_from_system())}
	prep.poll(.6)
	check(night.round._weather=="red" and "Next watch" in game._hud._change.text,"A mid-fight recovery does not rewrite the attack")
	for frame in 540:
		if not night.departure.travelling: break
		var stick: Vector3 = game._player._head.global_basis.inverse() * (night.departure.goal-game._player.position)
		game._player.touch_input = Vector2(stick.x,stick.z).limit_length()
		await physics_frame
	game._player.touch_input = Vector2.ZERO
	check(not night.departure.travelling and night.round.rescue_time>49.5,"Reaching the bank starts the rescue clock")
	for frame in 240:
		if night.pack.alive()>0: break
		await physics_frame
	var raider
	for bear in night.pack.bears:
		if bear.hp>0 and bear.ice_run: raider=bear
	check(raider!=null,"A freeze opens a real shortcut onto the convoy path")
	if raider:
		var actor=night.convoy.runner
		var initial: Vector3 = game._player.global_position
		var previous_state: String = raider.state
		var previous_target: String = raider.target
		game._player.global_position = actor.global_position+Vector3(0,0,-6.)
		raider.target = "player"
		night.repair_held = true
		for i in 12:
			raider.state = "warn" if i%2==0 else "rest"
			raider.global_position = game._player.global_position+Vector3(0,0,1.21)
			night.danger.update(night,1./60.)
		check(night.repair_held and not night.danger.interrupted,"A close feint cannot cancel the job or steal the objective")
		game._player.global_position = initial
		raider.state = previous_state
		raider.target = previous_target
		raider.global_position=actor.global_position+Vector3(0,0,-1.85)
		night.repair_held=true
		night.danger.update(night,1.0/60.0)
		night._show()
		check(night.convoy.endangered and not night.repair_held and game._hud._condition.text=="Protect Mara","The runner takes cover, the task stops and one prompt identifies the threat")
		check(game._hud._radar.goal.is_equal_approx(Vector2(actor.global_position.x,actor.global_position.z)),"Mara’s alert and the single marker agree")
		for frame in 11: actor.advance_pull(1.0/60.0,0,0,0)
		check(actor.alarm.bend>.15 and actor.alarm.focus>.4,"The hauling rig leans and tracks the runner")
		night.round.sled_health=18
		night._show()
		check("Protect Mara" in game._hud._condition.text and "Sled 18%" in game._hud._condition.text and game._hud._condition.get_theme_color("font_color")==game._hud.THREAT,"A wounded sled remains visible during an interruption")
		raider.route.clear()
		raider.state="approach"
		night.pack._consider_at = 0
		night.pack._read_pack(game._player)
		check(night.pack._chaser==raider.id,"An exposed escort draws a nearby bear")
		night.pack._impact(raider,1,game._player.global_position,raider.global_position)
		night.pack._read_pack(game._player)
		check(night.pack._chaser!=raider.id and raider.provoked_until>night.pack._time,"A hit pulls attention away from the escort")
		raider.provoked_until=0
		night.pack._consider_at=0
		night.pack._read_pack(game._player)
		night.pack._approach(raider,0.016,game._player,{})
		check(raider.target=="person" and raider.victim==actor and raider.state=="warn","A bear winds up against the actual escort")
		var away: Vector3 = game._player.global_position
		game._player.global_position=actor.global_position+Vector3.FORWARD*0.9
		night.pack._consider_at=0
		night.pack._read_pack(game._player)
		check(night.pack._chaser==raider.id and raider.victim==actor,"A committed lunge keeps its original target")
		var health: int = night.round.player_health
		night.repair_held = true
		night.action.busy = true
		night.pack._contact(raider,game._player,{})
		check(not night.repair_held and not night.action.busy,"Impact breaks contact and leaves the next tap free")
		check(night.round.player_health<health and night.round.escort_health==100,"Stepping into the path takes the hit for Mara")
		night._indicator(Vector3.RIGHT)
		check(is_equal_approx(game._hud._aim.damage_angle,-PI/2),"An intercepted hit shows the side it came from")
		night._indicator(Vector3.FORWARD)
		check(is_zero_approx(game._hud._aim.damage_angle),"Turning toward the attacker keeps the impact in world space")
		game._player.global_position=away
		night.pack._contact(raider,game._player,{})
		var injured: int = night.round.escort_health
		night.pack._contact(raider,game._player,{})
		night.danger.update(night,0.016)
		night._show()
		check(injured<100 and injured==night.round.escort_health and "%d%%"%injured in game._hud._condition.text,"Mara takes visible damage with protection against simultaneous hits")
		raider.reset()
		night.danger.update(night,1.0/60.0)
		night._show()
		check(not night.convoy.endangered and not actor.alarm.close and "Mara" in game._hud._condition.text,"The next task returns once the threat is gone")
		night.round.hurt_escort("Mara",100)
		check(night.round.loss_reason=="escort" and not night.round.held and night.round.escort_name=="Mara","Losing the escort fails the section even with the sled intact")
	app.queue_free()
	await process_frame
