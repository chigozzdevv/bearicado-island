extends RefCounted
## Use the same bounded wave layout to preview the watch, run it and
## account for any SOLdium spent. No independent counter in the UI.
const SHIFT := {"frost":1, "red":3, "storm":5, "thaw":-2}
const TARGETS := {
	"crossing":"Mara’s sled", "winch":"Iven", "gate":"the village",
	"lamps":"the signal fires", "guide":"Tova", "last":"the last fire",
	"river":"the clinic", "ridge":"the patrol", "harbour":"the harbour",
	"pass":"the forge", "pine":"the mill", "cove":"the catch",
	"wharf":"the wharf", "flats":"the salt kiln"
}

static func target(spec: Dictionary) -> String:
	return TARGETS.get(spec.get("journey",spec.get("relief","")),"the village")

static func plan(spec: Dictionary, kind: String) -> Dictionary:
	var waves: Array = []
	var pressure := int(spec.get("pressure",0))
	var normal := 0
	var original := 0
	for base in spec.get("wave_sizes",[]):
		original += int(base)
		var size := clampi(int(base)+pressure,1,8)
		waves.append(size)
		normal += size
	var change := mini(int(SHIFT.get(kind,0)),8*waves.size()-normal)
	# A return cargo keeps up to two invaders off the ice on the
	# next frozen village watch. It cannot reduce the ordinary pack.
	var use := 0
	if change>0 and spec.get("salt",false) and not spec.has("relief") and not spec.has("sortie") and not spec.has("journey"):
		use = mini(2,change)
		change -= use
	var moved := 0
	# The first wave always has room for a warning. Fill later groups
	# first, then redistribute around the eight-animal safety limit.
	for cycle in absi(change):
		var before := moved
		for i in waves.size():
			var index := waves.size()-1-i
			var floor_size := mini(int(waves[index]),maxi(2,pressure+1))
			var revised := clampi(int(waves[index])+signi(change),floor_size,8)
			if revised==waves[index]: continue
			moved += revised-int(waves[index])
			waves[index] = revised
			if absi(moved)>=absi(change): break
		if before==moved or absi(moved)>=absi(change): break
	# Round adds territory pressure at spawn time.
	for i in waves.size(): waves[i] -= pressure
	return {"waves":waves,"count":normal+moved,"change":moved,"extra":normal+moved-original,"blocked":use}

static func warning(reading: Dictionary, spec: Dictionary, pack: Dictionary) -> String:
	if not reading.fresh: return ""
	var price := "SOL $%.2f" % reading.price
	if reading.kind=="thaw":
		return "%s  ·  Ice is thinning\n%d bears remain near %s." % [price,pack.count,target(spec)]
	if reading.kind not in ["frost","red","storm"]: return ""
	if pack.blocked>0:
		return "%s  ·  SOLdium broke the ice\n%d turned back. %d bears threaten the village." % [price,pack.blocked,pack.count]
	return "%s  ·  SOLdium low\nIce is spreading. %d bears threaten %s." % [price,pack.count,target(spec)]
