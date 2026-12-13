extends SceneTree
## No network is used unless --live is passed after --.
const Weather := preload("res://world/weather.gd")
const Feed := preload("res://platform/sol_price.gd")
const NOW := 1796947200
var failures := 0
var received: Array[Dictionary] = []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1


func quote(price: float, high: float, low: float, at := NOW) -> Dictionary:
	return {"price": price, "high": high, "low": low, "at": at}


func payload(at: int, coin := "solana") -> PackedByteArray:
	return JSON.stringify([{"id":coin, "current_price":47.0, "high_24h":50.0, "low_24h":46.0,
		"last_updated":Time.get_datetime_string_from_unix_time(at)+".123Z"}]).to_utf8_buffer()


func run() -> void:
	for item in [
		[97.01,100,97,"calm"], [97,100,97,"frost"], [95.01,100,95,"frost"],
		[95,100,95,"red"], [93.01,100,93,"red"], [93,100,93,"storm"],
		[55.8,60,55,"storm"], [103,104,100,"thaw"], [102.99,104,100,"calm"],
		[95,100,85,"red"], [97,100,85,"frost"]
	]:
		var report := Weather.reading(quote(item[0],item[1],item[2]), NOW)
		check(report.fresh and report.live and not report.snapshot and report.kind == item[3],
			"%s at $%s within $%s to $%s" % [item[3],item[0],item[2],item[1]])
	var current := Weather.reading(quote(47,50,46,NOW-900), NOW)
	check(is_equal_approx(current.drop,6.0) and is_equal_approx(current.recovery,100.0/46.0) and current.fresh,
		"Price compares to the high and low, including the last eligible second")
	var expired := Weather.reading(quote(47,50,46,NOW-901), NOW)
	check(not expired.fresh and expired.price == 47 and expired.kind == "offline", "Stale price remains displayable without triggering an attack")
	for bad: Dictionary in [{}, {"price":47,"at":NOW}, quote(50,40,30),quote(50,60,51),quote(0,60,0),
		quote(47,50,46,NOW+61),quote(NAN,50,46),quote(47,INF,46),{"price":"47","high":50,"low":46,"at":NOW}]:
		var result := Weather.reading(bad, NOW)
		check(not result.fresh and result.kind == "offline","No alert for invalid data " + str(bad))
	var daily := {"closeUsd":47.0, "dropPct":6.0, "recoveryPct":1.0, "date":Time.get_date_string_from_unix_time(NOW),
		"cutoff":NOW*1000, "closesAt": (NOW+86400)*1000}
	var night := Weather.reading(daily,NOW+86399)
	check(night.kind == "red" and night.snapshot and night.fresh and not night.live and night.at == NOW,
		"The current UTC night is explicitly a daily snapshot")
	check(not Weather.reading(daily,NOW+86400).fresh and not Weather.reading(daily,NOW-1).fresh,
		"Snapshots are valid only during their UTC day")
	daily.highUsd = 60
	check(not Weather.reading(daily,NOW).fresh, "Daily percentages must agree with the reported high")
	daily.highUsd = 50
	check(Weather.reading(daily,NOW).fresh, "Daily snapshots retain their eligibility at midnight UTC")
	daily.date = "1999-01-01"
	check(not Weather.reading(daily,NOW).fresh,"Incorrect snapshot dates cannot trigger attacks")
	check(Feed.parse_markets(payload(NOW), NOW) == quote(47,50,46),"Markets payload retains the provider timestamp and both extrema")
	var malformed: Array = JSON.parse_string(payload(NOW).get_string_from_utf8())
	malformed[0].last_updated = "2026-12-11T00:00:00.bogusZ"
	check(Feed.parse_markets(JSON.stringify(malformed).to_utf8_buffer(),NOW).is_empty(),
		"Malformed source timestamps cannot trigger alerts")
	check(Feed.parse_markets(payload(NOW+61), NOW).is_empty() and Feed.parse_markets(payload(NOW,"bitcoin"),NOW).is_empty(),
		"Future timestamps and unrelated coins are rejected")
	var feed := Feed.new()
	feed.updated.connect(func(value: Dictionary): received.append(value))
	feed._complete(HTTPRequest.RESULT_SUCCESS,429,[],payload(NOW))
	check(received.back().is_empty(), "Rate limiting produces no invented price")
	var recent := int(Time.get_unix_time_from_system())
	feed._complete(HTTPRequest.RESULT_SUCCESS,200,[],payload(recent))
	feed._complete(HTTPRequest.RESULT_SUCCESS,200,[],payload(recent-30))
	feed._complete(HTTPRequest.RESULT_SUCCESS,200,[],"{bad".to_utf8_buffer())
	feed._complete(HTTPRequest.RESULT_TIMEOUT,0,[],PackedByteArray())
	check(received.size() == 5 and received.slice(1).all(func(v): return v == quote(47,50,46,recent)),
		"Timeouts, corrupt JSON, and older packets preserve the last observation and its age")
	var incoming := quote(48,50,46,recent+1)
	incoming.source = "CoinGecko"
	var packet := JSON.stringify(incoming).to_utf8_buffer()
	feed._receive(packet,true)
	feed._receive(packet,true)
	feed._receive("{}".to_utf8_buffer(),true)
	feed._receive(JSON.stringify(quote(46,50,46,recent+2)).to_utf8_buffer(),true)
	check(received.size()==6 and received.back().price==48, "A stream update is delivered once, ignoring repeats and invalid sources")
	feed._complete(HTTPRequest.RESULT_SUCCESS,200,[],payload(recent))
	check(feed._quote.at == recent+1, "A slow HTTP response never overwrites a newer socket message")
	feed.free()
	if OS.get_cmdline_user_args().has("--live"):
		var network := Feed.new()
		received.clear()
		network.updated.connect(func(value: Dictionary): received.append(value))
		root.add_child(network)
		var deadline := Time.get_ticks_msec()+58000
		while Time.get_ticks_msec() < deadline:
			if received.size() >= 2 and network.streaming() and received.back().at > received.front().get("at", 0):
				break
			await process_frame
		var report := Weather.reading(received.back() if not received.is_empty() else {})
		print("CoinGecko ",report)
		check(report.live, "Godot received a fresh SOL price and range")
		print("Observed ", received.map(func(q): return q.get("at",0)))
		check(network.streaming() and received.size()>1 and received.back().at>received.front().get("at",0),
			"The deployed WebSocket delivers another price observation without a poll")
		network.queue_free()
		await process_frame
	quit(1 if failures else 0)
