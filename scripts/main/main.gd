extends Node2D

const DAMAGE_NUMBER_SCENE: PackedScene = preload("res://scenes/fx/damage_number.tscn")

var player_id: int = 0

@onready var draft_screen: CanvasLayer = $DraftScreen
@onready var level_up_screen: CanvasLayer = $LevelUpScreen
@onready var spell_bar: CanvasLayer = $SpellBar

var pending_levels: Array[int] = []
var is_choice_active: bool = false

func _ready() -> void:
	var sb := GameManager.player(player_id).spell_book
	level_up_screen.spell_book = sb
	spell_bar.spell_book = sb

	get_tree().paused = true
	draft_screen.families_confirmed.connect(_on_families_confirmed)
	level_up_screen.spell_chosen.connect(_on_spell_chosen)
	spell_bar.spell_ranked_up.connect(_on_spell_ranked_up)
	EventBus.hero_leveled_up.connect(_on_hero_leveled_up)
	EventBus.damage_dealt.connect(_on_damage_dealt)

func _on_families_confirmed(families: Array[StringName]) -> void:
	GameManager.player(player_id).spell_book.set_chosen_families(families)
	draft_screen.queue_free()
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

func _on_damage_dealt(world_pos: Vector2, amount: float) -> void:
	if amount <= 0.0:
		return
	var dn := DAMAGE_NUMBER_SCENE.instantiate()
	dn.amount = amount
	dn.global_position = world_pos + Vector2(randf_range(-6.0, 6.0), -10.0)
	add_child(dn)
