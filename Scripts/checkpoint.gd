extends Area3D

@export var spawn_point: Node3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("set_checkpoint"):
		body.set_checkpoint(spawn_point)
