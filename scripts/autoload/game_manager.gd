extends Node

var game_mode: String = "solo"
var teams: Array[TeamState] = []
var players: Array[PlayerState] = []

func _ready() -> void:
	for i in 2:
		var t := TeamState.new()
		t.team_id = i
		t.name = "TeamState%d" % i
		add_child(t)
		teams.append(t)

	for i in 2:
		var p := PlayerState.new()
		p.player_id = i
		p.name = "PlayerState%d" % i
		add_child(p)
		players.append(p)

	teams[0].player_ids = [0]
	teams[1].player_ids = [1]

	EventBus.base_destroyed.connect(_on_base_destroyed)

func player(id: int) -> PlayerState:
	return players[id]

func team(id: int) -> TeamState:
	return teams[id]

func team_of(player_id: int) -> TeamState:
	for t in teams:
		if player_id in t.player_ids:
			return t
	return null

## Équipe adverse (jeu à 2 équipes) : c'est SES améliorations de vagues qui
## renforcent les vagues neutres reçues par player_id.
func opponent_team_of(player_id: int) -> TeamState:
	var mine := team_of(player_id)
	for t in teams:
		if t != mine:
			return t
	return null

func get_winning_team() -> int:
	var alive: Array = teams.filter(func(t: TeamState) -> bool: return not t.is_eliminated)
	if alive.size() == 1:
		return (alive[0] as TeamState).team_id
	return -1

func _on_base_destroyed(_team_id: int) -> void:
	var winner := get_winning_team()
	if winner >= 0:
		EventBus.match_ended.emit(winner)

func reset() -> void:
	for t in teams:
		t.reset()
	for p in players:
		p.reset()
