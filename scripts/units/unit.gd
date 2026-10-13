extends BaseUnit

@export var cost: int = 10
# Équipe qui a ENVOYÉ l'unité (≠ team_id, qui est la ligne où elle se trouve).
# -1 = envoyée par l'IA de survie. Utilisé par Appel de la Horde.
var sender_team_id: int = -1
# Joueur qui l'a envoyée (-1 = IA) : crédité des PV de base retirés (stats de fin)
var sender_player_id: int = -1
# Type de monstre du roster (MonsterRoster.IDS), renseigné à l'envoi
var monster_id: StringName = &""

# Comportements spéciaux, renseignés par MonsterRoster.configure() (0 = inactif)
var heal_amount: float = 0.0         # Chaman : soin par impulsion, mono-cible
var heal_interval: float = 1.5
var heal_radius: float = 0.0
var explosion_damage: float = 0.0    # Kamikaze
var explosion_radius: float = 0.0
var silence_duration: float = 0.0    # Saboteur

var _heal_left: float = 0.0
## Anti-cumul des Chamans : instant (ms) jusqu'auquel aucun Chaman ne soigne cette unité
var heal_locked_until_ms: int = 0
var _exploded: bool = false
var _has_silenced: bool = false

func _ready() -> void:
	super()
	add_to_group("line_units_" + str(team_id))
	# Planche HAS : barre de vie et icône de stun juste au-dessus du sprite
	var visual := get_node_or_null("Visual")
	if visual and visual.get("has_sheet"):
		health_bar.position.y = -visual.get_display_height() * 0.5 - 6.0
		_stun_label.position.y = health_bar.position.y - 16.0

# --- Animations (planche HAS) : blessure, mort ---

func _flash() -> void:
	super()
	var visual := get_node_or_null("Visual")
	if visual and visual.has_method("play_hurt"):
		visual.play_hurt()

## Mort : animation jouée avant de disparaître (l'unité ne bouge plus, n'est plus
## ciblable). Sans animation de mort : disparition immédiate, comme avant.
func _on_start_death_sequence() -> void:
	var visual := get_node_or_null("Visual")
	var duration: float = visual.play_death() if visual and visual.has_method("play_death") else 0.0
	if duration <= 0.0:
		queue_free()
		return
	_stop_while_dying()
	await get_tree().create_timer(duration).timeout
	if is_instance_valid(self):
		queue_free()

func _stop_while_dying() -> void:
	set_physics_process(false)
	attack_timer.stop()
	health_bar.visible = false
	remove_from_group("player_units")
	remove_from_group("line_units_" + str(team_id))
	$CollisionShape2D.set_deferred("disabled", true)

# Hors hôte (en ligne) : mêmes animations, déclenchées par les PV reçus ; l'hôte
# détruit l'unité, ce qui la retire aussi ici.
func _on_net_hurt() -> void:
	var visual := get_node_or_null("Visual")
	if visual and visual.has_method("play_hurt"):
		visual.play_hurt()

func _on_net_death() -> void:
	health_bar.visible = false
	var visual := get_node_or_null("Visual")
	if visual and visual.has_method("play_death"):
		visual.play_death()

func _process(delta: float) -> void:
	super(delta)
	if not Network.is_simulation_authority():
		return  # en ligne : comportements simulés chez l'hôte seulement
	if heal_amount > 0.0:
		_tick_heal(delta)
	if explosion_damage > 0.0 and not _exploded and not _get_attack_targets().is_empty():
		_explode()

# --- Chaman : soigne UN monstre allié (le plus blessé), jamais un autre Chaman ---
# (refait après le test n°1 : les auras de zone cumulées rendaient un pack immortel)

func _tick_heal(delta: float) -> void:
	_heal_left -= delta
	if _heal_left > 0.0:
		return
	_heal_left = heal_interval
	var now := Time.get_ticks_msec()
	var best: Node2D = null
	var best_missing := 0.0
	for ally in get_tree().get_nodes_in_group("line_units_" + str(team_id)):
		if ally == self or not is_instance_valid(ally) or ally.get("sender_team_id") != sender_team_id:
			continue
		if ally.heal_amount > 0.0 or ally.heal_locked_until_ms > now or ally.health <= 0.0:
			continue  # pas un autre Chaman ; pas une cible déjà soignée (non cumulable)
		if global_position.distance_to(ally.global_position) > heal_radius:
			continue
		var missing: float = ally.max_health - ally.health
		if missing > best_missing:
			best_missing = missing
			best = ally
	if best == null:
		return
	best.heal(heal_amount)
	best.heal_locked_until_ms = now + int(heal_interval * 1000.0)
	NetFx.line(get_parent(), global_position, best.global_position, Color(0.4, 1.0, 0.6), 2.0, 0.3)

# --- Kamikaze : explose au contact du héros ou d'une tour, puis meurt ---

func _explode() -> void:
	_exploded = true
	# Tous les héros et tours de la ligne dans le rayon (plusieurs héros par ligne)
	for hero in get_tree().get_nodes_in_group("heroes_team_" + str(team_id)):
		if not hero.is_dead and global_position.distance_to(hero.global_position) <= explosion_radius:
			hero.take_damage(explosion_damage)
	for tower in get_tree().get_nodes_in_group("towers_team_" + str(team_id)):
		if global_position.distance_to(tower.global_position) <= explosion_radius:
			tower.take_damage(explosion_damage)
	_spawn_fx(explosion_radius, Color(1.0, 0.45, 0.15))
	_on_start_death_sequence()

# --- Saboteur : au premier coup sur le héros, bloque un de ses sorts ---

## Uniquement au PREMIER coup sur le héros (MONSTERS.md §5) : si un sort est déjà
## bloqué (non cumulable), ce Saboteur a perdu sa chance.
func _on_hit(body: Node) -> void:
	if silence_duration > 0.0 and not _has_silenced and body.is_in_group("hero"):
		_has_silenced = true
		if body.has_method("silence_random_spell") and body.silence_random_spell(silence_duration):
			_spawn_fx(40.0, Color(0.6, 0.3, 0.9))

func _spawn_fx(radius: float, color: Color) -> void:
	NetFx.nova(get_parent(), global_position, radius, color, 0.3)
