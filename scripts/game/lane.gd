extends Node2D

const DAMAGE_NUMBER_SCENE: PackedScene = preload("res://scenes/fx/damage_number.tscn")
const WAVE_UPGRADE_UI_SCRIPT: GDScript = preload("res://scripts/ui/wave_upgrade_ui.gd")

const LANE_WIDTH: float = LaneConstants.LANE_WIDTH
const LANE_HEIGHT: float = LaneConstants.LANE_HEIGHT
const LANE_MARGIN_TOP: float = LaneConstants.LANE_MARGIN_TOP
const LANE_MARGIN_BOTTOM: float = LaneConstants.LANE_MARGIN_BOTTOM

@export var player_id: int = 0
@export var spawn_enabled: bool = true

@onready var hero: Node2D = $Hero
@onready var base: Node2D = $Base
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var wave_spawner: Node2D = $WaveSpawner
@onready var hud: CanvasLayer = $HUD
@onready var level_up_screen: CanvasLayer = $LevelUpScreen
@onready var spawn_panel: CanvasLayer = $SpawnPanel
@onready var spell_bar: CanvasLayer = $SpellBar
@onready var game_over_screen: CanvasLayer = $GameOverScreen
@onready var radial_wheel: CanvasLayer = $RadialWheel
@onready var minimap: CanvasLayer = $Minimap

var hero_select_screen: Node = null
var draft_screen: Node = null
var pending_levels: Array[int] = []
var is_choice_active: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_setup_lane_layout.call_deferred()

	hero.player_id = player_id
	base.team_id = player_id
	wave_spawner.player_id = player_id
	hud.player_id = player_id
	spawn_panel.player_id = player_id
	spawn_panel.spawn_point = spawn_point
	spell_bar.player_id = player_id
	game_over_screen.player_id = player_id
	if spawn_enabled:
		radial_wheel.player_id = player_id
		radial_wheel.process_mode = Node.PROCESS_MODE_ALWAYS
		if player_id == 0:
			radial_wheel.mouse_spawn_pressed.connect(_on_wheel_mouse_spawn)
	else:
		radial_wheel.process_mode = Node.PROCESS_MODE_DISABLED
		hud.set_gold_visible(false)
	minimap.player_id = player_id
	# UI des améliorations de vagues (cagnotte + vote), construite en code
	var wave_upgrade_ui = WAVE_UPGRADE_UI_SCRIPT.new()
	wave_upgrade_ui.player_id = player_id
	add_child(wave_upgrade_ui)

	hero.add_to_group("hero_" + str(player_id))
	base.add_to_group("base_team_" + str(player_id))
	add_to_group("lane_" + str(player_id))

	var sb := GameManager.player(player_id).spell_book
	level_up_screen.spell_book = sb
	level_up_screen.player_id = player_id
	spell_bar.spell_book = sb

	EventBus.hero_leveled_up.connect(_on_hero_leveled_up)
	EventBus.match_ended.connect(_on_match_ended)
	EventBus.damage_dealt.connect(_on_damage_dealt)

	if has_node("HeroSelectScreen"):
		hero_select_screen = $HeroSelectScreen
		hero_select_screen.process_mode = Node.PROCESS_MODE_ALWAYS
		hero_select_screen.player_id = player_id
		if player_id == 0:
			get_tree().paused = true
		hero_select_screen.hero_chosen.connect(_on_hero_chosen)
	else:
		hero.archetype = HeroLibrary.get_by_id(&"hero_bruiser")
		_setup_draft_screen()

	level_up_screen.spell_chosen.connect(_on_spell_chosen)
	spell_bar.spell_ranked_up.connect(_on_spell_ranked_up)

func _setup_lane_layout() -> void:
	var vp_size := get_viewport_rect().size
	if vp_size == Vector2.ZERO:
		_setup_lane_layout.call_deferred()
		return
	var mid_y := LANE_HEIGHT / 2.0
	($Background as ColorRect).position = Vector2(-2000.0, -1000.0)
	($Background as ColorRect).size = Vector2(LANE_WIDTH + 4000.0, LANE_HEIGHT + 2000.0)
	($LaneBg as ColorRect).position = Vector2.ZERO
	($LaneBg as ColorRect).size = Vector2(LANE_WIDTH, LANE_HEIGHT)
	$SpawnPoint.position = Vector2(LANE_MARGIN_TOP, mid_y)
	$Base.position = Vector2(LANE_WIDTH - LANE_MARGIN_BOTTOM, mid_y)
	$Hero.position = Vector2(LANE_WIDTH - 280.0, mid_y)
	$Hero.spawn_position = $Hero.global_position
	$Hero.lane_bounds = Vector2(LANE_WIDTH, LANE_HEIGHT)
	$Hero.setup_camera_limits(LANE_WIDTH, LANE_HEIGHT, vp_size)

func _on_hero_chosen(archetype: HeroArchetype) -> void:
	hero.archetype = archetype
	hero_select_screen.queue_free()
	hero_select_screen = null
	_setup_draft_screen()

func _setup_draft_screen() -> void:
	if has_node("DraftScreen"):
		draft_screen = $DraftScreen
		draft_screen.process_mode = Node.PROCESS_MODE_ALWAYS
		draft_screen.player_id = player_id
		draft_screen.families_confirmed.connect(_on_families_confirmed)
	else:
		GameManager.player(player_id).spell_book.set_chosen_families([&"DPS"])

func _on_families_confirmed(families: Array[StringName]) -> void:
	GameManager.player(player_id).spell_book.set_chosen_families(families)
	draft_screen.queue_free()
	draft_screen = null
	var other_lane := get_tree().get_first_node_in_group("lane_" + str(1 - player_id))
	var other_busy: bool = other_lane != null and (
		other_lane.get("draft_screen") != null or
		other_lane.get("hero_select_screen") != null
	)
	if not other_busy:
		get_tree().paused = false

func _on_hero_leveled_up(pid: int, new_level: int) -> void:
	if pid != player_id:
		return
	pending_levels.append(new_level)
	_show_next_level_up()

func _show_next_level_up() -> void:
	if is_choice_active or pending_levels.is_empty():
		return
	is_choice_active = true
	var sb := GameManager.player(player_id).spell_book
	var level: int = pending_levels.pop_front()
	if sb.is_ulti_level(level) or sb.has_free_active_slot():
		var choices := sb.get_level_up_choices(level)
		if choices.is_empty():
			# Ex. aucune famille draftée n'a d'ulti : rien à choisir, on passe.
			is_choice_active = false
			_show_next_level_up()
			return
		level_up_screen.show_choices(level, choices)
	else:
		spell_bar.show_rank_up_buttons(level)

func _on_spell_chosen(level: int, spell: SpellData) -> void:
	GameManager.player(player_id).spell_book.apply_choice(level, spell)
	is_choice_active = false
	_show_next_level_up()

func _on_spell_ranked_up() -> void:
	is_choice_active = false
	_show_next_level_up()

func _unhandled_input(event: InputEvent) -> void:
	if player_id == 0:
		if spawn_enabled:
			# Roue radiale — Tab ouvre / ferme (bascule, pas besoin de maintenir)
			if event is InputEventKey and event.physical_keycode == KEY_TAB \
					and event.pressed and not event.echo:
				if radial_wheel.visible:
					radial_wheel.close()
				else:
					radial_wheel.open(spawn_panel.get_wheel_pages())
		# Rank-up — Ctrl + 1/2/3/4
		if not radial_wheel.visible and event is InputEventKey and event.pressed and not event.echo:
			if Input.is_key_pressed(KEY_CTRL):
				match event.physical_keycode:
					KEY_1: spell_bar.try_rank_up_slot(0)
					KEY_2: spell_bar.try_rank_up_slot(1)
					KEY_3: spell_bar.try_rank_up_slot(2)
					KEY_4: spell_bar.try_rank_up_slot(3)
	else:
		if spawn_enabled:
			# Roue radiale — LT pour ouvrir/fermer
			if event.is_action_pressed("p2_wheel_open"):
				radial_wheel.open(spawn_panel.get_wheel_pages())
			elif event.is_action_released("p2_wheel_open"):
				radial_wheel.close()
			# Spawner depuis la roue — A (spell_1) ou Y (spell_3), roue reste ouverte
			if radial_wheel.visible:
				if event.is_action_pressed("p2_spell_1"):
					_wheel_spawn(1, false)
				elif event.is_action_pressed("p2_spell_3"):
					_wheel_spawn_max(false)
		# Rank-up — RT + A/B/X/Y (quand roue fermée)
		if not radial_wheel.visible and Input.is_action_pressed("p2_modifier"):
			if event.is_action_pressed("p2_spell_1"): spell_bar.try_rank_up_slot(0)
			elif event.is_action_pressed("p2_spell_2"): spell_bar.try_rank_up_slot(1)
			elif event.is_action_pressed("p2_spell_3"): spell_bar.try_rank_up_slot(2)
			elif event.is_action_pressed("p2_spell_4"): spell_bar.try_rank_up_slot(3)

func _wheel_spawn(count: int, auto_close: bool = true) -> void:
	var entry: RadialWheelEntry = radial_wheel.get_selected()
	if entry:
		spawn_panel.send_monster(entry.monster_id, count)
	if auto_close:
		radial_wheel.close()

## "Max" = autant que le permettent l'or ET le stock (send_monster s'arrête au premier échec).
func _wheel_spawn_max(auto_close: bool = true) -> void:
	var entry: RadialWheelEntry = radial_wheel.get_selected()
	if entry:
		spawn_panel.send_monster(entry.monster_id, MonsterRoster.get_max_stock(entry.monster_id))
	if auto_close:
		radial_wheel.close()

## Souris : la roue reste ouverte après un envoi (on enchaîne ; Tab / Échap / clic
## hors de la roue pour fermer).
func _on_wheel_mouse_spawn(is_max: bool) -> void:
	if is_max:
		_wheel_spawn_max(false)
	else:
		_wheel_spawn(1, false)

## Fait apparaître dans CETTE lane un monstre du roster (MonsterRoster), au palier
## donné, envoyé par sender_team_id (-1 = IA de survie). Essaim : plusieurs unités.
func receive_monster(monster_id: StringName, tier: int = 1, sender_team_id: int = -1) -> void:
	for i in MonsterRoster.get_count(monster_id):
		var unit := MonsterRoster.get_scene(monster_id).instantiate()
		unit.player_id = player_id
		unit.sender_team_id = sender_team_id
		MonsterRoster.configure(unit, monster_id, tier)
		unit.position = spawn_point.position + Vector2(randf_range(-20.0, 20.0), randf_range(-14.0, 14.0))
		add_child(unit)
		MonsterRoster.apply_visual(unit, monster_id)

func _on_match_ended(winning_team_id: int) -> void:
	var tween := create_tween()
	var offsets := [
		Vector2(12.0, -7.0), Vector2(-12.0, 9.0), Vector2(9.0, -11.0),
		Vector2(-9.0, 7.0), Vector2(6.0, -5.0), Vector2(-5.0, 3.0), Vector2.ZERO
	]
	for offset in offsets:
		tween.tween_property(self, "position", offset, 0.05)
	var my_team_id := GameManager.team_of(player_id).team_id
	if winning_team_id != my_team_id:
		base.modulate = Color(3.0, 0.2, 0.2, 1.0)
		var base_tween := create_tween()
		base_tween.tween_property(base, "modulate", Color(1.0, 0.1, 0.1, 1.0), 1.0)

func _on_damage_dealt(world_pos: Vector2, amount: float, source_player_id: int) -> void:
	if source_player_id != player_id or amount <= 0.0:
		return
	var dn := DAMAGE_NUMBER_SCENE.instantiate()
	dn.amount = amount
	dn.global_position = world_pos + Vector2(randf_range(-6.0, 6.0), -10.0)
	add_child(dn)
