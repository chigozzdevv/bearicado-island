extends SceneTree
## Run with -- --live for a read-only check of the public relay.
const Island := preload("res://outpost/island.tscn")
const Feed := preload("res://platform/sol_price.gd")
const Tick := preload("res://ui/price_tick.gd")
var failures := 0

func _initialize() -> void:
	OS.set_environment("BEARRICADE_NO_SAVE","1")
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1

func deliver(feed: Feed, price: float, stamp: int) -> void:
	var quote := {"price":price,"high":58.47,"low":56.92,"at":stamp,"source":"CoinGecko"}
	feed._receive(JSON.stringify(quote).to_utf8_buffer(),true)

func run() -> void:
	var app := Island.instantiate()
	root.add_child(app)
	while app._menu.page == "loading": await process_frame
	var game = app._village
	var feed := Feed.new()
	feed.updated.connect(func(q): game._receive_island({"quote":q}))
	if OS.get_cmdline_user_args().has("--live"):
		feed.native_snapshot = OS.get_cmdline_user_args().has("--socket-only")
		game.add_child(feed)
		await observe(app, feed)
	else:
		await replay(app, feed)
		feed.free()
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)

func replay(app, feed: Feed) -> void:
	var game = app._village
	var hud = game._hud
	var menu = app._menu
	var now := int(Time.get_unix_time_from_system())
	deliver(feed,57.82,now-120)
	check(feed._last_event < 0, "A cached startup snapshot cannot block fallback refresh")
	deliver(feed,57.83278467,now-8)
	menu.update_event(game.live_event())
	check("$57.8328" in menu._ticker.text and menu._ticker.self_modulate == Color.WHITE, "First quote sets a neutral menu baseline")
	deliver(feed,57.83059003,now-7)
	menu.update_event(game.live_event())
	check("$57.8306" in menu._ticker.text and menu._ticker.self_modulate == Tick.DOWN, "Sub-cent movement reaches the menu")
	var last: int = feed._last_event
	await process_frame
	deliver(feed,57.83059003,now-7)
	check(last == feed._last_event, "A duplicate cannot renew a stream")
	menu._continue_story()
	game.preparation.poll(0.55)
	deliver(feed,57.83225102,now-6)
	game.preparation.poll(0.016)
	check("$57.8323" in hud._market.text and hud._market.self_modulate == Tick.UP, "A rebound updates the game even within one weather band")
	var pulse: Tween = hud._price_tick._pulse
	deliver(feed,57.82,now-7)
	game.preparation.poll(0.55)
	check(pulse == hud._price_tick._pulse and "$57.8323" in hud._market.text, "Polling and out-of-order prices cannot replay movement")
	for frame in 110: await process_frame
	check(hud._market.self_modulate == Color.WHITE, "The quote settles to its original color")
	game.preparation.remaining = 0.001
	for frame in 135: await physics_frame
	deliver(feed,57.831,now-4)
	game.preparation.poll(0.016)
	check(not game.preparation.active and "$57.8310" in hud._market.text and hud._market.self_modulate == Tick.DOWN, "Ticks keep arriving after departure")
	check(hud._market.get_combined_minimum_size().x <= 255 and hud._change.get_combined_minimum_size().x <= 255, "Live price fits the HUD")
	game._expansion.quote.at = now - 60
	game.preparation.poll(0.55)
	check("Cached" in hud._market.text and hud._market.self_modulate == Color.WHITE, "A delayed snapshot stops indicating live movement")
	game._expansion.quote.at = now - 901
	game.preparation.poll(0.55)
	check(hud._change.text == "Last seen", "Expired readings have no live status")

func observe(app, feed: Feed) -> void:
	var last := 0
	var steps := 0
	var deadline := Time.get_ticks_msec() + 85000
	while Time.get_ticks_msec() < deadline and steps < 3:
		await process_frame
		var quote := feed._quote
		if not feed.streaming() or quote.get("at",0) <= last: continue
		var label: Label = app._menu._ticker if steps == 0 else app._village._hud._market
		if not label.is_visible_in_tree() or not ("$%.4f" % quote.price) in label.text: continue
		last = int(quote.at)
		print(last, "   ", label.text)
		steps += 1
		if steps == 1: app._menu._continue_story()
	check(steps == 3, "The deployed stream reaches the menu and two in-game readings")
