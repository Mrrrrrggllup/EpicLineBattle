extends Area2D

@export var team_id: int = 0  # posé par TeamLine après notre _ready

var _hp_label: Label

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	# PV affichés au-dessus de la base (lisibles aussi en regardant la ligne adverse)
	_hp_label = Label.new()
	_hp_label.position = Vector2(-60.0, -54.0)
	_hp_label.size = Vector2(120.0, 24.0)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 16)
	_hp_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_hp_label.add_theme_constant_override("outline_size", 4)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_label)
	EventBus.base_health_changed.connect(_on_base_health_changed)
	_refresh_label.call_deferred()

func _refresh_label() -> void:
	var team := GameManager.team(team_id)
	_on_base_health_changed(team_id, team.base_health, team.base_max_health)

func _on_base_health_changed(tid: int, current: int, max_health: int) -> void:
	if tid != team_id:
		return
	_hp_label.text = "♥ %d / %d" % [current, max_health]
	var ratio := float(current) / maxf(1.0, max_health)
	_hp_label.add_theme_color_override("font_color",
		Color(1.0, 0.35, 0.3) if ratio <= 0.3 else Color(1.0, 1.0, 1.0))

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
