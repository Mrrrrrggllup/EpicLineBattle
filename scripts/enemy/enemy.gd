extends BaseUnit

@export var gold_reward: int = 5
@export var xp_reward: float = 10.0

## XP partagée façon Hero Line Wars : héros VIVANTS de l'équipe à moins de ce rayon du
## monstre qui meurt (docs/MONSTERS.md §2). Un héros caché au loin ou mort n'a rien.
const XP_SHARE_RADIUS: float = 500.0

func _ready() -> void:
	super()
	add_to_group("line_enemies_" + str(team_id))

## Récompenses (ligne partagée par l'équipe, Phase 22) :
## - XP : complète pour chaque héros VIVANT de l'équipe à moins de XP_SHARE_RADIUS du
##   monstre (il faut participer : se cacher au loin ou être mort ne rapporte rien) ;
## - or : au tueur (dernier joueur à l'avoir touché, cf. BaseUnit) s'il est de
##   l'équipe, sinon réparti équitablement dans l'équipe.
## Ruée vers l'Or multiplie les deux. Dégâts et kill comptés par BaseUnit.
func _on_death(_attacker_player_id: int) -> void:
	var team := GameManager.team(team_id)
	var reward_mult := team.get_kill_reward_multiplier()
	# Pillage (Tour de brèche, rang 5) : tué dans sa zone → plus d'or
	var gold := roundi(gold_reward * reward_mult * (1.0 + status_manager.get_status_value(&"plunder")))
	# Prime (Ruée vers l'Or, rang 5, toute l'équipe) : +N or par neutre tué
	if team.has_team_evolution(&"assist_gold_rush", &"gold_bounty"):
		gold += int(SpellEvolutions.def_param(&"gold_bounty", "gold"))
	var xp := xp_reward * reward_mult
	for hero in get_tree().get_nodes_in_group("heroes_team_%d" % team_id):
		if not hero.is_dead and hero.global_position.distance_to(global_position) <= XP_SHARE_RADIUS:
			GameManager.player(hero.player_id).add_xp(xp)
	if _last_attacker_id in team.player_ids:
		GameManager.player(_last_attacker_id).add_gold(gold)
	elif not team.player_ids.is_empty():
		var share := maxi(1, roundi(float(gold) / team.player_ids.size()))
		for pid in team.player_ids:
			GameManager.player(pid).add_gold(share)
