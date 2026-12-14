extends "res://characters/visuals/human.gd"

func _init() -> void:
	role = "wall"


func _ready() -> void:
	super._ready()
	var body := AnimatableBody3D.new()
	body.name = "VillagerBody"
	body.add_to_group(&"walking_crew")
	body.collision_layer = 4
	body.collision_mask = 0
	body.sync_to_physics = false
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.225
	capsule.height = 1.71
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.855
	body.add_child(collider)
	add_child(body)
