extends SceneTree
## Verify the co-op's economy, weighted tow and delivered kit. --live fetches actual DEX quotes.
const Provisions := preload("res://story/provisions/provisions.gd")
const Quote := preload("res://story/provisions/quotes.gd")
const Depot := preload("res://story/provisions/depot.gd")
const Winter := preload("res://outpost/winter.gd")
var failed := 0
var result: Dictionary = {}

func check(ok: bool, message: String) -> void:
	if ok: print("PASS ",message)
	else:
		failed += 1
		printerr("FAIL ",message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var q := Quote.new()
	root.add_child(q)
	if "--live" in OS.get_cmdline_user_args():
		q.request_rates()
		var deadline := Time.get_ticks_msec()+9000
		while Time.get_ticks_msec() < deadline and (q.pending("Jupiter") or q.pending("Raydium")):
			await process_frame
		for provider: String in Quote.URLS:
			var value := q.amount(provider)
			check(value > 0,"%s returned a live %0.6f USDC route for 1 SOL through Godot HTTPS" % [provider,value/1e6])
		q.queue_free()
		await process_frame
		quit(failed)
		return
	var route := {"inputMint":Quote.SOL,"outputMint":Quote.USDC,"inAmount":Quote.INPUT,"outAmount":"57260470",
		"swapMode":"ExactIn","routePlan":[{"swapInfo":{}}]}
	check(Quote.parse_output("Jupiter",route) == 57260470,"Jupiter output preserves USDC precision")
	var ray := {"success":true,"data":{"swapType":"BaseIn","inputMint":Quote.SOL,"inputAmount":Quote.INPUT,"outputMint":Quote.USDC,"outputAmount":"57195270","routePlan":[{}]}}
	check(Quote.parse_output("Raydium",ray) == 57195270,"Raydium output reads its nested route")
	route.outputMint = Quote.SOL
	check(Quote.parse_output("Jupiter",route) == 0,"Reject the wrong token")
	route.outputMint=Quote.USDC
	route.inAmount="100"
	check(Quote.parse_output("Jupiter",route) == 0,"Reject a quote for a different amount")
	ray.data.routePlan = []
	check(Quote.parse_output("Raydium",ray)==0,"A provider failure cannot become an exchange rate")
	q._rates["Jupiter"] = {"received":Time.get_ticks_msec()-31000,"micros":120000000}
	check(q.amount("Jupiter")==0 and q.amount(Quote.HARBOR)==48000000,"An expired live quote stays distinct from the authored tariff")
	var snow := Winter.new()
	root.add_child(snow)
	var part := Provisions.new()
	root.add_child(part)
	var player := Node3D.new()
	root.add_child(player)
	part.completed.connect(func(payload: Dictionary): result=payload)
	await physics_frame
	part.begin()
	check(not part.interact(Vector3.ZERO),"Opening the ledger requires reaching the co-op")
	player.position=Depot.COUNTER
	part.quotes._asked_at=Time.get_ticks_msec()
	check(part.interact(player.position) and part.choices().size()==3,"Both DEXs and the offline tariff have stable positions")
	part.choose(0)
	check(part.stage=="quotes" and part.credit==0,"Disconnected DEX selection never spends phantom credit")
	part.choose(2)
	check(part.stage=="manifest" and part.provider==Quote.HARBOR,"Choosing the tariff records an explicit offline source")
	check(part.choices().size()==3,"An offline manifest has only the three island supply options")
	part.choose(0)
	check(part.stage=="hitch" and part.supplies==3 and part.depot.oil.visible,"48 USDC buys three visible oil tins")
	player.position=Depot.BAY+Vector3(0.8,0,0.4)
	part.interact(player.position)
	var start := part.depot.sled.global_position
	part.advance(1.0/60,player)
	check(part.depot.sled.global_position.distance_to(start)<0.02 and part.depot.tow.visible,"Slack towline leaves the loaded sled at rest")
	var waypoint := Depot.LANDING+Vector3(-0.60,0,1.85)
	for i in 1300:
		var delta: Vector3 = waypoint-player.position
		player.position += delta.limit_length(2.9/60.0)
		part.advance(1.0/60,player)
		if part.action(player.position) == "SET DOWN":
			break
		await physics_frame
	check(part.action(player.position)=="SET DOWN","Physically tow the weighted sled over actual island terrain to the jetty")
	part.interact(player.position)
	part.interact(player.position)
	check(result.get("tide_bonus")==24 and result.get("balance_usdc")==0 and result.get("provider")==Quote.HARBOR,"Oil delivery carries time and exact residual credit into the finale")
	part.begin()
	player.position=Depot.COUNTER
	part.quotes._asked_at=Time.get_ticks_msec()
	part.interact(player.position)
	part.quotes._rates["Raydium"]={"received":Time.get_ticks_msec(),"micros":44000000}
	part.choose(1)
	check(part.choices().size()==5 and part.choices()[3].contains("Raydium") and part.choices()[4].contains("receipt"),"A live manifest offers its official DEX and a public receipt lookup")
	part.choose(1)
	check(part.supplies==1 and part.depot.sling.visible and part.provider=="Raydium","Live route credit can buy the protective sling")
	player.position=Depot.BAY
	part.interact(player.position)
	player.position=Depot.BAY+Vector3.RIGHT*8
	part.advance(0.02,player)
	check(part.stage=="hitch" and not part.depot.tow.visible,"A dropped towline can be recovered beside the sled")
	part.begin()
	part.quotes._asked_at=Time.get_ticks_msec()
	part.interact(Depot.COUNTER)
	part.quotes._rates["Jupiter"]={"received":Time.get_ticks_msec(),"micros":7000000}
	part.choose(0)
	part.choose(1)
	check(part.stage=="manifest","Insufficient credit cannot create a free cargo sling")
	part.choose(2)
	check(part.stage=="hitch" and part.loadout=="standard","The prepaid clinic freight can sail at any quoted price")
	snow._wind.stop()
	part.depot._sound.stop()
	part.queue_free()
	snow.queue_free()
	player.queue_free()
	q.queue_free()
	var audio_deadline := Time.get_ticks_msec()+180
	while Time.get_ticks_msec()<audio_deadline:
		await process_frame
	quit(failed)
