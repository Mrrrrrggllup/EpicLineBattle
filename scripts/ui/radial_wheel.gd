extends CanvasLayer

signal mouse_spawn_pressed(is_max: bool)

var player_id: int = 0
var _entries: Array = []
var _selected: int = 0
var _last_aim: Vector2 = Vector2.RIGHT

@onready var _wheel: Control = $WheelControl

func _ready() -> void:
	visible = false
	layer = 10

func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	if event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			mouse_spawn_pressed.emit(false)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			mouse_spawn_pressed.emit(true)

func open(entries: Array) -> void:
	_entries = entries
	_selected = 0
	_last_aim = Vector2.RIGHT
	visible = true
	_wheel.queue_redraw()

func close() -> void:
	visible = false

func get_selected() -> RadialWheelEntry:
	if _entries.is_empty():
		return null
	return _entries[_selected]

func _process(_delta: float) -> void:
	if not visible or _entries.is_empty():
		return
	var center := get_viewport().get_visible_rect().size / 2.0
	var new_index := _selected
	if player_id == 0:
		var dir := get_viewport().get_mouse_position() - center
		if dir.length() > 20.0:
			new_index = _angle_to_index(dir.angle())
	else:
		var aim := Input.get_vector("p2_aim_left", "p2_aim_right", "p2_aim_up", "p2_aim_down")
		if aim.length_squared() > 0.09:
			_last_aim = aim
		new_index = _angle_to_index(_last_aim.angle())
	if new_index != _selected:
		_selected = new_index
		_wheel.queue_redraw()

func _angle_to_index(angle: float) -> int:
	var segment := TAU / _entries.size()
	return int(posmod(angle + PI, TAU) / segment) % _entries.size()
