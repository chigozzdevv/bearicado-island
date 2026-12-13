extends RefCounted
## Price times are in UTC seconds. The daily server provides milliseconds.
const FRESH_SECONDS := 900
const STREAM_SECONDS := 45
const CLOCK_SKEW := 60
const DAY := 86400


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)


static func valid_range(price: Variant, high: Variant, low: Variant) -> bool:
	return _number(price) and _number(high) and _number(low) and low > 0 and low <= price and price <= high


static func price_text(report: Dictionary) -> String:
	if report.price <= 0.0: return "SOL"
	return ("SOL $%.4f" if report.live else "SOL $%.2f") % report.price


static func _kind(drop: float, recovery: float) -> String:
	# Protect inclusive boundaries from decimal conversion noise, e.g. 55.80 / 60.
	var epsilon := 1.0e-10
	if drop + epsilon >= 7.0: return "storm"
	if drop + epsilon >= 5.0: return "red"
	if drop + epsilon >= 3.0: return "frost"
	if recovery + epsilon >= 3.0: return "thaw"
	return "calm"


static func reading(quote: Dictionary, now: int = 0) -> Dictionary:
	if now == 0:
		now = int(Time.get_unix_time_from_system())
	var daily := quote.has("closeUsd")
	var result := {
		"kind": "offline", "fresh": false, "snapshot": daily, "live": false, "recent": false,
		"price": 0.0, "at": 0, "high": 0.0, "low": 0.0, "drop": 0.0, "recovery": 0.0,
	}
	var price: Variant = quote.get("closeUsd" if daily else "price")
	if not _number(price) or price <= 0:
		return result
	if daily:
		var start: Variant = quote.get("cutoff")
		var end: Variant = quote.get("closesAt")
		if not _number(start) or not _number(end) or start <= 0 or start > now * 1000:
			return result
		if end - start != DAY * 1000 or int(start) % (DAY * 1000) != 0:
			return result
		var at := int(start / 1000)
		if quote.get("date") != Time.get_date_string_from_unix_time(at):
			return result
		result.price = float(price)
		result.at = at
		var drop: Variant = quote.get("dropPct")
		var recovery: Variant = quote.get("recoveryPct")
		if now * 1000 >= end or not _number(drop) or not _number(recovery):
			return result
		if drop < 0 or drop >= 100 or recovery < 0:
			return result
		result.high = price / (1.0 - drop / 100.0)
		result.low = price / (1.0 + recovery / 100.0)
		if quote.has("highUsd") and (not _number(quote.highUsd) or not is_equal_approx(quote.highUsd, result.high)):
			return result
		result.drop = float(drop)
		result.recovery = float(recovery)
	else:
		var at: Variant = quote.get("at")
		if not _number(at) or at <= 0 or at > now + CLOCK_SKEW:
			return result
		result.price = float(price)
		result.at = int(at)
		if now - result.at > FRESH_SECONDS or not valid_range(price, quote.get("high"), quote.get("low")):
			return result
		result.high = float(quote.high)
		result.low = float(quote.low)
		result.drop = (result.high - result.price) / result.high * 100.0
		result.recovery = (result.price - result.low) / result.low * 100.0
	if not valid_range(price, result.high, result.low) or not is_finite(result.recovery):
		return result
	result.kind = _kind(result.drop, result.recovery)
	result.fresh = true
	result.live = not daily
	# A cached observation can still determine weather without indicating a live tick.
	result.recent = not daily and now - result.at <= STREAM_SECONDS
	return result
