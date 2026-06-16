extends Node

var game_mode: String = "solo"
var players: Array[PlayerState] = []

func _ready() -> void:
	for i in 2:
		var p := PlayerState.new()
		p.player_id = i
		p.name = "PlayerState%d" % i
		add_child(p)
		players.append(p)

func player(id: int) -> PlayerState:
	return players[id]

func reset() -> void:
	for p in players:
		p.reset()
