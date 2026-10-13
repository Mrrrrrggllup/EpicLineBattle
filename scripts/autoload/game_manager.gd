extends Node

## Coordinateur d'état global : équipes (TeamState) et joueurs (PlayerState).
## La composition vient d'une MatchConfig (setup_match), posée par SceneManager.

const TEAM_COUNT: int = 2
const MAX_PLAYERS: int = 8  # 4v4 à terme

var game_mode: String = "solo"
var config: MatchConfig = MatchConfig.preset("solo")
var teams: Array[TeamState] = []
var players: Array[PlayerState] = []

func _ready() -> void:
	for i in TEAM_COUNT:
		var t := TeamState.new()
		t.team_id = i
		t.name = "TeamState%d" % i
		add_child(t)
		teams.append(t)
	for i in MAX_PLAYERS:
		var p := PlayerState.new()
		p.player_id = i
		p.name = "PlayerState%d" % i
		add_child(p)
		players.append(p)
	_apply_team_composition()
	EventBus.base_destroyed.connect(_on_base_destroyed)

## Prépare une nouvelle partie : composition des équipes + remise à zéro des états.
func setup_match(new_config: MatchConfig) -> void:
	config = new_config
	game_mode = new_config.mode
	_apply_team_composition()
	reset()

func _apply_team_composition() -> void:
	for t in teams:
		t.player_ids.clear()
	for team_id in config.teams.size():
		for pid in config.teams[team_id]:
			teams[team_id].player_ids.append(pid)

func player(id: int) -> PlayerState:
	return players[id]

func team(id: int) -> TeamState:
	return teams[id]

func team_of(player_id: int) -> TeamState:
	for t in teams:
		if player_id in t.player_ids:
			return t
	return teams[0]

## Équipe adverse (jeu à 2 équipes) : ses améliorations de vagues renforcent les
## vagues reçues par player_id, et c'est sa ligne qui reçoit nos envois.
func opponent_team_of(player_id: int) -> TeamState:
	var mine := team_of(player_id)
	for t in teams:
		if t != mine:
			return t
	return null

## Équipe dont les améliorations de vagues s'appliquent aux vagues de la ligne team_id :
## l'équipe ADVERSE (l'amélioration est offensive). Survie : l'équipe de l'ORDINATEUR
## (sans joueur, c'est l'IA qui achète, cf. ai_opponent.gd). Sans adversaire (solo /
## bac à sable, coop) : l'équipe elle-même, pour essayer ses améliorations.
func wave_upgrade_source(team_id: int) -> TeamState:
	for t in teams:
		if t.team_id != team_id and (config.ai_opponent or not t.player_ids.is_empty()):
			return t
	return teams[team_id]

func is_local_player(player_id: int) -> bool:
	return player_id in config.local_players

## Équipes qui ont au moins un joueur (en solo / coop, l'équipe 1 est vide).
func active_teams() -> Array[TeamState]:
	var result: Array[TeamState] = []
	for t in teams:
		if not t.player_ids.is_empty():
			result.append(t)
	return result

## Dernière équipe active encore debout, ou -1 si la partie continue.
func get_winning_team() -> int:
	var alive: Array[TeamState] = []
	for t in active_teams():
		if not t.is_eliminated:
			alive.append(t)
	return alive[0].team_id if alive.size() == 1 else -1

func _on_base_destroyed(team_id: int) -> void:
	if active_teams().size() <= 1:
		# Solo / coop / survie : une seule équipe → sa base détruite = défaite
		EventBus.match_ended.emit(1 - team_id)
		return
	var winner := get_winning_team()
	if winner >= 0:
		EventBus.match_ended.emit(winner)

func reset() -> void:
	for t in teams:
		t.reset()
	for p in players:
		p.reset()
