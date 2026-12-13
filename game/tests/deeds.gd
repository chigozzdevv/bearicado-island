extends RefCounted
## Simulate a finalized registry read at the edge of the game client only.
## Actual program execution and account checks run in tools/wallet/parcel.test.js.
const Territories := preload("res://world/territories.gd")

static func profile(ids: Array) -> Dictionary:
	var claims := []
	for id in ids:
		claims.append({"parcel":id,"area":Territories.area(id),"mint":"A".repeat(39)+str(11+Territories.catalog().keys().find(id))})
	return {"success":true,"chain":"devnet","session":"a".repeat(64),"slot":20453,"playerId":"B".repeat(43),
		"claims":claims,"finishes":[],"seeker":false}

static func confirm(land,id: String="river") -> Error:
	var ids: Array = land.secured_plots()
	if id not in ids: ids.append(id)
	var signed := profile(ids)
	signed.requested = id
	return OK if land.restore(signed) else FAILED
