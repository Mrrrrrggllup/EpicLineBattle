extends CanvasLayer

var player_id: int = 0

@onready var title_label: Label = $VBox/TitleLabel
@onready var dmg_dealt_value: Label = $VBox/StatsGrid/DmgDealtValue
@onready var dmg_taken_value: Label = $VBox/StatsGrid/DmgTakenValue
@onready var kills_value: Label = $VBox/StatsGrid/KillsValue
@onready var units_sent_value: Label = $VBox/StatsGrid/UnitsSentValue
@onready var duration_value: Label = $VBox/StatsGrid/DurationValue
@onready var restart_button: Button = $VBox/HButtons/RestartButton
@onready var menu_button: Button = $VBox/HButtons/MenuButton

func _ready() -> void:
	visible = false
	EventBus.match_ended.connect(_on_match_ended)
	restart_button.pressed.connect(_on_restart)
	menu_button.pressed.connect(_on_menu)

func _on_match_ended(winning_team_id: int) -> void:
	var delay := get_tree().create_timer(3.0)
	delay.timeout.connect(_show_result.bind(winning_team_id))

func _show_result(winning_team_id: int) -> void:
	var my_team_id := GameManager.team_of(player_id).team_id
	var won := winning_team_id == my_team_id
	title_label.text = "VICTOIRE" if won else "DÉFAITE"
	title_label.add_theme_color_override("font_color",
		Color(0.2, 0.95, 0.3) if won else Color(0.95, 0.2, 0.2))
	var stats := GameManager.player(player_id).stats
	dmg_dealt_value.text = "%d" % int(stats.damage_dealt)
	dmg_taken_value.text = "%d" % int(stats.damage_taken)
	kills_value.text = "%d" % stats.kills
	units_sent_value.text = "%d" % stats.units_sent
	duration_value.text = stats.format_duration()
	# En ligne, "Rejouer" ne relancerait que ce PC : retour menu → salon (B2)
	restart_button.visible = GameManager.config.mode != "online"
	visible = true
	if player_id == PlayerInput.primary_local_player():
		get_tree().paused = true

func _on_restart() -> void:
	GameManager.reset()
	get_tree().paused = false
	SceneManager.reload()

func _on_menu() -> void:
	GameManager.reset()
	get_tree().paused = false
	SceneManager.goto("main_menu")
