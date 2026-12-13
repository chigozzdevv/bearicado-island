extends RefCounted
## Android packages the island's fixed meshes together. The editor and Mac
## build the same surfaces directly from their source measurements.
const FILE := "res://geometry.res"
const CACHE := &"island_geometry"

static func library() -> Dictionary:
	var window := (Engine.get_main_loop() as SceneTree).root
	if not window.has_meta(CACHE):
		var resource := load(FILE) if ResourceLoader.exists(FILE) else null
		window.set_meta(CACHE, resource.get_meta("meshes") if resource else {})
	return window.get_meta(CACHE)


static func shape(key: String, generate: Callable) -> ArrayMesh:
	var meshes := library()
	return meshes[key] if meshes.has(key) else generate.call()
