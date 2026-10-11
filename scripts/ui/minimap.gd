extends CanvasLayer

var player_id: int = 0:
	set(v):
		player_id = v
		if is_node_ready():
			draw_control.player_id = v

## Caméra de la vue du joueur (rectangle de vue sur la minimap). Posée par PlayerView.
var camera: Camera2D = null:
	set(v):
		camera = v
		if is_node_ready():
			draw_control.camera = v

@onready var draw_control: Control = $MinimapControl

const REFRESH_INTERVAL: float = 0.1

var _timer: float = 0.0

func _ready() -> void:
	layer = 5
	draw_control.player_id = player_id
	draw_control.camera = camera

func _process(delta: float) -> void:
	_timer += delta
	if _timer >= REFRESH_INTERVAL:
		_timer = 0.0
		draw_control.queue_redraw()
