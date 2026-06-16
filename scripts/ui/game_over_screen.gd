extends CanvasLayer

var player_id: int = 0

@onready var waves_label: Label = $VBox/WavesLabel
@onready var restart_button: Button = $VBox/RestartButton

func _ready() -> void:
	visible = false
	EventBus.base_destroyed.connect(_on_base_destroyed)
	restart_button.pressed.connect(_on_restart)

func _on_base_destroyed(pid: int) -> void:
	if pid != player_id:
		return
	waves_label.text = "Vagues survivées : %d" % GameManager.player(player_id).current_wave
	visible = true
	if player_id == 0:
		get_tree().paused = true

func _on_restart() -> void:
	GameManager.reset()
	get_tree().paused = false
	SceneManager.reload()
