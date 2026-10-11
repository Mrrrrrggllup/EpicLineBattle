extends BaseUnit

const NOVA_FX_SCRIPT: GDScript = preload("res://scripts/fx/retribution_explosion.gd")
const HEAL_TICK: float = 0.5

@export var cost: int = 10
# Équipe qui a ENVOYÉ l'unité (≠ team_id, qui est la ligne où elle se trouve).
# -1 = envoyée par l'IA de survie. Utilisé par Appel de la Horde.
var sender_team_id: int = -1
# Type de monstre du roster (MonsterRoster.IDS), renseigné à l'envoi
var monster_id: StringName = &""

# Comportements spéciaux, renseignés par MonsterRoster.configure() (0 = inactif)
var heal_aura_per_sec: float = 0.0   # Chaman
var heal_aura_radius: float = 0.0
var explosion_damage: float = 0.0    # Kamikaze
var explosion_radius: float = 0.0
var silence_duration: float = 0.0    # Saboteur

var _heal_tick_left: float = HEAL_TICK
var _heal_pulse_left: float = 0.0
var _exploded: bool = false
var _has_silenced: bool = false

func _ready() -> void:
	super()
	add_to_group("line_units_" + str(team_id))

func _process(delta: float) -> void:
	super(delta)
	if heal_aura_per_sec > 0.0:
		_tick_heal_aura(delta)
	if explosion_damage > 0.0 and not _exploded and not _get_attack_targets().is_empty():
		_explode()

# --- Chaman : soigne les monstres de la même équipe émettrice autour de lui ---

func _tick_heal_aura(delta: float) -> void:
	_heal_tick_left -= delta
	_heal_pulse_left -= delta
	if _heal_tick_left > 0.0:
		return
	_heal_tick_left += HEAL_TICK
	var healed := false
	for ally in get_tree().get_nodes_in_group("line_units_" + str(team_id)):
		if ally == self or not is_instance_valid(ally) or ally.get("sender_team_id") != sender_team_id:
			continue
		if global_position.distance_to(ally.global_position) <= heal_aura_radius and ally.health < ally.max_health:
			ally.heal(heal_aura_per_sec * HEAL_TICK)
			healed = true
	if healed and _heal_pulse_left <= 0.0:
		_heal_pulse_left = 1.5
		_spawn_fx(heal_aura_radius, Color(0.4, 1.0, 0.6))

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
	var fx: Node2D = NOVA_FX_SCRIPT.new()
	fx.set("radius", radius)
	fx.set("color", color)
	get_parent().add_child(fx)
	fx.global_position = global_position
	var tween := fx.create_tween()
	tween.tween_property(fx, "_progress", 1.0, 0.3)
	tween.tween_callback(fx.queue_free)
