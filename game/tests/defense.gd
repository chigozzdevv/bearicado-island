extends SceneTree
const Raid := preload("res://raids/director.gd")
var failures := 0

func check(ok: bool,message: String) -> void:
	if ok:
		print("PASS ",message)
	else:
		failures += 1
		printerr("FAILED ", message)

func new_raid(mode := "training", plan := {}) -> Raid:
	var d := Raid.new()
	var spec := {"mode":mode,"encounter":"gate_and_river"}
	if not plan.is_empty():
		spec.plan = plan
	d.configure(spec)
	return d

func reach(d: Raid, phase: String, wave: int) -> void:
	for i in 40:
		if d.phase == phase and d.wave == wave:
			return
		if d.phase == "complete":
			break
		d.update(d.time_left())
	check(false,"Reached required phase " + phase)

func _initialize() -> void:
	var d := new_raid()
	check(not d.strike(false) and not d.activate_power(),"No damage before play or power from an empty meter")
	d.start()
	reach(d,"approach",0)
	d.engage()
	check(d.phase == "duel","Visible approaching bear takes the duel")
	d.hurt_player()
	check(d.player_health == 76 and d.integrity == 100,"Player injury is independent of village integrity")
	for i in 3:
		d.strike(false)
	check(d.bear_health == 0 and d.phase == "fallen" and not d.strike(false) and d.defeated == 1,"One defeat per bear")
	reach(d,"approach",1)
	check(d.bear_health == 112 and d.activate_power(),"Next animal starts fresh and the earned meter activates")
	d.strike(true)
	check(d.bear_health == 56 and d.power == 0,"Powered hit consumes HP without replenishing charge")
	d.strike(true)
	reach(d,"waiting",2)
	check(d.collect_resupply() and d.player_health == 100 and not d.collect_resupply(),"One dressing caps HP at full")
	reach(d,"approach",2)
	check(d.target_post == "river","Undamaged approaches draw last bear away from the staffed gate")
	d.update(3.2)
	check(d.power_left == 0,"Power expires after eight seconds of actual raid time")
	for i in 4:
		d.strike(false)
	d.update(4)
	check(d.phase == "complete" and d.integrity == 100 and d.defeated == 3,"Three sword victories defend the island")
	d.free()
	d = new_raid()
	d.start()
	reach(d,"approach",0)
	for i in 5: d.hurt_player()
	check(d.phase == "complete" and d.player_health == 0 and d.integrity == 100,"A defender can fall while the village stands")
	d.free()
	d = new_raid()
	d.start()
	reach(d,"windup",0)
	d.interact("gate")
	reach(d,"retreat",0)
	check(d.last_damage == 0 and d.braces == 1,"A timed brace works even without a sword kill")
	reach(d,"approach",2)
	check(d.target_post == "river" and d.bear_intent == "Pressing the breach","Last practice raid changes direction after river damage")
	d.free()
	for mode: String in ["live","historical"]:
		d = new_raid(mode,{"riverCrew":1})
		check(not d.assign("gate") and d.crew_post == "river",mode + " keeps the signed crew order")
		d.start()
		reach(d,"approach",2)
		check(d.target_post == "gate",mode + " keeps its recorded route")
		d.free()
	d = new_raid()
	d.start()
	d.update(100)
	check(d.phase == "complete" and d.integrity == 0,"Unattended village can breach")
	d.free()
	quit(1 if failures else 0)
