class_name SpinNode
extends Node3D
## Gira devagar em torno de um eixo local (estações, engrenagens, feixes de farol, turbinas, discos).

@export var axis := Vector3.UP
@export var speed := 0.2


func _process(delta: float) -> void:
	rotate_object_local(axis, speed * delta)
