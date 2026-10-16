class_name BaseUnit
extends CharacterBody2D

@export var max_health: float = 10.0
@export var speed: float = 80.0
@export var attack_damage: float = 3.0
@export var attack_range: float = 40.0
@export var attack_cooldown: float = 1.0
@export var aggro_range: float = 150.0
@export var direction: int = 1
## Ligne (= équipe) où se trouve le monstre. Avant la Phase 22 : player_id (1 lane / joueur).
@export var team_id: int = 0

@onready var attack_area: Area2D = $AttackArea
@onready var aggro_area: Area2D = $AggroArea
@onready var attack_timer: Timer = $AttackTimer
@onready var health_bar: Node2D = $HealthBar

var health: float
var base_node: Node2D
var status_manager: StatusEffectManager
var _slot_angle: float = 0.0
var _stun_label: Label
var _status_icons: StatusIcons
var _knockback_velocity: Vector2 = Vector2.ZERO
const KNOCKBACK_FRICTION: float = 800.0
# Trait Siège (vagues T3) : tours ciblées AVANT le héros, dégâts multipliés contre elles
var prioritize_towers: bool = false
var tower_damage_multiplier: float = 1.0
# Coureur : ignore héros et tours, fonce vers la base (le taunt reste prioritaire)
var rush_base: bool = false
# Assassin : ne cible ni n'attaque les tours
var ignore_towers: bool = false
# Réseau (B3b), répliqués de l'hôte vers les autres PC (TeamLine._build_unit) :
# statuts visibles (bits STATUS_FLAG_*) et compteur d'attaques (déclenche l'animation)
const STATUS_FLAG_DAMAGE_BUFF: int = 1
const STATUS_FLAG_SHIELD: int = 2
const STATUS_FLAG_SLOW: int = 4
const STATUS_FLAG_STUN: int = 8
const STATUS_FLAG_VULNERABLE: int = 16
const STATUS_FLAG_TAUNT: int = 32
const STATUS_FLAG_ATTACK_DEBUFF: int = 64
const STATUS_FLAG_SPEED_BUFF: int = 128
## Bit -> statut affiché en icône (StatusIcons)
const FLAG_ICONS: Dictionary = {
	STATUS_FLAG_SLOW: &"slow", STATUS_FLAG_SHIELD: &"shield", STATUS_FLAG_DAMAGE_BUFF: &"damage_buff",
	STATUS_FLAG_VULNERABLE: &"vulnerable", STATUS_FLAG_TAUNT: &"taunt",
	STATUS_FLAG_ATTACK_DEBUFF: &"attack_debuff", STATUS_FLAG_SPEED_BUFF: &"speed_buff",
}
var net_status_flags: int = 0
var net_attack_count: int = 0
## Position envoyée par l'hôte (20 Hz) ; les autres PC s'en rapprochent en douceur
var net_position: Vector2 = Vector2.ZERO
const NET_SMOOTHING: float = 15.0      # vitesse de rattrapage de net_position
const NET_SNAP_DISTANCE: float = 120.0  # au-delà (ex. gros knockback) : téléportation
var _net_last_attack_count: int = 0
var _net_last_health: float = 0.0
var _last_attacker_id: int = -1  # dernier joueur à avoir touché l'unité (kill, or)
const LANE_EDGE_MARGIN: float = 10.0
var _lane_rect: Rect2 = Rect2()  # ligne où se trouve l'unité (bornes de déplacement)

func _ready() -> void:
	health = max_health
	health_bar.set_ratio(1.0)
	attack_timer.wait_time = attack_cooldown
	attack_timer.timeout.connect(_on_attack_timer_timeout)
	base_node = get_tree().get_first_node_in_group("base_team_" + str(team_id))
	var line := get_tree().get_first_node_in_group("line_%d" % team_id)
	if line and line.has_method("get_rect"):
		_lane_rect = line.get_rect()
	# Les tours (Fortify) sont attaquables : détectées par l'aggro et l'attaque
	attack_area.collision_mask |= Tower.COLLISION_LAYER_TOWER
	aggro_area.collision_mask |= Tower.COLLISION_LAYER_TOWER
	# La Muraille (Fortify) bloque physiquement les monstres
	collision_mask |= Wall.COLLISION_LAYER_WALL
	var cs := $AttackArea/CollisionShape2D as CollisionShape2D
	if cs and cs.shape is CircleShape2D:
		var shape := cs.shape.duplicate() as CircleShape2D
		shape.radius = attack_range
		cs.shape = shape
	# Portée d'aggro réglable par unité (Assassin : 400) — forme dupliquée, pas partagée
	var aggro_cs := $AggroArea/CollisionShape2D as CollisionShape2D
	if aggro_cs and aggro_cs.shape is CircleShape2D:
		var aggro_shape := aggro_cs.shape.duplicate() as CircleShape2D
		aggro_shape.radius = aggro_range
		aggro_cs.shape = aggro_shape
	_slot_angle = fmod(float(get_instance_id() % 100) * 2.39996, TAU)
	status_manager = StatusEffectManager.new()
	add_child(status_manager)
	_stun_label = Label.new()
	# Étourdi : étoiles animées (SpriteFx) ; le Label sert d'ancre (placée par les
	# sous-classes au-dessus de la barre de PV)
	_stun_label.position = Vector2(-8.0, -44.0)
	var stars := SpriteFx.make_loop(&"stun_stars", 1.0)
	stars.position = Vector2(8.0, 8.0)
	_stun_label.add_child(stars)
	# Icônes de statut (ralenti, bouclier, vulnérable…) au-dessus de la barre de PV
	_status_icons = StatusIcons.new()
	_status_icons.icon_scale = 1.0
	add_child(_status_icons)
	_place_underlay.call_deferred()  # après la mise à l'échelle du sprite (sous-classes)
	_stun_label.visible = false
	add_child(_stun_label)
	# En ligne, hors hôte : aucune IA ni attaque — position, vitesse et PV arrivent
	# de l'hôte (MultiplayerSynchronizer créé par TeamLine._build_unit).
	if not Network.is_simulation_authority():
		set_physics_process(false)
		attack_timer.stop()
		attack_timer.autostart = false
	_net_last_health = health
	net_position = position
	# Sortie du portail : apparition en fondu
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)

func _process(delta: float) -> void:
	if Network.is_simulation_authority():
		_tick_burn(delta)
		if Network.is_online():
			net_status_flags = _compute_status_flags()
	else:
		_sync_from_host_state()
		_follow_net_position(delta)
	_update_status_visuals()

## Hors hôte : glisse vers la dernière position reçue (20 Hz) et en déduit la vitesse
## (animations de marche, orientation du sprite).
func _follow_net_position(delta: float) -> void:
	if delta <= 0.0:
		return
	var previous := position
	if position.distance_to(net_position) > NET_SNAP_DISTANCE:
		position = net_position
	else:
		position = position.lerp(net_position, minf(1.0, delta * NET_SMOOTHING))
	velocity = (position - previous) / delta

## Socle rouge aux pieds du monstre (planche 16 px centrée : pieds à 8 px × échelle).
func _place_underlay() -> void:
	var sprite := _status_tint_node() as Node2D
	var feet := 18.0
	if sprite != null and sprite != self:
		feet = sprite.position.y + 7.0 * absf(sprite.scale.y)
	var underlay := SpriteFx.make_underlay(false, clampf(feet / 8.0, 2.0, 4.0))
	underlay.position = Vector2(0.0, feet)
	add_child(underlay)
	move_child(underlay, 0)

## Statuts visibles, en bits (STATUS_FLAG_*), pour les autres PC.
func _compute_status_flags() -> int:
	var flags := 0
	if status_manager.has_status(&"damage_buff"):
		flags |= STATUS_FLAG_DAMAGE_BUFF
	if status_manager.has_status(&"shield"):
		flags |= STATUS_FLAG_SHIELD
	if status_manager.has_status(&"slow"):
		flags |= STATUS_FLAG_SLOW
	if status_manager.has_status(&"stun"):
		flags |= STATUS_FLAG_STUN
	if status_manager.has_status(&"vulnerable"):
		flags |= STATUS_FLAG_VULNERABLE
	if status_manager.has_status(&"taunt"):
		flags |= STATUS_FLAG_TAUNT
	if status_manager.has_status(&"attack_debuff"):
		flags |= STATUS_FLAG_ATTACK_DEBUFF
	if status_manager.has_status(&"speed_buff"):
		flags |= STATUS_FLAG_SPEED_BUFF
	return flags

## Hors hôte : PV, attaques et mort arrivent de l'hôte → barre de vie, flash, chiffres
## de dégâts et animations rejoués ici.
func _sync_from_host_state() -> void:
	if health < _net_last_health - 0.01:
		EventBus.damage_dealt.emit(global_position, _net_last_health - health, team_id)
		_flash()
		if health <= 0.0:
			_on_net_death()
		else:
			_on_net_hurt()
	_net_last_health = health
	health_bar.set_ratio(health / max_health if max_health > 0.0 else 1.0)
	if net_attack_count != _net_last_attack_count:
		_net_last_attack_count = net_attack_count
		_play_attack_visual()

## Hors hôte : animations (surchargées par les monstres animés). L'hôte détruit
## l'unité, ce qui la retire aussi ici : pas de queue_free local.
func _on_net_hurt() -> void:
	pass

func _on_net_death() -> void:
	health_bar.visible = false

func _play_attack_visual() -> void:
	var visual := get_node_or_null("Visual")
	if visual and visual.has_method("flash_attack"):
		visual.flash_attack()

func apply_knockback(direction: Vector2, force: float) -> void:
	_knockback_velocity = direction.normalized() * force

## Brûlure (Puits de Feu, évolution du rang 5) : dégâts / s du statut "burn" une fois
## sorti du puits (dans le puits, ses propres ticks suffisent).
var _burn_accum: float = 0.0

func _tick_burn(delta: float) -> void:
	if health <= 0.0 or not status_manager.has_status(&"burn"):
		_burn_accum = 0.0
		return
	_burn_accum += delta
	if _burn_accum < 1.0:
		return
	_burn_accum -= 1.0
	if Time.get_ticks_msec() - int(get_meta(&"fire_pit_hit", 0)) < 1100:
		return
	take_damage(status_manager.get_status_value(&"burn"), status_manager.get_status_source(&"burn"))

func _physics_process(delta: float) -> void:
	_physics_move(delta)
	# Toujours dans SA ligne : sans ça, une grosse vague qui apparaît d'un coup se
	# pousse elle-même hors de la carte (retour du test n°1)
	if _lane_rect.has_area():
		position = position.clamp(_lane_rect.position + Vector2.ONE * LANE_EDGE_MARGIN,
			_lane_rect.end - Vector2.ONE * LANE_EDGE_MARGIN)
	net_position = position

func _physics_move(delta: float) -> void:
	if _knockback_velocity.length() > 10.0:
		velocity = _knockback_velocity
		_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, KNOCKBACK_FRICTION * delta)
		move_and_slide()
		return
	else:
		_knockback_velocity = Vector2.ZERO
	if status_manager.has_status(&"stun"):
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var effective_speed := speed * (1.0 - status_manager.get_status_value(&"slow")) \
		* (1.0 + status_manager.get_status_value(&"speed_buff"))
	if status_manager.has_status(&"taunt"):
		# Attiré par le héros qui a lancé le taunt (plusieurs héros par ligne)
		var taunter := status_manager.get_status_source(&"taunt")
		var taunt_target := get_tree().get_first_node_in_group("hero_" + str(taunter))
		if taunt_target and not taunt_target.is_dead:
			velocity = global_position.direction_to(taunt_target.global_position) * effective_speed
			move_and_slide()
			return
	# Priorité de ciblage : héros > tour > base (Siège : tour > héros > base)
	var target_node: Node2D
	if rush_base:
		target_node = null
	elif prioritize_towers:
		target_node = _find_tower_in_aggro_range()
		if target_node == null:
			target_node = _find_hero_in_aggro_range()
	else:
		target_node = _find_hero_in_aggro_range()
		if target_node == null:
			target_node = _find_tower_in_aggro_range()
	if target_node:
		var dist := global_position.distance_to(target_node.global_position)
		if dist > attack_range:
			var target := target_node.global_position + Vector2.from_angle(_slot_angle) * attack_range * 0.85
			velocity = global_position.direction_to(target) * effective_speed
		else:
			velocity = Vector2.ZERO
	elif base_node:
		velocity = global_position.direction_to(base_node.global_position) * effective_speed
	else:
		velocity = Vector2.RIGHT * direction * effective_speed
	move_and_slide()

func _find_hero_in_aggro_range() -> Node2D:
	for body in aggro_area.get_overlapping_bodies():
		if body.is_in_group("hero") and not body.is_dead:
			return body
	return null

func _find_tower_in_aggro_range() -> Node2D:
	if ignore_towers:
		return null
	var nearest: Node2D = null
	var nearest_dist := INF
	for body in aggro_area.get_overlapping_bodies():
		if body.is_in_group(&"towers"):
			var d := global_position.distance_to(body.global_position)
			if d < nearest_dist:
				nearest_dist = d
				nearest = body
	return nearest

## Cibles d'une attaque : les héros au contact, sinon UNE tour au contact.
## Seul point de choix des cibles — aussi utilisé par enemy_animated.gd.
func _get_attack_targets() -> Array[Node2D]:
	var heroes: Array[Node2D] = []
	if rush_base:
		return heroes  # le Coureur n'attaque rien : il ne fait que des dégâts à la base
	var tower: Node2D = null
	for body in attack_area.get_overlapping_bodies():
		if body.is_in_group("hero"):
			heroes.append(body)
		elif tower == null and not ignore_towers and body.is_in_group(&"towers"):
			tower = body
	if tower != null and (heroes.is_empty() or prioritize_towers):
		var only_tower: Array[Node2D] = [tower]
		return only_tower
	return heroes

## Dégâts réellement infligés à une cible (Siège : ×tower_damage_multiplier sur les tours).
func _damage_against(body: Node, base_damage: float) -> float:
	return base_damage * tower_damage_multiplier if body.is_in_group(&"towers") else base_damage

## Visuel provisoire d'un type de vague (en attendant les sprites dédiés) : teinte et
## échelle appliquées au sprite seulement — pas au corps (collisions et portée inchangées).
func apply_variant_visual(tint: Color, visual_scale: float) -> void:
	var sprite := get_node_or_null("AnimatedSprite2D") as CanvasItem
	if sprite == null:
		sprite = get_node_or_null("Visual") as CanvasItem
	if sprite == null:
		return
	sprite.self_modulate = sprite.self_modulate * tint
	if sprite is Node2D:
		(sprite as Node2D).scale *= visual_scale

func take_damage(amount: float, attacker_player_id: int = -1) -> void:
	# Statut "vulnerable" (Tour de Brèche) : dégâts reçus augmentés, toutes sources
	amount *= 1.0 + status_manager.get_status_value(&"vulnerable")
	var absorbed := status_manager.consume_status_value(&"shield", amount)
	amount -= absorbed
	if amount <= 0.0 or health <= 0.0:
		return
	# Stats de fin de partie : dégâts du joueur, et kill pour le dernier à avoir touché
	if attacker_player_id >= 0:
		_last_attacker_id = attacker_player_id
		GameManager.player(attacker_player_id).stats.record_damage(minf(amount, health))
	health -= amount
	health_bar.set_ratio(health / max_health)
	EventBus.damage_dealt.emit(global_position, amount, team_id)
	_flash()
	if health <= 0.0:
		if _last_attacker_id >= 0:
			GameManager.player(_last_attacker_id).stats.record_kill()
		_on_death(attacker_player_id)
		_on_start_death_sequence()

func _on_death(_attacker_player_id: int) -> void:
	pass

## Soin (Chaman) : clampé aux PV max, sans effet sur une unité morte.
func heal(amount: float) -> void:
	if health <= 0.0 or amount <= 0.0:
		return
	health = minf(health + amount, max_health)
	health_bar.set_ratio(health / max_health)

## Virtuel : appelé pour chaque cible touchée par une attaque (Saboteur).
func _on_hit(_body: Node) -> void:
	pass

func _on_start_death_sequence() -> void:
	queue_free()

## Coup reçu : flash blanc-rouge bien visible (retour du test n°1 : impacts peu lisibles).
func _flash() -> void:
	modulate = Color(2.2, 1.4, 1.4, 1.0)
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.18)

## Nœud qui porte la teinte de statut : le sprite s'il existe, sinon l'unité.
func _status_tint_node() -> CanvasItem:
	var sprite := get_node_or_null("AnimatedSprite2D") as CanvasItem
	if sprite == null:
		sprite = get_node_or_null("Visual") as CanvasItem
	return sprite if sprite else self

## Teinte de statut sur le SPRITE (modulate de l'unité reste libre pour les flashs
## d'impact, qui sinon étaient effacés à l'image suivante).
func _update_status_visuals() -> void:
	# Hors hôte, les statuts ne sont connus que par net_status_flags
	var flags := _compute_status_flags() if Network.is_simulation_authority() else net_status_flags
	var tinted := _status_tint_node()
	if flags & STATUS_FLAG_DAMAGE_BUFF:
		tinted.modulate = Color(1.5, 0.55, 0.55, 1.0)  # aura rouge (Appel de la Horde)
	elif flags & STATUS_FLAG_SHIELD:
		tinted.modulate = Color(1.0, 0.85, 0.2, 1.0)
	elif flags & STATUS_FLAG_SLOW:
		tinted.modulate = Color(0.7, 0.8, 1.0, 1.0)
	else:
		tinted.modulate = Color.WHITE
	_stun_label.visible = (flags & STATUS_FLAG_STUN) != 0
	var active: Array[StringName] = []
	for bit in FLAG_ICONS:
		if flags & bit:
			active.append(FLAG_ICONS[bit])
	_status_icons.set_statuses(active)
	# Juste au-dessus de l'ancre des étoiles (placée par les sous-classes)
	_status_icons.position = _stun_label.position + Vector2(8.0, -6.0)

## Dégâts d'une attaque, statuts inclus (damage_buff, attack_debuff).
## Seul point de calcul — aussi utilisé par enemy_animated.gd.
func _compute_attack_damage() -> float:
	var dmg := attack_damage * (1.0 + status_manager.get_status_value(&"damage_buff"))
	if status_manager.has_status(&"attack_debuff"):
		dmg *= (1.0 - status_manager.get_status_value(&"attack_debuff"))
	return dmg

func _on_attack_timer_timeout() -> void:
	if status_manager.has_status(&"stun"):
		return
	var final_damage := _compute_attack_damage()
	var hit := false
	for body in _get_attack_targets():
		body.take_damage(_damage_against(body, final_damage))
		_on_hit(body)
		hit = true
	if hit:
		net_attack_count += 1
		_play_attack_visual()
