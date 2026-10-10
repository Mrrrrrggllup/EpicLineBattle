extends BaseUnit

@export var gold_reward: int = 5
@export var xp_reward: float = 10.0

var _last_attacker_id: int = -1

func _ready() -> void:
	super()
	add_to_group("lane_enemies_" + str(player_id))

func take_damage(amount: float, attacker_player_id: int = -1) -> void:
	if attacker_player_id >= 0:
		_last_attacker_id = attacker_player_id
		GameManager.player(attacker_player_id).stats.record_damage(amount)
	super(amount, attacker_player_id)

func _on_death(_attacker_player_id: int) -> void:
	# Ruée vers l'Or : multiplicateur temporaire de l'équipe propriétaire de la lane
	var reward_mult := GameManager.team_of(player_id).get_kill_reward_multiplier()
	GameManager.player(player_id).add_gold(roundi(gold_reward * reward_mult))
	GameManager.player(player_id).add_xp(xp_reward * reward_mult)
	if _last_attacker_id >= 0:
		GameManager.player(_last_attacker_id).stats.record_kill()
