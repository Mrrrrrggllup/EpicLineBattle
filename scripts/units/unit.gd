extends BaseUnit

@export var cost: int = 10
# Équipe qui a ENVOYÉ l'unité (≠ player_id, qui est la lane où elle se trouve).
# -1 = envoyée par l'IA de survie. Utilisé par Appel de la Horde.
var sender_team_id: int = -1

func _ready() -> void:
	super()
	add_to_group("lane_units_" + str(player_id))
