extends CharacterBody2D

signal archetype_loaded(arch: HeroArchetype)
signal hero_attacked
signal hero_took_damage
signal spell_cast(slot_index: int)  # didacticiel : « lance ton sort »

@export var respawn_time: float = 5.0

@onready var attack_area: Area2D = $AttackArea
@onready var attack_timer: Timer = $AttackTimer
@onready var respawn_timer: Timer = $RespawnTimer
@onready var visual: ColorRect = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var health_bar: Node2D = $HealthBar

var player_id: int = 0
## Équipe = ligne défendue (plusieurs héros par ligne, Phase 22). Posé par TeamLine.
var team_id: int = 0
## Coin haut-gauche de la ligne dans le monde partagé (les lignes sont empilées).
var lane_origin: Vector2 = Vector2.ZERO
## Périphérique qui contrôle ce héros sur CE PC (MatchConfig.Device), -1 = personne
## (héros d'un joueur distant). Calculé au _ready depuis la MatchConfig.
var _device: int = -1
var health: float = 50.0
var max_health: float = 50.0
var speed: float = 90.0
var attack_damage: float = 5.0
var attack_cooldown: float = 1.0
var attack_range: float = 120.0
var armor: float = 0.0
var is_dead: bool = false
var spawn_position: Vector2
var lane_bounds: Vector2 = Vector2(LaneConstants.LANE_WIDTH, LaneConstants.LANE_HEIGHT)
var archetype: HeroArchetype:
	set(v):
		archetype = v
		archetype_loaded.emit(v)
		if is_node_ready():
			_recalculate_base_stats()
			if Network.is_simulation_authority():  # auto-attaques : hôte seulement
				attack_timer.start()

var status_manager: StatusEffectManager
# Réseau (B3b), répliqués de l'hôte vers les autres PC (HostSync) : statuts actifs
# {id: valeur} et compteur d'auto-attaques (déclenche l'animation)
var net_statuses: Dictionary = {}
var net_attack_count: int = 0
var _net_last_attack_count: int = 0
var _net_last_health: float = 50.0
var _net_last_max_health: float = 50.0
var _was_dead: bool = false  # en ligne, chez le propriétaire : détecte le respawn
var _identity_nodes: Array[CanvasItem] = []  # pseudo (masqué à la mort)
var _spell_timers: Array[Timer] = []
var _cast_handlers: Dictionary = {}
var _passive_handlers: Dictionary = {}
var _zone_spell_ids: Array[StringName] = []
var _tower_spell_ids: Array[StringName] = []
# Tours posées par ce héros : spell_id → Tower (1 par type, cf. SPELLBOOK Fortify)
var _towers: Dictionary = {}
var _zone_indicator_colors: Dictionary = {}
var _pending_zone_slot: int = -1
var _zone_indicator: Node2D = null
## Tours posables sur les 2/3 de la ligne côté base (SPELLBOOK.md Fortify)
const TOWER_ZONE_RATIO: float = 2.0 / 3.0
## Taille du Mortier (tour géante) par rapport à une tour normale
const MORTAR_VISUAL_SCALE: float = 1.5
var _tower_zone: ColorRect = null  # voile de la zone autorisée (placement)
# Lisibilité de l'auto-attaque (retours du test n°1), sur le PC du joueur seulement :
# anneau de portée autour du héros + marqueur sur la cible visée
var _range_ring: Line2D = null
var _aura_ring: Line2D = null  # zone de l'aura du Moine, visible par tous
const AURA_RING_COLOR := Color(0.78, 0.5, 1.0, 0.3)
var _target_marker: Polygon2D = null
## Héros "Distance" (portée ≥) : projectile visible à chaque auto-attaque
const RANGED_ATTACK_RANGE: float = 150.0
var _on_base: bool = false
## Sur sa base, chez tous les PC (posé par Base) : effet de soin tant que PV < max
var near_base: bool = false
var _base_heal_fx: AnimatedSprite2D = null
## Sphère de protection (Forteresse = invulnérable, Ange Gardien), chez tous les PC
var _ward_fx: AnimatedSprite2D = null
var _status_icons: StatusIcons = null
const HERO_STATUS_IDS: Array[StringName] = [&"slow", &"silence", &"shield", &"damage_buff",
	&"attack_speed_buff", &"lifesteal"]
var _shield_accumulated: float = 0.0
var _shield_timer: Timer = null
var _retribution_radius: float = 0.0
var _retribution_stun: float = 0.0  # évolution Nova : étourdissement de l'explosion
# Évolutions (rang 5) liées au temps
var _taunt_spell: SpellData = null  # Riposte / Rempart actifs jusqu'à _taunt_until (ms)
var _taunt_until: int = 0
var _charge_second_until: int = 0  # Élan : 2e charge possible jusqu'à (ms), 0 = non
var _attack_shape: CircleShape2D
var _stun_label: Label
var _frost_hit_count: int = 0
var _attack_target: Node2D = null  # cible actuelle de l'auto-attaque (focus)
# Rayon Ardent (ulti DPS, canalisé)
var _ray_line: Node2D = null  # pivot orienté comme le héros, porte le faisceau
var _ray_beam: AnimatedSprite2D = null

## Largeur visible du cristal (px) dans son image de 64 : sert à caler l'échelle du
## faisceau sur la largeur de dégâts du sort.
const RAY_CRYSTAL_WIDTH: float = 40.0
const RAY_CRYSTAL_LENGTH: float = 80.0  # hauteur visible du cristal dans son image de 96
var _ray_time_left: float = 0.0
var _ray_tick_left: float = 0.0
var _ray_damage_per_tick: float = 0.0
var _ray_length: float = 0.0
var _ray_width: float = 0.0
const RAY_TICK: float = 0.25
## Vitesse du fantôme de placement à la manette (stick à fond), en px/s
const PAD_GHOST_SPEED: float = 450.0
# Colosse (ulti Tank, transformation temporaire)
var _colossus_timer: Timer
var _colossus_health_bonus: float = 0.0  # ratio de PV max en plus, 0 = inactif
var _colossus_knockback: float = 0.0

func _ready() -> void:
	_device = PlayerInput.device_of(player_id)
	var cs := $AttackArea/CollisionShape2D as CollisionShape2D
	if cs and cs.shape is CircleShape2D:
		# Copie propre au héros : la forme de hero.tscn est PARTAGÉE par toutes les
		# instances — chez l'hôte (qui simule tous les héros), le dernier à recalculer ses
		# stats imposait sa portée aux autres (archer à 60 px en multi).
		cs.shape = cs.shape.duplicate()
		_attack_shape = cs.shape as CircleShape2D
	spawn_position = global_position
	health_bar.set_ratio(1.0)
	attack_timer.timeout.connect(_on_attack_timer_timeout)
	respawn_timer.wait_time = respawn_time
	respawn_timer.timeout.connect(_on_respawn_timer_timeout)
	EventBus.hero_leveled_up.connect(_on_hero_leveled_up)
	status_manager = StatusEffectManager.new()
	add_child(status_manager)
	_stun_label = Label.new()
	# Toujours dessiné au-dessus des monstres et des tours de sa ligne (lisibilité)
	z_index = 1
	# Étourdi : étoiles animées (SpriteFx) au-dessus du pseudo (le Label sert d'ancre)
	_stun_label.position = Vector2(-8.0, -86.0)
	var stars := SpriteFx.make_loop(&"stun_stars", 1.2)
	stars.position = Vector2(8.0, 8.0)
	_stun_label.add_child(stars)
	# Soin sur la base : petits cœurs en boucle, discrets
	_base_heal_fx = SpriteFx.make_loop(&"heal", 1.2)
	_base_heal_fx.position = Vector2(0.0, -10.0)
	_base_heal_fx.modulate.a = 0.9
	_base_heal_fx.visible = false
	add_child(_base_heal_fx)
	_ward_fx = SpriteFx.make_loop(&"ward_sphere", 1.15)
	_ward_fx.position = Vector2(0.0, -12.0)
	_ward_fx.modulate.a = 0.8
	_ward_fx.visible = false
	add_child(_ward_fx)
	_status_icons = StatusIcons.new()
	_status_icons.position = Vector2(0.0, -104.0)  # au-dessus du pseudo et des étoiles
	add_child(_status_icons)
	_add_underlay.call_deferred()  # team_id posé par la ligne après l'instanciation
	_stun_label.visible = false
	add_child(_stun_label)
	_colossus_timer = Timer.new()
	_colossus_timer.one_shot = true
	_colossus_timer.timeout.connect(_end_colossus)
	add_child(_colossus_timer)
	# 4 slots actifs + slot ulti (index SpellBook.ULTI_SLOT)
	for i in SpellBook.ACTIVE_SLOT_COUNT + 1:
		var t := Timer.new()
		t.one_shot = true
		add_child(t)
		_spell_timers.append(t)
	_cast_handlers = {
		&"dps_fireball": _cast_fireball,
		&"dps_chain_lightning": _cast_chain_lightning,
		&"dps_fire_pit": _cast_fire_pit,
		&"dps_execute": _cast_execute,
		&"tank_taunt": _cast_taunt,
		&"tank_charge": _cast_charge,
		&"tank_stun_field": _cast_stun_field,
		&"heal_flash_heal": _cast_flash_heal,
		&"heal_sanctuary": _cast_sanctuary,
		&"heal_life_drain": _cast_life_drain,
		&"heal_retribution_shield": _cast_retribution_shield,
		&"assist_slow_field": _cast_slow_field,
		&"ulti_meteor_strike": _cast_meteor_strike,
		&"ulti_frenzy": _cast_frenzy,
		&"ulti_burning_ray": _cast_burning_ray,
		&"ulti_earthquake": _cast_earthquake,
		&"ulti_fortress": _cast_fortress,
		&"ulti_colossus": _cast_colossus,
		&"ulti_mass_heal": _cast_mass_heal,
		&"ulti_guardian_angel": _cast_guardian_angel,
		&"ulti_fountain_of_life": _cast_fountain_of_life,
		&"ulti_war_cry": _cast_war_cry,
		&"ulti_horde_call": _cast_horde_call,
		&"ulti_gold_fever": _cast_gold_fever,
		&"fortify_archer_tower": _cast_archer_tower,
		&"fortify_frost_tower": _cast_frost_tower,
		&"fortify_breach_tower": _cast_breach_tower,
		&"ulti_wall": _cast_wall,
		&"ulti_bastion": _cast_bastion,
		&"ulti_mortar": _cast_mortar,
	}
	_tower_spell_ids = [&"fortify_archer_tower", &"fortify_frost_tower", &"fortify_breach_tower", &"ulti_mortar"]
	_passive_handlers = {
		&"tank_iron_skin": _passive_iron_skin,
	}
	# Sorts posés au sol (zones + tours) : smartcast / indicateur de placement
	_zone_spell_ids = [&"assist_slow_field", &"dps_fire_pit", &"tank_stun_field", &"heal_sanctuary", &"ulti_meteor_strike", &"ulti_fountain_of_life"]
	_zone_spell_ids.append_array(_tower_spell_ids)
	_zone_indicator_colors = {
		&"assist_slow_field": Color(0.3, 0.6, 1.0, 0.25),
		&"dps_fire_pit": Color(1.0, 0.4, 0.1, 0.25),
		&"tank_stun_field": Color(0.6, 0.2, 1.0, 0.25),
		&"heal_sanctuary": Color(0.2, 0.9, 0.3, 0.25),
		&"ulti_meteor_strike": Color(1.0, 0.3, 0.1, 0.25),
		&"ulti_fountain_of_life": Color(0.3, 1.0, 0.6, 0.25),
		&"fortify_archer_tower": Color(0.9, 0.75, 0.3, 0.2),
		&"fortify_frost_tower": Color(0.5, 0.8, 1.0, 0.2),
		&"fortify_breach_tower": Color(0.8, 0.3, 0.9, 0.2),
		&"ulti_mortar": Color(0.85, 0.35, 0.2, 0.15),
	}
	_setup_network()
	_build_identity_markers()
	_build_attack_feedback()

## Repère d'identité : pseudo aux couleurs de l'équipe (TeamState.TEAM_COLORS) au-dessus
## de la barre de vie — distingue deux héros identiques.
func _build_identity_markers() -> void:
	var team_color := TeamState.color_of(team_id)
	var name_label := Label.new()
	name_label.text = Network.player_names.get(player_id, "J%d" % (player_id + 1))
	name_label.position = Vector2(-50.0, -68.0)  # au-dessus de la barre de vie (-50)
	name_label.size = Vector2(100.0, 16.0)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 11)
	name_label.add_theme_color_override("font_color", team_color.lightened(0.3))
	name_label.add_theme_color_override("font_outline_color", Color.BLACK)
	name_label.add_theme_constant_override("outline_size", 3)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_label)
	_identity_nodes.append(name_label)

const RING_ALPHA_IDLE: float = 0.12
const RING_ALPHA_ACTIVE: float = 0.35

## Auto-attaque lisible (PC du joueur seulement) : anneau de portée discret, plus vif
## quand un monstre est à portée, et marqueur au-dessus de la cible visée (même règle
## que l'hôte : le monstre à portée avec le moins de PV).
func _build_attack_feedback() -> void:
	if not _is_local():
		return
	var layer := PlayerInput.private_visibility_layer(player_id)
	_range_ring = Line2D.new()
	_range_ring.width = 1.5
	_range_ring.closed = true
	_range_ring.default_color = Color(1.0, 1.0, 1.0, RING_ALPHA_IDLE)
	_range_ring.visibility_layer = layer
	add_child(_range_ring)
	_update_range_ring()
	_target_marker = Polygon2D.new()
	_target_marker.polygon = PackedVector2Array([Vector2(-6.0, -9.0), Vector2(6.0, -9.0), Vector2(0.0, 0.0)])
	_target_marker.color = Color(1.0, 0.85, 0.2, 0.9)
	_target_marker.visibility_layer = layer
	_target_marker.visible = false
	get_parent().add_child.call_deferred(_target_marker)  # dans la ligne : la cible peut disparaître

func _update_range_ring() -> void:
	if _range_ring == null:
		return
	var points := PackedVector2Array()
	for i in 48:
		points.append(Vector2.from_angle(TAU * i / 48.0) * attack_range)
	_range_ring.points = points

## Aura du Moine : cercle violet discret à sa portée d'attaque, chez tous les PC
## (caché à la mort avec le pseudo, via _identity_nodes).
func _update_aura_ring() -> void:
	if archetype == null or archetype.aura_attack_speed <= 0.0:
		if _aura_ring:
			_aura_ring.queue_free()
			_identity_nodes.erase(_aura_ring)
			_aura_ring = null
		return
	if _aura_ring == null:
		_aura_ring = Line2D.new()
		_aura_ring.width = 2.0
		_aura_ring.closed = true
		_aura_ring.default_color = AURA_RING_COLOR
		_aura_ring.z_index = -1  # sous le héros
		add_child(_aura_ring)
		_identity_nodes.append(_aura_ring)
	var points := PackedVector2Array()
	for i in 48:
		points.append(Vector2.from_angle(TAU * i / 48.0) * attack_range)
	_aura_ring.points = points

func _update_attack_feedback() -> void:
	var target: Node2D = null if is_dead else _pick_attack_target()
	# Options (menu principal / Échap) : chaque aide peut être masquée, effet immédiat
	_range_ring.visible = not is_dead and (GameSettings.show_range_ring or GameSettings.force_attack_feedback)
	_range_ring.default_color.a = RING_ALPHA_ACTIVE if target else RING_ALPHA_IDLE
	if is_instance_valid(_target_marker):
		_target_marker.visible = target != null and (GameSettings.show_target_marker or GameSettings.force_attack_feedback)
		if target:
			# Pointe juste au-dessus de la barre de vie de la cible (taille variable selon le
			# monstre), jamais dessus
			var bar := target.get("health_bar") as Node2D
			var top := bar.global_position.y if bar else target.global_position.y - 30.0
			if target.has_signal(&"spell_cast"):
				top -= 18.0  # héros adverse : au-dessus de son pseudo (posé sur la barre)
			_target_marker.global_position = Vector2(target.global_position.x, top - 4.0)

func _exit_tree() -> void:
	if is_instance_valid(_target_marker):
		_target_marker.queue_free()
	_hide_tower_zone()

# --- Réseau (Phase 23 B3a) ---

## En ligne, deux synchroniseurs :
## - OwnerSync (autorité = PC du joueur) : position, vitesse (animations), visée ;
## - HostSync (autorité = hôte) : PV, PV max, mort, statuts, auto-attaques.
## Hors hôte, pas d'auto-attaque ni de sort exécuté (la simulation tourne chez l'hôte) :
## le propriétaire envoie ses lancers à l'hôte (_request_cast), qui lui renvoie les
## recharges (_net_cooldown). Les effets visuels passent par NetFx.
func _setup_network() -> void:
	if not Network.is_online():
		return
	add_child(Network.make_synchronizer(
		[".:position", ".:velocity", "Visual:rotation"],
		Network.peer_of_player(player_id), 0.033, "OwnerSync"))
	add_child(Network.make_synchronizer(
		[".:health", ".:max_health", ".:is_dead", ".:net_statuses", ".:net_attack_count"],
		1, 0.05, "HostSync"))
	if not Network.is_simulation_authority():
		attack_timer.stop()
		attack_timer.autostart = false

## Le joueur propriétaire annonce son archétype à tous les PC (sprite + stats).
@rpc("any_peer", "call_local", "reliable")
func net_set_archetype(arch_id: StringName) -> void:
	var arch := HeroLibrary.get_by_id(arch_id)
	if arch:
		archetype = arch

## Hors hôte : PV, mort, statuts et attaques viennent de l'hôte → barre de vie,
## visibilité, HUD (hero_health_changed), flash / chiffres de dégâts et animations
## suivent. Chez le propriétaire, au respawn (mort → vivant), retour au point
## d'apparition (c'est lui qui a l'autorité sur la position).
func _sync_from_host_state() -> void:
	status_manager.import_values(net_statuses)
	if health < _net_last_health - 0.01 and not is_dead:
		EventBus.damage_dealt.emit(global_position, _net_last_health - health, team_id)
		_flash()
		hero_took_damage.emit()
	if not is_equal_approx(health, _net_last_health) or not is_equal_approx(max_health, _net_last_max_health):
		EventBus.hero_health_changed.emit(player_id, health, max_health)
	_net_last_health = health
	_net_last_max_health = max_health
	if net_attack_count != _net_last_attack_count:
		_net_last_attack_count = net_attack_count
		hero_attacked.emit()
	health_bar.set_ratio(health / max_health if max_health > 0.0 else 1.0)
	visual.visible = not is_dead
	health_bar.visible = not is_dead
	if is_dead and _ray_time_left > 0.0:
		_stop_burning_ray()
	if _is_local() and _was_dead and not is_dead:
		global_position = spawn_position
	_was_dead = is_dead

func _on_hero_leveled_up(pid: int, _new_level: int) -> void:
	if pid == player_id:
		_recalculate_base_stats()

func _recalculate_base_stats() -> void:
	if archetype == null:
		return
	var lvl_bonus := GameManager.player(player_id).hero_level - 1
	var new_max_health := (archetype.base_health + archetype.health_per_level * lvl_bonus) * (1.0 + _colossus_health_bonus)
	var ratio := health / max_health if max_health > 0.0 else 1.0
	max_health = new_max_health
	health = clamp(new_max_health * ratio, 1.0, new_max_health)
	armor = archetype.base_armor + archetype.armor_per_level * lvl_bonus
	attack_damage = archetype.base_attack_damage + archetype.attack_damage_per_level * lvl_bonus
	var attack_speed := archetype.base_attack_speed + archetype.attack_speed_per_level * lvl_bonus
	attack_cooldown = 1.0 / maxf(attack_speed, 0.01)
	speed = archetype.base_move_speed + archetype.move_speed_per_level * lvl_bonus
	attack_range = archetype.base_attack_range + archetype.attack_range_per_level * lvl_bonus
	attack_timer.wait_time = attack_cooldown
	if _attack_shape:
		_attack_shape.radius = attack_range
	_update_range_ring()
	_update_aura_ring()
	_apply_passive_bonuses()
	health_bar.set_ratio(health / max_health)
	EventBus.hero_health_changed.emit(player_id, health, max_health)

func _apply_passive_bonuses() -> void:
	for spell in GameManager.player(player_id).spell_book.active_spells:
		if spell == null or not spell.is_passive:
			continue
		if _passive_handlers.has(spell.id):
			_passive_handlers[spell.id].call(spell)

func _process(delta: float) -> void:
	_update_status_visuals()
	for n in _identity_nodes:
		n.visible = not is_dead
	if not Network.is_simulation_authority():
		_sync_from_host_state()
	elif Network.is_online():
		net_statuses = status_manager.export_values()
	if _range_ring:
		_update_attack_feedback()
	# Sort bloqué (Saboteur, appliqué chez l'hôte) pendant le placement : on annule
	if _pending_zone_slot >= 0 and _pending_zone_slot == get_silenced_slot():
		_destroy_zone_indicator()
	if _base_heal_fx:
		_base_heal_fx.visible = near_base and not is_dead and health < max_health - 0.01
	if _on_base and not is_dead and health < max_health:
		health = minf(health + max_health * 0.05 * delta, max_health)
		health_bar.set_ratio(health / max_health)
		EventBus.hero_health_changed.emit(player_id, health, max_health)
	if _pending_zone_slot >= 0 and is_instance_valid(_zone_indicator):
		var sb := GameManager.player(player_id).spell_book
		var spell: SpellData = sb.get_spell_in_slot(_pending_zone_slot)
		var target_pos: Vector2
		if not _uses_pad():
			target_pos = get_global_mouse_position()
		else:
			# Manette : le stick DÉPLACE le fantôme (vitesse ∝ inclinaison) ; relâcher le
			# laisse sur place (avant : position = héros + stick → retour au centre).
			var aim := Input.get_vector("p2_aim_left", "p2_aim_right", "p2_aim_up", "p2_aim_down")
			target_pos = _zone_indicator.global_position + aim * PAD_GHOST_SPEED * delta
		_zone_indicator.global_position = _clamp_cast_position(spell, target_pos)
		_zone_indicator.valid = _is_valid_cast_position(spell, _zone_indicator.global_position)
	if _ray_time_left > 0.0:
		_update_burning_ray(delta)
	# (Zoom caméra : géré par PlayerView depuis la Phase 22)

func _physics_process(_delta: float) -> void:
	# Héros d'un autre PC (en ligne) : sa position / vitesse / visée arrivent par
	# OwnerSync, on ne le déplace pas ici.
	if not _is_local():
		return
	if is_dead:
		velocity = Vector2.ZERO
		return
	if status_manager.has_status(&"stun"):
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var effective_speed := speed * (1.0 - status_manager.get_status_value(&"slow"))
	var input_vector := Vector2.ZERO
	if _is_local():  # un héros distant (réseau) ne lit pas les entrées de ce PC
		var prefix := _input_prefix()
		input_vector = Input.get_vector(
			prefix + "move_left", prefix + "move_right",
			prefix + "move_up", prefix + "move_down"
		)
	velocity = input_vector * effective_speed
	if _ray_time_left > 0.0:
		velocity = Vector2.ZERO  # Rayon Ardent : immobile mais peut tourner
	move_and_slide()
	# Bornes de SA ligne (la TeamLine est à l'origine du monde, son contenu est décalé)
	position.x = clamp(position.x, lane_origin.x, lane_origin.x + lane_bounds.x)
	position.y = clamp(position.y, lane_origin.y, lane_origin.y + lane_bounds.y)
	if _uses_pad():
		var aim := Input.get_vector("p2_aim_left", "p2_aim_right", "p2_aim_up", "p2_aim_down")
		if aim.length_squared() > 0.01:
			visual.rotation = aim.angle()
	elif _is_local():
		visual.rotation = global_position.direction_to(get_global_mouse_position()).angle()

# --- Périphérique (PlayerInput, calculé une fois au _ready) ---

func _is_local() -> bool:
	return _device != -1

func _uses_pad() -> bool:
	return _device == MatchConfig.Device.GAMEPAD

func _uses_kbm() -> bool:
	return _device == MatchConfig.Device.KEYBOARD_MOUSE

func _input_prefix() -> String:
	return "p2_" if _uses_pad() else ""

func _unhandled_input(event: InputEvent) -> void:
	if not _is_local():
		return
	if _pending_zone_slot >= 0:
		if _uses_kbm() and event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			_destroy_zone_indicator()
			get_viewport().set_input_as_handled()
			return
		if _uses_pad() and event.is_action_pressed("p2_modifier"):
			_destroy_zone_indicator()
			return
	if is_dead:
		return
	if status_manager.has_status(&"stun"):
		return
	if _uses_kbm() and event is InputEventKey and Input.is_key_pressed(KEY_CTRL):
		return
	if _uses_pad() and (Input.is_action_pressed("p2_modifier") or Input.is_action_pressed("p2_wheel_open")):
		return
	var prefix := _input_prefix()
	if event.is_action_pressed(prefix + "spell_1"):
		_try_cast_slot(0)
	elif event.is_action_pressed(prefix + "spell_2"):
		_try_cast_slot(1)
	elif event.is_action_pressed(prefix + "spell_3"):
		_try_cast_slot(2)
	elif event.is_action_pressed(prefix + "spell_4"):
		_try_cast_slot(3)
	elif event.is_action_pressed(prefix + "ulti"):
		_try_cast_slot(SpellBook.ULTI_SLOT)

## Entrée du joueur (PC du propriétaire) : vérifications côté interface, placement
## des sorts au sol, puis _request_cast.
func _try_cast_slot(slot_index: int) -> void:
	var sb := GameManager.player(player_id).spell_book
	var spell: SpellData = sb.get_spell_in_slot(slot_index)
	if spell == null or spell.is_passive:
		return
	if slot_index == get_silenced_slot():
		return  # bloqué par un Saboteur
	if _zone_spell_ids.has(spell.id):
		_handle_zone_cast(spell, slot_index)
		return
	# Non-zone: cancel any pending indicator if changing slot
	if _pending_zone_slot >= 0:
		_destroy_zone_indicator()
	if not _spell_timers[slot_index].is_stopped():
		return
	_request_cast(slot_index, global_position)

## Lance le sort : directement chez l'hôte / hors ligne, sinon demande à l'hôte
## (avec la visée du moment : la synchro continue peut avoir un léger retard).
func _request_cast(slot_index: int, cast_pos: Vector2) -> void:
	if Network.is_simulation_authority():
		_execute_cast(slot_index, cast_pos)
	else:
		_net_request_cast.rpc_id(1, slot_index, cast_pos, visual.rotation)

@rpc("any_peer", "reliable")
func _net_request_cast(slot_index: int, cast_pos: Vector2, aim: float) -> void:
	if not Network.is_simulation_authority() or not Network.sender_controls(player_id):
		return
	visual.rotation = aim
	_execute_cast(slot_index, cast_pos)

## Exécution (hôte / hors ligne) : l'hôte revérifie tout avant d'appliquer le sort.
func _execute_cast(slot_index: int, cast_pos: Vector2) -> void:
	if is_dead or status_manager.has_status(&"stun"):
		return
	var spell: SpellData = GameManager.player(player_id).spell_book.get_spell_in_slot(slot_index)
	if spell == null or spell.is_passive or not _cast_handlers.has(spell.id):
		return
	if slot_index == get_silenced_slot() or not _spell_timers[slot_index].is_stopped():
		return
	if _zone_spell_ids.has(spell.id):
		if not _is_valid_cast_position(spell, cast_pos):
			return
		_cast_handlers[spell.id].call(spell, slot_index, cast_pos)
		return
	if spell.cast_range > 0.0 and not _find_nearest_in_range(spell.cast_range):
		return
	_cast_handlers[spell.id].call(spell, slot_index)

## Recharge d'un slot. Chez l'hôte, pour un héros distant, le propriétaire reçoit
## aussi la recharge (affichage de la SpellBar, pas de lancer pendant la recharge).
func _start_cooldown(slot_index: int, duration: float) -> void:
	_spell_timers[slot_index].start(duration)
	spell_cast.emit(slot_index)
	if Network.is_online() and not _is_local():
		_net_cooldown.rpc_id(Network.peer_of_player(player_id), slot_index, duration)

@rpc("authority", "reliable")
func _net_cooldown(slot_index: int, duration: float) -> void:
	_spell_timers[slot_index].start(duration)

## Saboteur : bloque un sort actif au hasard (slots 1-4, jamais l'ulti ni un passif).
## Non cumulable : renvoie false si un sort est déjà bloqué ou s'il n'y a rien à bloquer.
## Statut "silence", valeur = index du slot bloqué.
func silence_random_spell(duration: float) -> bool:
	if is_dead or status_manager.has_status(&"silence"):
		return false
	var sb := GameManager.player(player_id).spell_book
	var candidates: Array[int] = []
	for i in SpellBook.ACTIVE_SLOT_COUNT:
		var s: SpellData = sb.active_spells[i]
		if s != null and not s.is_passive:
			candidates.append(i)
	if candidates.is_empty():
		return false
	var slot: int = candidates.pick_random()
	status_manager.apply_status(&"silence", duration, float(slot))
	if _pending_zone_slot == slot:
		_destroy_zone_indicator()
	return true

## Index du slot bloqué par un Saboteur, ou -1.
func get_silenced_slot() -> int:
	if not status_manager.has_status(&"silence"):
		return -1
	return int(status_manager.get_status_value(&"silence"))

func _handle_zone_cast(spell: SpellData, slot_index: int) -> void:
	if not _spell_timers[slot_index].is_stopped():
		return
	var use_smartcast := _uses_kbm() and GameSettings.smartcast
	if use_smartcast:
		var cast_pos := _clamp_cast_position(spell, get_global_mouse_position())
		if not _is_valid_cast_position(spell, cast_pos):
			# Emplacement interdit : rien n'est posé, pas de cooldown, bref signal rouge
			# + la zone autorisée s'affiche un instant (vus par ce joueur seulement)
			NetFx.spawn_nova(get_parent(), cast_pos, 30.0, Color(1.0, 0.15, 0.15))
			_show_tower_zone(1.2)
			return
		_request_cast(slot_index, cast_pos)
	elif _pending_zone_slot == slot_index:
		var cast_pos := _zone_indicator.global_position if is_instance_valid(_zone_indicator) else global_position
		if not _is_valid_cast_position(spell, cast_pos):
			return  # fantôme rouge : on reste en mode placement, pas de cooldown
		_destroy_zone_indicator()
		_request_cast(slot_index, cast_pos)
	else:
		_destroy_zone_indicator()
		_pending_zone_slot = slot_index
		_create_zone_indicator(spell)

func _create_zone_indicator(spell: SpellData) -> void:
	var ind: Node2D = preload("res://scripts/ui/zone_indicator.gd").new()
	# Visible uniquement dans la vue de ce joueur (écran partagé : monde commun)
	ind.visibility_layer = PlayerInput.private_visibility_layer(player_id)
	# Zones : "radius" ; tours : "range" (portée de la tour) — au rang actuel, comme le sort
	var key := "radius" if spell.base_values.has("radius") else "range"
	ind.radius = SpellLibrary.get_value(spell, key, -1, self) if spell.base_values.has(key) else 60.0
	ind.color = _zone_indicator_colors.get(spell.id, Color(1.0, 1.0, 1.0, 0.25))
	ind.global_position = _clamp_cast_position(
		spell, get_global_mouse_position() if _uses_kbm() else global_position
	)
	if _tower_spell_ids.has(spell.id):
		# Tours : la tour elle-même en fantôme (rouge si l'emplacement est interdit)
		var ghost := Tower.make_sprite(spell.id, MORTAR_VISUAL_SCALE if spell.id == &"ulti_mortar" else 1.0)
		if ghost:
			ghost.visibility_layer = ind.visibility_layer
			ind.add_child(ghost)
			ind.ghost = ghost
	get_parent().add_child(ind)
	_zone_indicator = ind
	if _tower_spell_ids.has(spell.id):
		_show_tower_zone()

func _destroy_zone_indicator() -> void:
	if is_instance_valid(_zone_indicator):
		_zone_indicator.queue_free()
	_zone_indicator = null
	_pending_zone_slot = -1
	_hide_tower_zone()

## Position de cast d'un sort posé : clampée à cast_range uniquement. La validité de
## l'emplacement (tours) est vérifiée à part : pas de recalage automatique.
func _clamp_cast_position(spell: SpellData, target_pos: Vector2) -> Vector2:
	return _clamp_to_range(target_pos, spell.cast_range)

## Tours : seulement dans les 2/3 de SA ligne côté base (pas au spawn ennemi), et
## dans la ligne. Les autres sorts posés sont valides partout dans leur portée.
func _is_valid_cast_position(spell: SpellData, pos: Vector2) -> bool:
	if not _tower_spell_ids.has(spell.id):
		return true
	return _tower_zone_rect().has_point(pos)

## Zone de pose des tours (SPELLBOOK.md Fortify : 2/3 de la ligne côté base).
func _tower_zone_rect() -> Rect2:
	var start_x := lane_bounds.x * (1.0 - TOWER_ZONE_RATIO)
	return Rect2(lane_origin + Vector2(start_x, 0.0),
		Vector2(lane_bounds.x - start_x, lane_bounds.y))

## Voile vert sur la zone de pose des tours, vu par ce joueur seulement. fade > 0 : il
## s'efface tout seul (smartcast refusé) ; sinon il reste jusqu'à _destroy_zone_indicator.
func _show_tower_zone(fade: float = 0.0) -> void:
	_hide_tower_zone()
	var rect := _tower_zone_rect()
	var zone := ColorRect.new()
	zone.color = Color(0.3, 1.0, 0.4, 0.08)
	zone.position = rect.position
	zone.size = rect.size
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.visibility_layer = PlayerInput.private_visibility_layer(player_id)
	var edge := ColorRect.new()  # limite côté spawn, bien visible
	edge.color = Color(0.3, 1.0, 0.4, 0.5)
	edge.size = Vector2(3.0, rect.size.y)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.visibility_layer = zone.visibility_layer
	zone.add_child(edge)
	get_parent().add_child(zone)
	_tower_zone = zone
	if fade > 0.0:
		var t := zone.create_tween()
		t.tween_property(zone, "modulate:a", 0.0, fade)
		t.tween_callback(zone.queue_free)

func _hide_tower_zone() -> void:
	if is_instance_valid(_tower_zone):
		_tower_zone.queue_free()
	_tower_zone = null

func _clamp_to_range(target_pos: Vector2, max_range: float) -> Vector2:
	if max_range <= 0.0:
		return target_pos
	var d := global_position.distance_to(target_pos)
	if d > max_range:
		return global_position + global_position.direction_to(target_pos) * max_range
	return target_pos

## Ennemis de vague + unités envoyées présents dans la ligne de CE héros
## (monstre.team_id = ligne). Les groupes sont globaux au SceneTree : sans ce filtre,
## un sort ciblant par distance pourrait viser une autre ligne.
func get_lane_hostiles() -> Array[Node2D]:
	var result: Array[Node2D] = []
	for grp in [&"enemies", &"player_units"]:
		for body in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(body) and body.get("team_id") == team_id:
				result.append(body)
	return result

func _find_nearest_in_range(range: float) -> Node2D:
	var nearest: Node2D = null
	var nearest_dist := INF
	for body in get_lane_hostiles():
		var d := global_position.distance_to(body.global_position)
		if d <= range and d < nearest_dist:
			nearest_dist = d
			nearest = body
	return nearest

func _cast_slow_field(spell: SpellData, slot_index: int, cast_pos: Vector2) -> void:
	var slow_pct := SpellLibrary.get_value(spell, "slow_percent", -1, self)
	var swamp := SpellEvolutions.param(spell, "vulnerability")  # évolution Marécage
	var pid := player_id
	ZoneFactory.spawn_persistent_zone(
		get_parent(), cast_pos,
		SpellLibrary.get_value(spell, "radius"),
		SpellLibrary.get_value(spell, "duration"),
		0.5,
		[&"enemies", &"player_units"],
		player_id,
		Color(0.3, 0.6, 1.0, 0.3),
		&"frost",
		func(body: Node) -> void:
			body.status_manager.apply_status(&"slow", 0.6, slow_pct, pid)
			if swamp > 0.0:
				body.status_manager.apply_status(&"vulnerable", 0.6, swamp, pid)
	)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _cast_execute(spell: SpellData, slot_index: int) -> void:
	var target := _find_nearest_in_range(spell.cast_range)
	if not target:
		return
	var dmg := SpellLibrary.get_value(spell, "damage", -1, self) + attack_damage * 0.3
	var threshold: float = spell.base_values["execute_threshold"]
	var multiplier: float = spell.base_values["execute_multiplier"]
	var unit := target as BaseUnit
	if unit:
		# + % des PV manquants (suit les monstres de fin de partie, SPELLBOOK.md)
		dmg += maxf(unit.max_health - unit.health, 0.0) * SpellLibrary.get_value(spell, "missing_health_ratio")
		if unit.health / unit.max_health < threshold:
			dmg *= multiplier
	NetFx.flash(target, Color(2.0, 0.1, 0.1, 1.0), 0.2)
	var target_pos := target.global_position
	_fx(&"skull_smoke", target_pos + Vector2(0.0, -12.0), 2.0)
	target.take_damage(dmg, player_id)
	var killed := not is_instance_valid(target) or float(target.get("health")) <= 0.0
	if killed and SpellEvolutions.has(spell, &"execute_harvest"):
		var radius := SpellEvolutions.param(spell, "radius")
		for body in get_lane_hostiles():
			if body != target and target_pos.distance_to(body.global_position) <= radius:
				body.take_damage(dmg * SpellEvolutions.param(spell, "ratio"), player_id)
		_spawn_nova_fx(target_pos, radius, Color(0.9, 0.15, 0.15))
	if killed and SpellEvolutions.has(spell, &"execute_chain"):
		_start_cooldown(slot_index, SpellEvolutions.param(spell, "cooldown"))
		return
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _cast_fire_pit(spell: SpellData, slot_index: int, cast_pos: Vector2) -> void:
	var dmg := SpellLibrary.get_value(spell, "damage_per_tick", -1, self)
	var burn := SpellEvolutions.param(spell, "duration")  # évolution Brûlure
	var pid := player_id
	ZoneFactory.spawn_persistent_zone(
		get_parent(), cast_pos,
		SpellLibrary.get_value(spell, "radius"),
		SpellLibrary.get_value(spell, "duration"),
		1.0,
		[&"enemies", &"player_units"],
		player_id,
		Color(1.0, 0.4, 0.1, 0.35),
		&"fire",
		func(body: Node) -> void:
			body.take_damage(dmg, pid)
			if burn > 0.0 and is_instance_valid(body):
				# Brûle encore `burn` s après le dernier tick du puits (BaseUnit._tick_burn)
				body.set_meta(&"fire_pit_hit", Time.get_ticks_msec())
				body.status_manager.apply_status(&"burn", burn + 1.0, dmg, pid)
	)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _cast_chain_lightning(spell: SpellData, slot_index: int) -> void:
	ChainLightning.cast(get_parent(), self, spell)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown", -1, self))

func _cast_fireball(spell: SpellData, slot_index: int) -> void:
	# Apparition répliquée (TeamLine) ; les dégâts ne sont posés que chez l'hôte
	var fireball: Node = get_parent().spawn_unit({
		"kind": "fireball", "pos": global_position,
		"dir": Vector2.from_angle(visual.rotation),
		"speed": SpellLibrary.get_value(spell, "speed"),
		"max_range": SpellLibrary.get_value(spell, "max_range"),
	})
	if fireball:
		fireball.damage = SpellLibrary.get_value(spell, "damage", -1, self) + attack_damage * 0.3
		fireball.max_health_ratio = SpellLibrary.get_value(spell, "target_max_health_ratio")
		fireball.burst_count = int(SpellEvolutions.param(spell, "count"))
		fireball.burst_ratio = SpellEvolutions.param(spell, "ratio")
		fireball.burst_radius = SpellEvolutions.param(spell, "radius")
		fireball.pierce = int(SpellEvolutions.param(spell, "pierce", 1.0))
		fireball.caster_player_id = player_id
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func reset_cooldowns() -> void:
	for t in _spell_timers:
		t.stop()

func get_spell_cooldown_ratio(slot_index: int) -> float:
	if slot_index >= _spell_timers.size():
		return 0.0
	var spell: SpellData = GameManager.player(player_id).spell_book.get_spell_in_slot(slot_index)
	if spell == null or spell.is_passive or _spell_timers[slot_index].is_stopped():
		return 0.0
	var total: float = SpellLibrary.get_value(spell, "cooldown")
	return clamp(_spell_timers[slot_index].time_left / total, 0.0, 1.0) if total > 0.0 else 0.0

func take_damage(amount: float) -> void:
	# Statut "invulnerable" : dégâts ignorés (god mode console, futur ulti Forteresse)
	if is_dead or status_manager.has_status(&"invulnerable"):
		return
	var absorbed := status_manager.consume_status_value(&"shield", amount)
	_shield_accumulated += absorbed
	amount -= absorbed
	if absorbed > 0.0 and not status_manager.has_status(&"shield") and _shield_timer != null:
		_trigger_retribution_explosion()
	if amount <= 0.0:
		return
	amount = maxf(amount * (1.0 - armor), 0.0)
	amount = _apply_defensive_evolutions(amount)
	GameManager.player(player_id).stats.record_damage_taken(amount)
	# Ange Gardien : les PV ne descendent pas sous 1 tant que le statut est actif
	var min_health := 1.0 if status_manager.has_status(&"guardian_angel") else 0.0
	health = maxf(health - amount, minf(min_health, health))
	health_bar.set_ratio(health / max_health)
	EventBus.hero_health_changed.emit(player_id, health, max_health)
	EventBus.damage_dealt.emit(global_position, amount, team_id)
	_flash()
	hero_took_damage.emit()
	if health <= 0.0:
		_die()

## Évolutions défensives (rang 5) : Rempart / Riposte (Taunt actif), Dos au mur /
## Épines (Peau de fer). Renvoie les dégâts réellement subis.
func _apply_defensive_evolutions(amount: float) -> float:
	if _taunt_spell != null and Time.get_ticks_msec() < _taunt_until:
		amount *= 1.0 - SpellEvolutions.param(_taunt_spell, "reduction")
		var riposte := SpellEvolutions.param(_taunt_spell, "reflect")
		if riposte > 0.0:
			_reflect_damage(amount * riposte, float(_taunt_spell.base_values["radius"]))
	var skin := _equipped_spell(&"tank_iron_skin")
	if skin != null:
		var threshold := SpellEvolutions.param(skin, "threshold")
		if threshold > 0.0 and health / max_health < threshold:
			amount *= 1.0 - SpellLibrary.get_value(skin, "damage_reduction")
		var thorns := SpellEvolutions.param(skin, "reflect")
		if thorns > 0.0:
			_reflect_damage(amount * thorns, SpellEvolutions.param(skin, "radius"))
	return amount

## Renvoie des dégâts au monstre le plus proche (Riposte, Épines).
func _reflect_damage(amount: float, max_dist: float) -> void:
	if amount <= 0.0:
		return
	var target := _nearest_hostile(global_position, max_dist)
	if target != null:
		target.take_damage(amount, player_id)

## Monstre de la ligne le plus proche de `pos` dans `max_dist` (null sinon).
func _nearest_hostile(pos: Vector2, max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_dist := max_dist
	for body in get_lane_hostiles():
		var d := pos.distance_to(body.global_position)
		if d <= best_dist:
			best_dist = d
			best = body
	return best

## Sort équipé par ce joueur (null sinon) — évolutions des passifs.
func _equipped_spell(spell_id: StringName) -> SpellData:
	for spell in GameManager.player(player_id).spell_book.active_spells:
		if spell != null and spell.id == spell_id:
			return spell
	return null

## Teinte de statut sur self_modulate : modulate reste libre pour les flashs (coup reçu,
## soin…), qui sinon étaient effacés à l'image suivante. HeroVisual combine les deux.
func _update_status_visuals() -> void:
	if status_manager.has_status(&"invulnerable"):
		visual.self_modulate = Color(1.5, 1.5, 1.8, 1.0)
	elif status_manager.has_status(&"guardian_angel"):
		visual.self_modulate = Color(1.4, 1.35, 1.0, 1.0)
	elif status_manager.has_status(&"shield"):
		visual.self_modulate = Color(1.0, 0.85, 0.2, 1.0)
	elif status_manager.has_status(&"slow"):
		visual.self_modulate = Color(0.7, 0.8, 1.0, 1.0)
	elif status_manager.has_status(&"attack_speed_buff"):
		visual.self_modulate = Color(1.4, 0.7, 0.5, 1.0)
	else:
		visual.self_modulate = Color.WHITE
	_stun_label.visible = status_manager.has_status(&"stun")
	if _ward_fx:
		_ward_fx.visible = not is_dead and (status_manager.has_status(&"invulnerable")
			or status_manager.has_status(&"guardian_angel"))
	if _status_icons:
		var active: Array[StringName] = []
		if not is_dead:
			for id in HERO_STATUS_IDS:
				if status_manager.has_status(id):
					active.append(id)
		_status_icons.set_statuses(active)

func _flash() -> void:
	visual.modulate = Color(1.5, 0.5, 0.5, 1.0)
	var tween := create_tween()
	tween.tween_property(visual, "modulate", Color.WHITE, 0.2)

const ATTACK_HIT_DELAY: float = 0.25

## Didacticiel (étape 14) : le héros adverse mannequin ne frappe plus
var tutorial_passive: bool = false

func _on_attack_timer_timeout() -> void:
	if tutorial_passive:
		return
	# Timer répétitif : wait_time relu à chaque cycle → les buffs de vitesse
	# d'attaque (statut "attack_speed_buff") s'appliquent dès le cycle suivant.
	attack_timer.wait_time = _current_attack_interval()
	if is_dead:
		return
	var target := _pick_attack_target()
	if target:
		hero_attacked.emit()
		net_attack_count += 1  # rejoue l'animation chez les autres PC (en ligne)
		# Héros à distance : projectile visible jusqu'à la cible (arrive à l'impact)
		if archetype and archetype.base_attack_range >= RANGED_ATTACK_RANGE:
			NetFx.projectile(get_parent(), global_position, target.global_position,
				archetype.projectile_color, ATTACK_HIT_DELAY, archetype.projectile_radius)
		get_tree().create_timer(ATTACK_HIT_DELAY).timeout.connect(func() -> void:
			if is_dead or not is_instance_valid(target):
				return
			var hit_pos := target.global_position
			# Impact : éclat (distance) ou coup tranchant orienté (corps à corps)
			if archetype and archetype.base_attack_range >= RANGED_ATTACK_RANGE:
				_fx(&"impact_hit", hit_pos, 1.0)
			else:
				_fx(&"impact_slash", hit_pos, 1.4, global_position.direction_to(hit_pos).angle())
			# Statut "damage_buff" (Cri de Guerre) : bonus sur les auto-attaques
			var dmg := attack_damage * (1.0 + status_manager.get_status_value(&"damage_buff"))
			target.take_damage(dmg, player_id)
			if _colossus_knockback > 0.0 and is_instance_valid(target) and target.has_method("apply_knockback"):
				target.apply_knockback(global_position.direction_to(hit_pos), _colossus_knockback)
			# Vol de vie : statut (Frénésie) + passif d'archétype (Bruiser)
			var lifesteal := status_manager.get_status_value(&"lifesteal") \
				+ (archetype.lifesteal if archetype else 0.0)
			if lifesteal > 0.0:
				_heal(dmg * lifesteal)
			_cleave(target, hit_pos, dmg)
			_on_auto_attack_landed(hit_pos)
		)

## Balayage (passif d'archétype, Tank — cf. STATS.md) : les monstres proches de la
## cible prennent cleave_ratio des dégâts. Pas de vol de vie ni de Frappes Givrantes.
func _cleave(main_target: Node, hit_pos: Vector2, dmg: float) -> void:
	if archetype == null or archetype.cleave_ratio <= 0.0:
		return
	var hit_any := false
	for body in get_lane_hostiles():
		if body == main_target:
			continue
		if hit_pos.distance_to(body.global_position) <= archetype.cleave_radius:
			body.take_damage(dmg * archetype.cleave_ratio, player_id)
			hit_any = true
	if hit_any:
		_spawn_nova_fx(hit_pos, archetype.cleave_radius, Color(0.85, 0.85, 0.95))

func _current_attack_interval() -> float:
	return attack_cooldown / (1.0 + status_manager.get_status_value(&"attack_speed_buff")
		+ _aura_attack_speed_bonus())

## Aura de célérité (Moine, STATS.md) : le meilleur bonus des héros alliés vivants dont la
## portée d'attaque couvre ce héros (le Moine lui-même compris) ; pas de cumul.
func _aura_attack_speed_bonus() -> float:
	var best := 0.0
	for ally in get_tree().get_nodes_in_group("heroes_team_" + str(team_id)):
		var arch: HeroArchetype = ally.get("archetype")
		if arch == null or arch.aura_attack_speed <= best or ally.is_dead:
			continue
		if ally.global_position.distance_to(global_position) <= float(ally.attack_range):
			best = arch.aura_attack_speed
	return best

## Soin reçu. healer_id = joueur crédité dans les stats de fin (-1 = soi-même).
func _heal(amount: float, healer_id: int = -1) -> void:
	if is_dead or amount <= 0.0:
		return
	var healed := minf(amount, max_health - health)
	health += healed
	health_bar.set_ratio(health / max_health)
	EventBus.hero_health_changed.emit(player_id, health, max_health)
	if healed > 0.0:
		GameManager.player(healer_id if healer_id >= 0 else player_id).stats.record_healing(healed)

# Frappes Givrantes (passif d'équipe Assist) : toutes les N auto-attaques réussies,
# onde de givre centrée sur la cible. slow_percent cumulé sur l'équipe et plafonné ;
# durée/rayon = meilleure copie. Le slow ne s'additionne pas sur un ennemi
# (StatusEffectManager : le plus fort gagne).
func _on_auto_attack_landed(hit_pos: Vector2) -> void:
	var team := GameManager.team_of(player_id)
	var frost := team.get_best_team_passive(&"assist_frost_strikes")
	if frost == null:
		_frost_hit_count = 0
		return
	_frost_hit_count += 1
	var hits_required := int(frost.base_values["hits_required"])
	if team.has_team_evolution(&"assist_frost_strikes", &"frost_rhythm"):
		hits_required += int(SpellEvolutions.options(&"assist_frost_strikes")[1]["add"]["hits_required"])
	if _frost_hit_count < maxi(hits_required, 1):
		return
	_frost_hit_count = 0
	var cap: float = frost.base_values["slow_cap"]
	var slow_pct := minf(team.get_stacked_passive_value(&"assist_frost_strikes", "slow_percent"), cap)
	var duration := SpellLibrary.get_value(frost, "slow_duration")
	var radius := SpellLibrary.get_value(frost, "radius")
	var freeze := SpellEvolutions.def_param(&"frost_freeze", "stun") \
		if team.has_team_evolution(&"assist_frost_strikes", &"frost_freeze") else 0.0
	for body in get_lane_hostiles():
		if hit_pos.distance_to(body.global_position) <= radius:
			var was_slowed: bool = body.status_manager.has_status(&"slow")
			body.status_manager.apply_status(&"slow", duration, slow_pct, player_id)
			if freeze > 0.0 and was_slowed:  # évolution Gel
				body.status_manager.apply_status(&"stun", freeze, 1.0, player_id)
	_spawn_nova_fx(hit_pos, radius, Color(0.5, 0.8, 1.0))
	_fx(&"impact_frost", hit_pos, radius / 22.0)
	_fx(&"frost_sparkle", hit_pos, 1.6)  # au sol (SpriteFx.GROUND)

## Focus de l'auto-attaque : monstre à portée avec le MOINS de PV. Égalité → on garde
## la cible actuelle, puis le plus proche. Évite de répartir les coups sur des monstres
## à même distance (ils encerclent le héros) : chaque kill arrive plus vite.
func _pick_attack_target() -> Node2D:
	if not is_instance_valid(_attack_target):
		_attack_target = null
	var best: Node2D = null
	var best_hp := INF
	var best_dist := INF
	for body in attack_area.get_overlapping_bodies():
		if not (body.is_in_group("enemies") or body.is_in_group("player_units")):
			continue
		var hp: float = body.get("health") if body.get("health") != null else INF
		if hp <= 0.0:
			continue  # déjà en train de mourir (animation de mort)
		var dist := global_position.distance_to(body.global_position)
		var better := false
		if hp < best_hp - 0.01:
			better = true
		elif absf(hp - best_hp) <= 0.01:
			if body == _attack_target:
				better = true
			elif best != _attack_target and dist < best_dist:
				better = true
		if better:
			best = body
			best_hp = hp
			best_dist = dist
	_attack_target = best
	return best

func _die() -> void:
	is_dead = true
	GameManager.player(player_id).stats.record_death()
	_on_base = false
	if _shield_timer != null:
		_shield_timer.queue_free()
		_shield_timer = null
	_shield_accumulated = 0.0
	_stop_burning_ray()
	if _colossus_health_bonus > 0.0:
		_colossus_timer.stop()
		_end_colossus()
	health = 0.0
	visual.visible = false
	health_bar.visible = false
	collision_shape.set_deferred("disabled", true)
	attack_timer.stop()
	respawn_timer.start()

func _on_respawn_timer_timeout() -> void:
	global_position = spawn_position
	health = max_health
	is_dead = false
	visual.visible = true
	health_bar.visible = true
	health_bar.set_ratio(1.0)
	EventBus.hero_health_changed.emit(player_id, max_health, max_health)
	collision_shape.set_deferred("disabled", false)
	attack_timer.start()
	# Retour en jeu : colonne de lumière brève et translucide, attachée au héros
	NetFx.sprite_on(self, &"light_column", Vector2(0.0, -30.0), 1.1)

func _cast_stun_field(spell: SpellData, slot_index: int, cast_pos: Vector2) -> void:
	var stun_dur := SpellLibrary.get_value(spell, "stun_duration", -1, self)
	var radius: float = spell.base_values["radius"]
	var pid := player_id
	# Prison : la zone reste et étourdit chaque monstre qui y entre, une fois
	var prison := SpellEvolutions.param(spell, "duration")
	var stunned: Array = []
	ZoneFactory.spawn_persistent_zone(
		get_parent(), cast_pos,
		radius,
		prison if prison > 0.0 else 0.1,
		0.1 if prison > 0.0 else 0.05,
		[&"enemies", &"player_units"],
		player_id,
		Color(0.6, 0.2, 1.0, 0.4),
		&"",  # zone instantanée : éclair joué au lancement
		func(body: Node) -> void:
			if body in stunned:
				return
			stunned.append(body)
			body.status_manager.apply_status(&"stun", stun_dur, 1.0, pid)
	)
	# Onde de choc : dégâts à l'impact
	var shock := SpellEvolutions.scaled(spell, "damage", self)
	if shock > 0.0:
		for body in get_lane_hostiles():
			if cast_pos.distance_to(body.global_position) <= radius:
				body.take_damage(shock + attack_damage * 0.3, player_id)
	_fx(&"lightning_strike", cast_pos, float(spell.base_values["radius"]) / 22.0)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _cast_charge(spell: SpellData, slot_index: int) -> void:
	var charge_dir := Vector2.from_angle(visual.rotation)
	var charge_dist: float = spell.base_values["charge_distance"]
	var radius: float = spell.base_values["radius"]
	var dmg := SpellLibrary.get_value(spell, "damage", -1, self) + attack_damage * 0.3
	var kbf := SpellLibrary.get_value(spell, "knockback_force", -1, self)

	# Trouve la distance d'arrêt : s'arrête au premier ennemi sur la trajectoire
	var stop_dist := charge_dist
	for body in get_lane_hostiles():
		var to_body := body.global_position - global_position
		var proj := to_body.dot(charge_dir)
		if proj < 0.0 or proj > charge_dist + radius:
			continue
		var lateral := (to_body - charge_dir * proj).length()
		if lateral <= radius:
			stop_dist = minf(stop_dist, maxf(0.0, proj - radius * 0.5))

	var target_pos := (global_position + charge_dir * stop_dist).clamp(lane_origin, lane_origin + lane_bounds)
	var travel_time := maxf(0.04, 0.15 * stop_dist / maxf(charge_dist, 1.0))

	var prev_armor := armor
	armor = 1.0
	if Network.is_online():
		_net_dash.rpc(target_pos, travel_time)
	else:
		_net_dash(target_pos, travel_time)
	# Impact à l'arrivée (chez l'hôte), mesuré depuis le point d'arrivée : en ligne, la
	# position du héros distant arrive avec un léger retard.
	var tween := create_tween()
	tween.tween_interval(travel_time)
	tween.tween_callback(func() -> void:
		armor = prev_armor
		_fx(&"smoke", target_pos, 2.5)
		var crash := SpellEvolutions.param(spell, "stun")  # évolution Fracas
		for body in get_lane_hostiles():
			if target_pos.distance_to(body.global_position) <= radius:
				body.take_damage(dmg, player_id)
				body.apply_knockback(charge_dir, kbf)
				if crash > 0.0 and is_instance_valid(body):
					body.status_manager.apply_status(&"stun", crash, 1.0, player_id)
	)
	_charge_cooldown(spell, slot_index)

## Recharge de la Charge. Élan (rang 5) : une 2e charge possible pendant `window` s,
## la vraie recharge part après la 2e charge ou à la fin de la fenêtre.
func _charge_cooldown(spell: SpellData, slot_index: int) -> void:
	var cooldown := SpellLibrary.get_value(spell, "cooldown")
	var window := SpellEvolutions.param(spell, "window")
	if window <= 0.0:
		_start_cooldown(slot_index, cooldown)
		return
	if _charge_second_until > 0 and Time.get_ticks_msec() < _charge_second_until:
		_charge_second_until = 0  # 2e charge : recharge complète
		_start_cooldown(slot_index, cooldown)
		return
	_charge_second_until = Time.get_ticks_msec() + int(window * 1000.0)
	_start_cooldown(slot_index, 0.3)
	get_tree().create_timer(window).timeout.connect(func() -> void:
		if _charge_second_until > 0 and Time.get_ticks_msec() >= _charge_second_until:
			_charge_second_until = 0  # fenêtre passée sans 2e charge
			_start_cooldown(slot_index, cooldown)
	)

## Ruée (Charge) chez tous les PC : traînée visuelle partout ; seul le PC qui a
## l'autorité sur la position (le propriétaire) déplace le héros.
@rpc("authority", "call_local", "reliable")
func _net_dash(target_pos: Vector2, travel_time: float) -> void:
	_spawn_charge_trail(3)
	if _is_local():
		create_tween().tween_property(self, "global_position", target_pos, travel_time)

func _spawn_charge_trail(count: int) -> void:
	for i in count:
		var ghost := ColorRect.new()
		ghost.size = visual.size
		ghost.color = Color(visual.color.r, visual.color.g, visual.color.b, 0.4)
		ghost.pivot_offset = visual.pivot_offset
		ghost.rotation = visual.rotation
		ghost.global_position = visual.global_position
		get_parent().add_child(ghost)
		var t := ghost.create_tween()
		t.tween_interval(i * 0.05)
		t.tween_property(ghost, "modulate:a", 0.0, 0.2)
		t.tween_callback(ghost.queue_free)

func _cast_taunt(spell: SpellData, slot_index: int) -> void:
	var radius: float = spell.base_values["radius"]
	var duration: float = spell.base_values["duration"]
	var debuff := SpellLibrary.get_value(spell, "attack_debuff", -1, self)
	for body in get_lane_hostiles():
		if global_position.distance_to(body.global_position) <= radius:
			body.status_manager.apply_status(&"taunt", duration, 1.0, player_id)
			body.status_manager.apply_status(&"attack_debuff", duration, debuff, player_id)
	_taunt_spell = spell
	_taunt_until = Time.get_ticks_msec() + int(duration * 1000.0)
	NetFx.flash(visual, Color(1.5, 1.2, 0.3, 1.0), 0.4)
	NetFx.sprite_on(self, &"alert", Vector2(0.0, -106.0), 1.5)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _cast_flash_heal(spell: SpellData, slot_index: int) -> void:
	var heal := SpellLibrary.get_value(spell, "heal_amount", -1, self) + max_health * 0.05
	_heal(heal)
	if SpellEvolutions.has(spell, &"flash_lingering"):
		# Rémanence : soin en plus, réparti sur `duration` s (une fois par seconde)
		var ticks := maxi(1, int(SpellEvolutions.param(spell, "duration")))
		var per_tick := heal * SpellEvolutions.param(spell, "ratio") / ticks
		for i in ticks:
			get_tree().create_timer(float(i + 1)).timeout.connect(_heal.bind(per_tick))
	if SpellEvolutions.has(spell, &"flash_share"):
		var share_radius := SpellEvolutions.param(spell, "radius")
		for ally in get_tree().get_nodes_in_group("heroes_team_" + str(team_id)):
			if ally != self and not ally.is_dead and global_position.distance_to(ally.global_position) <= share_radius:
				ally._heal(heal * SpellEvolutions.param(spell, "ratio"), player_id)
				NetFx.flash(ally.visual, Color(0.3, 1.0, 0.3, 1.0), 0.3)
	NetFx.flash(visual, Color(0.3, 1.0, 0.3, 1.0), 0.3)
	_fx_on(&"heal", 1.4)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

## Soigne tous les héros de l'équipe dans la zone (+5 % des PV max du héros soigné,
## comme la Fontaine de Vie).
func _cast_sanctuary(spell: SpellData, slot_index: int, cast_pos: Vector2) -> void:
	var heal_per_tick := SpellLibrary.get_value(spell, "heal_per_tick", -1, self)
	var pid := player_id
	var ally_ids: Array[int] = GameManager.team_of(player_id).player_ids
	var radius: float = spell.base_values["radius"]
	var duration := SpellLibrary.get_value(spell, "duration")
	var blessing := SpellEvolutions.param(spell, "attack_speed")  # évolution Bénédiction
	ZoneFactory.spawn_persistent_zone(
		get_parent(), cast_pos,
		radius,
		duration,
		1.0,
		[&"hero"],
		player_id,
		Color(0.2, 0.9, 0.3, 0.3),
		&"heal",
		func(body: Node) -> void:
			if body.get("player_id") in ally_ids:
				body._heal(heal_per_tick + body.max_health * 0.05, pid)
				if blessing > 0.0:
					body.status_manager.apply_status(&"attack_speed_buff", 1.1, blessing, pid)
	)
	# Consécration : les monstres dans la zone subissent plus de dégâts (zone invisible,
	# le sanctuaire est déjà dessiné)
	var consecration := SpellEvolutions.param(spell, "vulnerability")
	if consecration > 0.0:
		ZoneFactory.spawn_persistent_zone(get_parent(), cast_pos, radius, duration, 0.5,
			[&"enemies", &"player_units"], player_id, Color(1.0, 1.0, 0.6, 0.0), &"",
			func(body: Node) -> void:
				body.status_manager.apply_status(&"vulnerable", 0.6, consecration, pid))
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _cast_life_drain(spell: SpellData, slot_index: int) -> void:
	# Le soin dépend du NOMBRE d'ennemis drainés (cf. SPELLBOOK) : faible contre 1
	# ennemi, supérieur à Flash Heal contre une vague.
	var radius: float = spell.base_values["radius"]
	var targets: Array = []
	for body in get_lane_hostiles():
		if global_position.distance_to(body.global_position) <= radius:
			targets.append(body)
	if targets.is_empty():
		return
	targets.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)
	)
	targets = targets.slice(0, int(SpellLibrary.get_value(spell, "max_targets")))
	var dmg_per := SpellLibrary.get_value(spell, "damage_per_target", -1, self)
	_spawn_drain_lines(targets)  # avant les dégâts : une cible tuée est libérée ensuite
	for body in targets:
		NetFx.flash(body, Color(0.8, 0.2, 1.0, 1.0), 0.3)
		body.take_damage(dmg_per, player_id)
	var heal := SpellLibrary.get_value(spell, "heal_per_target", -1, self) * targets.size() + max_health * 0.05
	var missing := max_health - health
	_heal(heal)
	# Surplus : le soin au-delà des PV max devient un bouclier
	var surplus_duration := SpellEvolutions.param(spell, "shield_duration")
	if surplus_duration > 0.0 and heal > missing:
		status_manager.apply_status(&"shield", surplus_duration, heal - missing, player_id)
	NetFx.flash(visual, Color(0.3, 1.0, 0.3, 1.0), 0.3)
	_fx_on(&"absorb", 1.4)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _spawn_drain_lines(targets: Array) -> void:
	for target in targets:
		NetFx.line(get_parent(), global_position, (target as Node2D).global_position,
			Color(0.8, 0.2, 1.0, 1.0), 2.0, 0.4)

func _cast_retribution_shield(spell: SpellData, slot_index: int) -> void:
	if status_manager.has_status(&"shield") and _shield_accumulated > 0.0:
		_trigger_retribution_explosion()
	var shield_val := SpellLibrary.get_value(spell, "shield_amount", -1, self)
	_retribution_radius = spell.base_values["explosion_radius"]
	_retribution_stun = SpellEvolutions.param(spell, "stun")
	_shield_accumulated = 0.0
	status_manager.apply_status(&"shield", 4.0, shield_val, player_id)
	_fx_on(&"shield_electric", 0.4)
	if _shield_timer != null:
		_shield_timer.queue_free()
	_shield_timer = Timer.new()
	_shield_timer.wait_time = 4.0
	_shield_timer.one_shot = true
	add_child(_shield_timer)
	_shield_timer.timeout.connect(_trigger_retribution_explosion)
	_shield_timer.start()
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _trigger_retribution_explosion() -> void:
	if _shield_timer != null:
		_shield_timer.queue_free()
		_shield_timer = null
	status_manager.remove_status(&"shield")
	if _shield_accumulated <= 0.0:
		_shield_accumulated = 0.0
		return
	# Dégâts absorbés RÉPARTIS entre les ennemis touchés (pas la totalité à chacun)
	var targets: Array[Node2D] = []
	for body in get_lane_hostiles():
		if global_position.distance_to(body.global_position) <= _retribution_radius:
			targets.append(body)
	if not targets.is_empty():
		var dmg_per := _shield_accumulated / targets.size()
		for body in targets:
			body.take_damage(dmg_per, player_id)
			if _retribution_stun > 0.0 and is_instance_valid(body):  # évolution Nova
				body.status_manager.apply_status(&"stun", _retribution_stun, 1.0, player_id)
	_spawn_nova_fx(global_position, _retribution_radius, Color(1.0, 0.9, 0.2))
	_fx(&"explosion", global_position, _retribution_radius / 20.0)
	_shield_accumulated = 0.0

## Onde visible par tous les PC (NetFx).
func _spawn_nova_fx(pos: Vector2, radius: float, color: Color) -> void:
	NetFx.nova(get_parent(), pos, radius, color)


## Socle aux couleurs de l'équipe sous le héros, et contour du sprite à la même couleur
## (repérable au milieu d'une vague de monstres).
func _add_underlay() -> void:
	var underlay := SpriteFx.make_underlay(team_id == 0, 3.5)
	underlay.position = Vector2(0.0, 28.0)
	add_child(underlay)
	move_child(underlay, 0)
	var hero_visual := get_node_or_null("HeroVisual")
	if hero_visual and hero_visual.has_method("set_outline"):
		hero_visual.set_outline(TeamState.color_of(team_id).lightened(0.15))

## Effet animé (SpriteFx) à une position, visible par tous les PC.
func _fx(id: StringName, pos: Vector2, scale: float = SpriteFx.DEFAULT_SCALE, rotation: float = 0.0) -> void:
	NetFx.sprite(get_parent(), id, pos, scale, rotation)

## Effet animé sur le héros (le suit s'il bouge), visible par tous les PC.
func _fx_on(id: StringName, scale: float = SpriteFx.DEFAULT_SCALE) -> void:
	NetFx.sprite_on(self, id, Vector2(0.0, -16.0), scale)

func _passive_iron_skin(spell: SpellData) -> void:
	armor += SpellLibrary.get_value(spell, "damage_reduction")

# --- Ultis DPS ---

func _cast_meteor_strike(spell: SpellData, slot_index: int, cast_pos: Vector2) -> void:
	var dmg := SpellLibrary.get_value(spell, "damage", -1, self) + attack_damage * 0.3
	var radius := SpellLibrary.get_value(spell, "radius", -1, self)
	var delay := SpellLibrary.get_value(spell, "impact_delay")
	var pid := player_id
	ZoneFactory.spawn_telegraphed_zone(
		get_parent(), cast_pos, radius, delay,
		[&"enemies", &"player_units"], player_id,
		func(body: Node) -> void:
			body.take_damage(dmg, pid)
	)
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		_spawn_nova_fx(cast_pos, radius, Color(1.0, 0.45, 0.1))
		_fx(&"explosion_big", cast_pos, radius / 40.0)
	)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _cast_frenzy(spell: SpellData, slot_index: int) -> void:
	var duration := SpellLibrary.get_value(spell, "duration", -1, self)
	status_manager.apply_status(&"attack_speed_buff", duration, SpellLibrary.get_value(spell, "attack_speed_bonus", -1, self), player_id)
	status_manager.apply_status(&"lifesteal", duration, SpellLibrary.get_value(spell, "lifesteal", -1, self), player_id)
	attack_timer.start(_current_attack_interval())  # effet immédiat, sans attendre le cycle en cours
	_fx_on(&"haste", 1.4)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _cast_burning_ray(spell: SpellData, slot_index: int) -> void:
	_ray_damage_per_tick = (SpellLibrary.get_value(spell, "damage_per_second", -1, self) + attack_damage * 0.3) * RAY_TICK
	var duration := SpellLibrary.get_value(spell, "duration", -1, self)
	var length := SpellLibrary.get_value(spell, "length", -1, self)
	var width := SpellLibrary.get_value(spell, "width", -1, self)
	# Chez tous les PC : rayon visible partout, propriétaire immobilisé ; les dégâts
	# ne sont infligés que chez l'hôte (_update_burning_ray)
	if Network.is_online():
		_net_start_ray.rpc(duration, length, width)
	else:
		_net_start_ray(duration, length, width)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

@rpc("authority", "call_local", "reliable")
func _net_start_ray(duration: float, length: float, width: float) -> void:
	_stop_burning_ray()
	_ray_time_left = duration
	_ray_tick_left = RAY_TICK
	_ray_length = length
	_ray_width = width
	# Faisceau : cristal animé (Shader Cylinder) couché dans l'axe du rayon, étiré sur
	# sa longueur et recoloré en feu (shader color_ramp)
	_ray_line = Node2D.new()
	_ray_line.rotation = visual.rotation
	add_child(_ray_line)
	_ray_beam = SpriteFx.make_loop(&"ray_crystal", 1.0)  # palette « feu » (SpriteFx.LIBRARY)
	_ray_beam.rotation = -PI * 0.5  # l'axe vertical du cristal suit le rayon
	_ray_beam.position = Vector2(_ray_length * 0.5, 0.0)
	_ray_beam.scale = Vector2(_ray_width / RAY_CRYSTAL_WIDTH, _ray_length / RAY_CRYSTAL_LENGTH)
	_ray_line.add_child(_ray_beam)

func _update_burning_ray(delta: float) -> void:
	_ray_time_left -= delta
	if is_instance_valid(_ray_line):
		_ray_line.rotation = visual.rotation
		if is_instance_valid(_ray_beam):  # le faisceau « respire »
			_ray_beam.scale.x = _ray_width / RAY_CRYSTAL_WIDTH * (0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.03))
	_ray_tick_left -= delta
	if _ray_tick_left <= 0.0:
		_ray_tick_left += RAY_TICK
		if Network.is_simulation_authority():
			_burning_ray_tick()
	if _ray_time_left <= 0.0:
		_stop_burning_ray()

func _burning_ray_tick() -> void:
	var dir := Vector2.from_angle(visual.rotation)
	for body in get_lane_hostiles():
		var to_body := body.global_position - global_position
		var proj := to_body.dot(dir)
		if proj < 0.0 or proj > _ray_length:
			continue
		# +12 px ≈ rayon de collision d'une unité : le rayon touche dès qu'il effleure
		if (to_body - dir * proj).length() <= _ray_width * 0.5 + 12.0:
			body.take_damage(_ray_damage_per_tick, player_id)

func _stop_burning_ray() -> void:
	_ray_time_left = 0.0
	if is_instance_valid(_ray_line):
		_ray_line.queue_free()
	_ray_line = null
	_ray_beam = null

# --- Ultis Tank ---

func _cast_earthquake(spell: SpellData, slot_index: int) -> void:
	var dmg := SpellLibrary.get_value(spell, "damage", -1, self) + attack_damage * 0.3
	var stun_dur := SpellLibrary.get_value(spell, "stun_duration", -1, self)
	var radius := SpellLibrary.get_value(spell, "radius", -1, self)
	for body in get_lane_hostiles():
		if global_position.distance_to(body.global_position) <= radius:
			body.take_damage(dmg, player_id)
			if is_instance_valid(body):
				body.status_manager.apply_status(&"stun", stun_dur, 1.0, player_id)
	_spawn_nova_fx(global_position, radius, Color(0.75, 0.5, 0.25))
	_fx(&"smoke", global_position, radius / 14.0)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _cast_fortress(spell: SpellData, slot_index: int) -> void:
	var duration := SpellLibrary.get_value(spell, "duration", -1, self)
	status_manager.apply_status(&"invulnerable", duration, 1.0, player_id)
	# Taunt de TOUTE la lane : les ennemis convergent vers le héros (BaseUnit cible hero_{player_id})
	for body in get_lane_hostiles():
		body.status_manager.apply_status(&"taunt", duration, 1.0, player_id)
	_spawn_nova_fx(global_position, 140.0, Color(1.0, 0.95, 0.7))
	_fx_on(&"defense_up", 1.6)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

## Colosse : +X% PV max (les PV gagnés s'ajoutent aux PV courants), sprite agrandi,
## auto-attaques avec knockback. Le bonus est intégré à _recalculate_base_stats()
## via _colossus_health_bonus → reste correct si le héros monte de niveau pendant.
func _cast_colossus(spell: SpellData, slot_index: int) -> void:
	if _colossus_health_bonus > 0.0:
		_end_colossus()  # recast pendant l'effet : on repart proprement
	var old_health := health
	var old_max := max_health
	_colossus_health_bonus = SpellLibrary.get_value(spell, "health_bonus", -1, self)
	_colossus_knockback = SpellLibrary.get_value(spell, "knockback_force", -1, self)
	_recalculate_base_stats()
	health = minf(old_health + (max_health - old_max), max_health)
	health_bar.set_ratio(health / max_health)
	EventBus.hero_health_changed.emit(player_id, health, max_health)
	_tween_hero_visual_scale(SpellLibrary.get_value(spell, "size_scale"))
	_fx_on(&"attack_up", 1.6)
	_colossus_timer.start(SpellLibrary.get_value(spell, "duration", -1, self))
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _end_colossus() -> void:
	if _colossus_health_bonus <= 0.0:
		return
	var old_health := health
	_colossus_health_bonus = 0.0
	_colossus_knockback = 0.0
	_recalculate_base_stats()
	# PV courants clampés au nouveau max (pas de remise à l'échelle proportionnelle)
	health = clampf(old_health, minf(1.0, max_health), max_health)
	health_bar.set_ratio(health / max_health)
	EventBus.hero_health_changed.emit(player_id, health, max_health)
	_tween_hero_visual_scale(1.0)

## Taille du sprite (Colosse), visible par tous les PC.
func _tween_hero_visual_scale(target_scale: float) -> void:
	if Network.is_online() and Network.is_simulation_authority():
		_net_visual_scale.rpc(target_scale)
	else:
		_net_visual_scale(target_scale)

@rpc("authority", "call_local", "reliable")
func _net_visual_scale(target_scale: float) -> void:
	var hero_visual := get_node_or_null("HeroVisual") as Node2D
	if hero_visual == null:
		return
	var tween := create_tween()
	tween.tween_property(hero_visual, "scale", Vector2(target_scale, target_scale), 0.25)

# --- Ultis Heal ---

## Soigne tous les héros de l'équipe (toutes lanes) d'un % de LEURS PV max.
## Évolution prévue : soin de la base via un effet supplémentaire (SpellModifier).
func _cast_mass_heal(spell: SpellData, slot_index: int) -> void:
	var pct := SpellLibrary.get_value(spell, "heal_percent", -1, self)
	for pid in GameManager.team_of(player_id).player_ids:
		var ally := get_tree().get_first_node_in_group("hero_%d" % pid)
		if ally == null or ally.is_dead:
			continue
		ally._heal(ally.max_health * pct, player_id)
		ally._spawn_nova_fx(ally.global_position, 70.0, Color(0.3, 1.0, 0.4))
		ally._fx_on(&"heal", 1.4)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _cast_guardian_angel(spell: SpellData, slot_index: int) -> void:
	var duration := SpellLibrary.get_value(spell, "duration", -1, self)
	status_manager.apply_status(&"guardian_angel", duration, 1.0, player_id)
	_spawn_nova_fx(global_position, 60.0, Color(1.0, 0.95, 0.6))
	_fx_on(&"light_burst", 1.2)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

## Zone posée : soigne les héros alliés (règle soin actif) et blesse les ennemis
## (zone DoT : bonus famille uniquement).
func _cast_fountain_of_life(spell: SpellData, slot_index: int, cast_pos: Vector2) -> void:
	var heal_per_tick := SpellLibrary.get_value(spell, "heal_per_tick", -1, self)
	var dmg := SpellLibrary.get_value(spell, "damage_per_tick", -1, self)
	var pid := player_id
	var ally_ids: Array[int] = GameManager.team_of(player_id).player_ids
	ZoneFactory.spawn_persistent_zone(
		get_parent(), cast_pos,
		SpellLibrary.get_value(spell, "radius", -1, self),
		SpellLibrary.get_value(spell, "duration", -1, self),
		1.0,
		[&"hero", &"enemies", &"player_units"],
		player_id,
		Color(0.3, 1.0, 0.6, 0.3),
		&"heal",
		func(body: Node) -> void:
			if body.is_in_group(&"hero"):
				if body.get("player_id") in ally_ids:
					body._heal(heal_per_tick + body.max_health * 0.05, pid)
			else:
				body.take_damage(dmg, pid)
	)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

# --- Ultis Assist (effets d'équipe : valeur pure, cf. CLAUDE.md "Passifs d'équipe") ---

## Tous les héros vivants de l'équipe (toutes lanes) : +dégâts d'auto-attaque et
## +vitesse d'attaque. Statuts non cumulables (le plus fort gagne, ex. avec Frénésie).
func _cast_war_cry(spell: SpellData, slot_index: int) -> void:
	# Ulti d'équipe : bonus de famille du lanceur (Moine), cf. CLAUDE.md
	var duration := SpellLibrary.get_value(spell, "duration", -1, self)
	var dmg_bonus := SpellLibrary.get_value(spell, "damage_bonus", -1, self)
	var as_bonus := SpellLibrary.get_value(spell, "attack_speed_bonus", -1, self)
	for pid in GameManager.team_of(player_id).player_ids:
		var ally := get_tree().get_first_node_in_group("hero_%d" % pid)
		if ally == null or ally.is_dead:
			continue
		ally.status_manager.apply_status(&"damage_buff", duration, dmg_bonus, player_id)
		ally.status_manager.apply_status(&"attack_speed_buff", duration, as_bonus, player_id)
		ally.attack_timer.start(ally._current_attack_interval())  # effet immédiat
		ally._spawn_nova_fx(ally.global_position, 80.0, Color(1.0, 0.4, 0.2))
		ally._fx_on(&"attack_up", 1.4)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

## Buff tous les monstres ENVOYÉS par l'équipe du lanceur (sender_team_id),
## où qu'ils soient. En jeu réel ils sont dans les lanes adverses ; en solo
## (fallback de spawn sur sa propre lane) ce sont ceux qui attaquent le joueur.
func _cast_horde_call(spell: SpellData, slot_index: int) -> void:
	var my_team := GameManager.team_of(player_id).team_id
	var duration := SpellLibrary.get_value(spell, "duration", -1, self)
	var speed_bonus := SpellLibrary.get_value(spell, "speed_bonus", -1, self)
	var dmg_bonus := SpellLibrary.get_value(spell, "damage_bonus", -1, self)
	var shield_pct := SpellLibrary.get_value(spell, "shield_percent", -1, self)
	for unit in get_tree().get_nodes_in_group(&"player_units"):
		if unit.get("sender_team_id") != my_team:
			continue
		unit.status_manager.apply_status(&"speed_buff", duration, speed_bonus, player_id)
		unit.status_manager.apply_status(&"damage_buff", duration, dmg_bonus, player_id)
		unit.status_manager.apply_status(&"shield", duration, unit.max_health * shield_pct, player_id)
	_spawn_nova_fx(global_position, 90.0, Color(1.0, 0.25, 0.25))
	_fx(&"warp", global_position, 2.5)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

func _cast_gold_fever(spell: SpellData, slot_index: int) -> void:
	GameManager.team_of(player_id).boost_kill_rewards(
		SpellLibrary.get_value(spell, "reward_multiplier"),
		SpellLibrary.get_value(spell, "duration", -1, self)
	)
	_spawn_nova_fx(global_position, 90.0, Color(1.0, 0.85, 0.2))
	_fx_on(&"coins", 1.6)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

# --- Fortify : tours (rang + bonus famille, pas d'ATK du héros — cf. SPELLBOOK) ---

func _cast_archer_tower(spell: SpellData, slot_index: int, cast_pos: Vector2) -> void:
	var dmg := SpellLibrary.get_value(spell, "damage", -1, self)
	var shots := int(SpellEvolutions.param(spell, "targets", 1.0))
	var pid := player_id
	_place_tower(spell, slot_index, cast_pos, Color(0.9, 0.75, 0.3),
		SpellLibrary.get_value(spell, "attack_interval"),
		func(tower: Tower, targets: Array[Node2D]) -> void:
			# Les plus proches d'abord ; Salve (rang 5) : plusieurs cibles par tir
			var sorted := targets.duplicate()
			sorted.sort_custom(func(a: Node2D, b: Node2D) -> bool:
				return tower.global_position.distance_squared_to(a.global_position) \
					< tower.global_position.distance_squared_to(b.global_position))
			for t in sorted.slice(0, shots):
				tower.spawn_shot_fx(t.global_position)
				t.take_damage(dmg, pid)
	)

func _cast_frost_tower(spell: SpellData, slot_index: int, cast_pos: Vector2) -> void:
	var slow_pct := SpellLibrary.get_value(spell, "slow_percent", -1, self)
	var slow_dur := SpellLibrary.get_value(spell, "slow_duration", -1, self)
	var pulse_damage := SpellEvolutions.scaled(spell, "pulse_damage", self)  # Blizzard
	var pid := player_id
	_place_tower(spell, slot_index, cast_pos, Color(0.5, 0.8, 1.0),
		SpellLibrary.get_value(spell, "pulse_interval"),
		func(tower: Tower, targets: Array[Node2D]) -> void:
			if targets.is_empty():
				return
			for i in targets.size():
				var t := targets[i]
				t.status_manager.apply_status(&"slow", slow_dur, slow_pct, pid)
				if pulse_damage > 0.0:
					t.take_damage(pulse_damage, pid)
				if i < 4:  # gerbe de givre sous les premières cibles (lisible sans surcharger)
					_fx(&"frost_sparkle", t.global_position + Vector2(0.0, 8.0), 1.2)
			_spawn_nova_fx(tower.global_position, tower.attack_range, Color(0.5, 0.8, 1.0))
			_fx(&"impact_frost", tower.global_position, 2.0)
	)

func _cast_breach_tower(spell: SpellData, slot_index: int, cast_pos: Vector2) -> void:
	var vuln := SpellLibrary.get_value(spell, "vulnerability", -1, self)
	var plunder := SpellEvolutions.param(spell, "gold_bonus")  # évolution Pillage
	var pid := player_id
	# Tick 0.5s, statut 0.6s : "vulnerable" tant que l'ennemi reste dans la zone
	_place_tower(spell, slot_index, cast_pos, Color(0.8, 0.3, 0.9), 0.5,
		func(_tower: Tower, targets: Array[Node2D]) -> void:
			for t in targets:
				t.status_manager.apply_status(&"vulnerable", 0.6, vuln, pid)
				if plunder > 0.0:  # or bonus si le monstre meurt dans la zone (Enemy)
					t.status_manager.apply_status(&"plunder", 0.6, plunder, pid)
	)

## Pose une tour. 1 tour par type : l'ancienne du même type est retirée.
## Maître Bâtisseur (passif personnel) : +PV et +durée.
func _place_tower(spell: SpellData, slot_index: int, cast_pos: Vector2, color: Color,
		tick_interval: float, on_tick: Callable, visual_scale: float = 1.0) -> void:
	# 1 tour par type (Garnison, rang 5 : 2) : la plus ancienne en trop est retirée
	var placed: Array = _towers.get(spell.id, []).filter(func(t) -> bool: return is_instance_valid(t))
	var max_towers := int(SpellEvolutions.param(spell, "max_towers", 1.0))
	while placed.size() >= max_towers:
		placed.pop_front().remove()
	var bonus := _master_builder_bonus()
	# Apparition répliquée (TeamLine) ; le comportement n'est branché que chez l'hôte
	var tower: Tower = get_parent().spawn_unit({
		"kind": "tower", "pos": cast_pos, "spell_id": spell.id, "owner": player_id,
		"max_health": SpellLibrary.get_value(spell, "tower_health", -1, self) * (1.0 + bonus),
		"duration": SpellLibrary.get_value(spell, "duration", -1, self) * (1.0 + bonus),
		"range": SpellLibrary.get_value(spell, "range", -1, self),
		"tick_interval": tick_interval, "color": color, "visual_scale": visual_scale,
	})
	if tower == null:
		return
	tower.on_tick = on_tick
	placed.append(tower)
	_towers[spell.id] = placed
	# Maître bâtisseur (rang 5) : Réparations (régénération) / Architecte (recharge)
	var builder := _equipped_spell(&"fortify_master_builder")
	tower.regen_ratio = SpellEvolutions.param(builder, "regen") if builder else 0.0
	var cooldown_mult := SpellEvolutions.param(builder, "cooldown_mult", 1.0) if builder else 1.0
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown") * cooldown_mult)

# --- Ultis Fortify ---

## Muraille devant la base de SA lane : bloque les monstres, pas le héros.
func _cast_wall(spell: SpellData, slot_index: int) -> void:
	var base_node := get_parent().get_node_or_null("Base") as Node2D
	if base_node == null:
		return
	# Mur droit devant la base, sur toute la hauteur de la ligne : aucun monstre ne peut
	# le contourner. Posé chez tous les PC (NetFx).
	NetFx.wall(get_parent(), base_node.global_position,
		SpellLibrary.get_value(spell, "wall_radius"),
		SpellLibrary.get_value(spell, "duration", -1, self))
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

## Surcharge toutes les tours du joueur. Sans tour posée : pas de cast, pas de cooldown.
func _cast_bastion(spell: SpellData, slot_index: int) -> void:
	var towers := get_tree().get_nodes_in_group("towers_%d" % player_id)
	if towers.is_empty():
		return
	var duration := SpellLibrary.get_value(spell, "duration", -1, self)
	var speed_mult := SpellLibrary.get_value(spell, "attack_speed_multiplier")
	var range_bonus := SpellLibrary.get_value(spell, "range_bonus", -1, self)
	for tower in towers:
		tower.overcharge(duration, speed_mult, range_bonus)
		_spawn_nova_fx(tower.global_position, 50.0, Color(1.0, 0.85, 0.2))
		_fx(&"defense_up", tower.global_position + Vector2(0.0, -30.0), 1.2)
	_start_cooldown(slot_index, SpellLibrary.get_value(spell, "cooldown"))

## Tour géante temporaire : obus télégraphiés (comme le Météore) sur un ennemi au
## hasard à portée. Compte comme une tour (Bastion, Maître Bâtisseur, attaquable).
func _cast_mortar(spell: SpellData, slot_index: int, cast_pos: Vector2) -> void:
	var dmg := SpellLibrary.get_value(spell, "shell_damage", -1, self)
	var shell_radius := SpellLibrary.get_value(spell, "shell_radius", -1, self)
	var delay := SpellLibrary.get_value(spell, "impact_delay")
	var pid := player_id
	var parent := get_parent()
	var fire_shell := func(_tower: Tower, targets: Array[Node2D]) -> void:
		if targets.is_empty():
			return
		var impact: Vector2 = (targets.pick_random() as Node2D).global_position
		ZoneFactory.spawn_telegraphed_zone(
			parent, impact, shell_radius, delay,
			[&"enemies", &"player_units"], pid,
			func(body: Node) -> void:
				body.take_damage(dmg, pid)
		)
		get_tree().create_timer(delay).timeout.connect(func() -> void:
			_spawn_nova_fx(impact, shell_radius, Color(1.0, 0.5, 0.2))
			_fx(&"explosion_shell", impact, shell_radius / 12.0)
		)
	_place_tower(spell, slot_index, cast_pos, Color(0.85, 0.35, 0.2),
		SpellLibrary.get_value(spell, "shot_interval"), fire_shell, MORTAR_VISUAL_SCALE)

func _master_builder_bonus() -> float:
	for spell in GameManager.player(player_id).spell_book.active_spells:
		if spell != null and spell.id == &"fortify_master_builder":
			return SpellLibrary.get_value(spell, "tower_bonus", -1, self)
	return 0.0
