extends CanvasLayer

## Écran de fin de partie : résultat + tableau des scores de TOUS les joueurs (Scoreboard).
## Hors ligne : Rejouer / Menu principal. En ligne : l'hôte ramène tout le monde au
## salon (connexion conservée) ; chacun peut quitter.



var player_id: int = 0

@onready var title_label: Label = $Center/Panel/VBox/TitleLabel
@onready var duration_label: Label = $Center/Panel/VBox/DurationLabel
@onready var score_grid: Scoreboard = $Center/Panel/VBox/ScoreGrid
@onready var hint_label: Label = $Center/Panel/VBox/HintLabel
@onready var restart_button: Button = $Center/Panel/VBox/HButtons/RestartButton
@onready var lobby_button: Button = $Center/Panel/VBox/HButtons/LobbyButton
@onready var menu_button: Button = $Center/Panel/VBox/HButtons/MenuButton

func _ready() -> void:
	visible = false
	layer = 50  # au-dessus de tout le reste de l'interface (roue : 10, améliorations : 8)
	MenuTheme.apply($Center as Control)  # parchemin + bannière (Kenney)
	title_label.theme_type_variation = &"TitleBanner"
	title_label.add_theme_font_size_override("font_size", 44)
	EventBus.match_ended.connect(_on_match_ended)
	restart_button.pressed.connect(_on_restart)
	lobby_button.pressed.connect(_on_lobby)
	menu_button.pressed.connect(_on_menu)

func _on_match_ended(winning_team_id: int) -> void:
	var delay := get_tree().create_timer(3.0)
	delay.timeout.connect(_show_result.bind(winning_team_id))

func _show_result(winning_team_id: int) -> void:
	var won := winning_team_id == _team_index_of(player_id)
	title_label.text = "VICTOIRE" if won else "DÉFAITE"
	# Titre vert (victoire) ou rouge (défaite) sur la plaque parchemin
	title_label.add_theme_color_override("font_color", MenuTheme.ACCENT_GOOD if won else MenuTheme.ACCENT_BAD)
	duration_label.text = "Durée : %s" % GameManager.player(player_id).stats.format_duration()
	score_grid.refresh(winning_team_id)
	var online := GameManager.config.mode == "online"
	restart_button.visible = not online
	lobby_button.visible = online and Network.is_host()
	menu_button.text = "Quitter" if online else "Menu principal"
	hint_label.visible = online and not Network.is_host()
	hint_label.text = "L'hôte peut ramener tout le monde au salon pour une revanche."
	visible = true
	if player_id == PlayerInput.primary_local_player():
		get_tree().paused = true

## Équipe d'origine du joueur (MatchConfig : un joueur parti en cours de partie
## n'est plus dans TeamState.player_ids mais reste affiché avec son équipe).
func _team_index_of(pid: int) -> int:
	var teams: Array = GameManager.config.teams
	for t in teams.size():
		if pid in teams[t]:
			return t
	return 0

# --- Boutons ---

func _on_restart() -> void:
	GameManager.reset()
	get_tree().paused = false
	SceneManager.reload()

## En ligne, hôte : tout le monde revient au salon (même connexion, revanche possible).
func _on_lobby() -> void:
	Network.return_to_lobby()

func _on_menu() -> void:
	if Network.is_online():
		Network.leave()
	GameManager.reset()
	get_tree().paused = false
	SceneManager.goto("main_menu")
