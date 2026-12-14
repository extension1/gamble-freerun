extends CollisionShape3D

func _ready() -> void:
	if shape is ConcavePolygonShape3D:
		shape.backface_collision = true

func _process(delta: float) -> void:
	pass
