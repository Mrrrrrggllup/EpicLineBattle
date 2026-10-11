extends Area2D

@export var team_id: int = 0

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	# En ligne : seul l'hôte gère les arrivées sur la base (dégâts, regen) ; chez les
	# autres, les monstres répliqués disparaissent quand l'hôte les détruit.
	if not Network.is_simulation_authority():
		return
	# Regen sur la base : tout héros de l'équipe (plusieurs héros par ligne)
	if body.is_in_group("heroes_team_" + str(team_id)):
		body._on_base = true
		return
	if body.is_in_group("enemies") or body.is_in_group("player_units"):
		var sender = body.get("sender_player_id")
		if sender != null and sender >= 0:
			GameManager.player(sender).stats.record_base_damage(1)
		body.queue_free()
		GameManager.team(team_id).damage_base(1)

func _on_body_exited(body: Node2D) -> void:
	if not Network.is_simulation_authority():
		return
	if body.is_in_group("heroes_team_" + str(team_id)):
		body._on_base = false
