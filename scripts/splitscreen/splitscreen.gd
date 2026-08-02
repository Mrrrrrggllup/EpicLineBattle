extends VBoxContainer

func _ready() -> void:
	pass

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var pos := get_viewport().get_mouse_position()
		if pos.y > 360.0:
			Input.warp_mouse(Vector2(pos.x, 359.0))
