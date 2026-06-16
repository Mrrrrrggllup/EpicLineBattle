extends Node2D

const DAMAGE_NUMBER_SCENE: PackedScene = preload("res://scenes/fx/damage_number.tscn")

@export var player_id: int = 0

@onready var hero: Node2D = $Hero
@onready var base: Node2D = $Base
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var wave_spawner: Node2D = $WaveSpawner
@onready var hud: CanvasLayer = $HUD
@onready var level_up_screen: CanvasLayer = $LevelUpScreen
@onready var spawn_panel: CanvasLayer = $SpawnPanel
@onready var spell_bar: CanvasLayer = $SpellBar
@onready var game_over_screen: CanvasLayer = $GameOverScreen

var draft_screen: Node = null
var pending_levels: Array[int] = []
var is_choice_active: bool = false

func _ready() -> void:
	# Defer so the viewport rect is fully initialized before we read its size
	_reposition_for_viewport.call_deferred()

	# Propagate player_id to all children that need it
	hero.player_id = player_id
	base.player_id = player_id
	wave_spawner.player_id = player_id
	hud.player_id = player_id
	spawn_panel.player_id = player_id
	spawn_panel.spawn_point = spawn_point
	spell_bar.player_id = player_id
	game_over_screen.player_id = player_id

	# Per-player groups for tree-wide lookups across SubViewports
	hero.add_to_group("hero_" + str(player_id))
	base.add_to_group("base_" + str(player_id))
	add_to_group("lane_" + str(player_id))

	# Wire spell_book references
	var sb := GameManager.player(player_id).spell_book
	level_up_screen.spell_book = sb
	spell_bar.spell_book = sb

	EventBus.hero_leveled_up.connect(_on_hero_leveled_up)
	# Only player 0 spawns damage numbers to avoid duplicates in splitscreen
	if player_id == 0:
		EventBus.damage_dealt.connect(_on_damage_dealt)

	if has_node("DraftScreen"):
		draft_screen = $DraftScreen
		# ALWAYS mode so buttons respond to clicks even when tree is paused
		draft_screen.process_mode = Node.PROCESS_MODE_ALWAYS
		if player_id == 0:
			get_tree().paused = true
		draft_screen.families_confirmed.connect(_on_families_confirmed)
	else:
		# No draft screen: auto-pick a default family so spells can appear
		GameManager.player(player_id).spell_book.set_chosen_families([&"DPS"])

	level_up_screen.spell_chosen.connect(_on_spell_chosen)
	spell_bar.spell_ranked_up.connect(_on_spell_ranked_up)

func _reposition_for_viewport() -> void:
	var vp_size := get_viewport_rect().size
	if vp_size == Vector2.ZERO:
		# Viewport not ready yet, retry next frame
		_reposition_for_viewport.call_deferred()
		return
	var cx := vp_size.x / 2.0
	($Background as ColorRect).position = Vector2.ZERO
	($Background as ColorRect).size = vp_size
	($LaneBg as ColorRect).position = Vector2.ZERO
	($LaneBg as ColorRect).size = vp_size
	$Hero.position = Vector2(cx, vp_size.y * 0.55)
	$Base.position = Vector2(cx, vp_size.y - 40.0)
	$SpawnPoint.position = Vector2(cx, 40.0)

func _on_families_confirmed(families: Array[StringName]) -> void:
	GameManager.player(player_id).spell_book.set_chosen_families(families)
	draft_screen.queue_free()
	if player_id == 0:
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
		level_up_screen.show_choices(level, sb.get_level_up_choices(level))
	else:
		spell_bar.show_rank_up_buttons(level)

func _on_spell_chosen(level: int, spell: SpellData) -> void:
	GameManager.player(player_id).spell_book.apply_choice(level, spell)
	is_choice_active = false
	_show_next_level_up()

func _on_spell_ranked_up() -> void:
	is_choice_active = false
	_show_next_level_up()

func receive_unit(unit_scene: PackedScene) -> void:
	var unit := unit_scene.instantiate()
	unit.player_id = player_id
	unit.position = spawn_point.position + Vector2(randf_range(-20.0, 20.0), randf_range(-10.0, 10.0))
	add_child(unit)

func _on_damage_dealt(world_pos: Vector2, amount: float) -> void:
	if amount <= 0.0:
		return
	var dn := DAMAGE_NUMBER_SCENE.instantiate()
	dn.amount = amount
	dn.global_position = world_pos + Vector2(randf_range(-6.0, 6.0), -10.0)
	add_child(dn)
