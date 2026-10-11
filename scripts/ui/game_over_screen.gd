extends CanvasLayer

## Écran de fin de partie : résultat + tableau des scores de TOUS les joueurs, groupés
## par équipe (stats MatchStats, envoyées par l'hôte en ligne).
## Hors ligne : Rejouer / Menu principal. En ligne : l'hôte ramène tout le monde au
## salon (connexion conservée) ; chacun peut quitter.

const COLUMNS: Array[String] = ["Joueur", "Héros", "Niv", "Kills", "Morts", "Dégâts",
	"Subis", "Soins", "Or", "Envois", "Base"]
const HEADER_COLOR := Color(0.6, 0.6, 0.65)
const WIN_COLOR := Color(0.2, 0.95, 0.3)
const LOSS_COLOR := Color(0.95, 0.3, 0.25)
const ME_COLOR := Color(1.0, 0.85, 0.3)
const FONT_SIZE: int = 14

var player_id: int = 0

@onready var title_label: Label = $VBox/TitleLabel
@onready var duration_label: Label = $VBox/DurationLabel
@onready var score_grid: GridContainer = $VBox/ScoreGrid
@onready var hint_label: Label = $VBox/HintLabel
@onready var restart_button: Button = $VBox/HButtons/RestartButton
@onready var lobby_button: Button = $VBox/HButtons/LobbyButton
@onready var menu_button: Button = $VBox/HButtons/MenuButton

func _ready() -> void:
	visible = false
	score_grid.columns = COLUMNS.size()
	EventBus.match_ended.connect(_on_match_ended)
	restart_button.pressed.connect(_on_restart)
	lobby_button.pressed.connect(_on_lobby)
	menu_button.pressed.connect(_on_menu)

func _on_match_ended(winning_team_id: int) -> void:
	var delay := get_tree().create_timer(3.0)
	delay.timeout.connect(_show_result.bind(winning_team_id))

func _show_result(winning_team_id: int) -> void:
	var my_team_id := _team_index_of(player_id)
	var won := winning_team_id == my_team_id
	title_label.text = "VICTOIRE" if won else "DÉFAITE"
	title_label.add_theme_color_override("font_color", WIN_COLOR if won else LOSS_COLOR)
	duration_label.text = "Durée : %s" % GameManager.player(player_id).stats.format_duration()
	_build_scoreboard(winning_team_id)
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

# --- Tableau des scores ---

func _build_scoreboard(winning_team_id: int) -> void:
	for child in score_grid.get_children():
		child.queue_free()
	for col in COLUMNS:
		_cell(col, HEADER_COLOR)
	var teams: Array = GameManager.config.teams
	for t in teams.size():
		var pids: Array = teams[t]
		if pids.is_empty():
			continue
		if teams.size() > 1 and not _is_single_team():
			var result := "Victoire" if t == winning_team_id else "Défaite"
			_team_row("Équipe %d — %s" % [t + 1, result],
				WIN_COLOR if t == winning_team_id else LOSS_COLOR)
		for pid in pids:
			_player_row(pid)

## Solo / coop / survie : une seule équipe joue, pas de ligne d'équipe.
func _is_single_team() -> bool:
	var active := 0
	for team in GameManager.config.teams:
		if not team.is_empty():
			active += 1
	return active <= 1

func _team_row(text: String, color: Color) -> void:
	_cell(text, color)
	for i in COLUMNS.size() - 1:
		_cell("", color)

func _player_row(pid: int) -> void:
	var ps := GameManager.player(pid)
	var s := ps.stats
	var player_name: String = Network.player_names.get(pid, "J%d" % (pid + 1))
	if pid in Network.abandoned_players:
		player_name += " (parti)"
	var hero := get_tree().get_first_node_in_group("hero_%d" % pid)
	var hero_name: String = hero.archetype.name if hero and hero.archetype else "—"
	var color := ME_COLOR if GameManager.is_local_player(pid) else Color.WHITE
	var values: Array = [player_name, hero_name, ps.hero_level, s.kills, s.deaths,
		roundi(s.damage_dealt), roundi(s.damage_taken), roundi(s.healing_done),
		s.gold_earned, s.units_sent, s.base_damage]
	for v in values:
		_cell(str(v), color)

func _cell(text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", FONT_SIZE)
	l.add_theme_color_override("font_color", color)
	score_grid.add_child(l)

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
