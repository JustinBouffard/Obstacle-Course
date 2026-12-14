extends Area3D

@export var edge_climb_distance := 4.0
@export var mid_pool_depth := 1.6


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func get_surface_height() -> float:
	return $Surface.global_position.y


# Climbing is only allowed to reach the surrounding platforms near the pool's ends.
func get_climb_height(world_position: Vector3) -> float:
	var half_length: float = ($Collision.shape as BoxShape3D).size.x * 0.5
	var near_edge := half_length - absf(to_local(world_position).x) < edge_climb_distance
	return get_surface_height() - (0.0 if near_edge else mid_pool_depth)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("enter_water"):
		body.enter_water(self)


func _on_body_exited(body: Node3D) -> void:
	if body.has_method("exit_water"):
		body.exit_water(self)
