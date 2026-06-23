extends HBoxContainer

func _ready() -> void:
	pass

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var pos := get_viewport().get_mouse_position()
		if pos.x > 640.0:
			Input.warp_mouse(Vector2(639.0, pos.y))
