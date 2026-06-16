extends CanvasLayer

signal spell_ranked_up()

const GLOBE_SIZE: float = 64.0
const BAR_TOTAL_WIDTH: float = 424.0

var player_id: int = 0
var spell_book: SpellBook

@onready var hp_fill: ColorRect = $MainContainer/Row/Globe/HPFill
@onready var hp_label: Label = $MainContainer/Row/Globe/HPLabel
@onready var xp_fill: ColorRect = $MainContainer/XPBarContainer/XPBarFill

var _cooldown_overlays: Array[ColorRect] = []
var _spell_labels: Array[Label] = []
var _level_labels: Array[Label] = []
var _passive_icons: Array[Label] = []
var _rank_buttons: Array[Button] = []
var _pending_rank_up_level: int = 0
var _hero: Node = null

func _ready() -> void:
	_hero = get_tree().get_first_node_in_group("hero_" + str(player_id))

	var slot_names: Array[String] = ["Slot1", "Slot2", "Slot3", "Slot4", "SlotUlti"]
	var row := $MainContainer/Row
	for i in slot_names.size():
		var panel := row.get_node(slot_names[i])
		_cooldown_overlays.append(panel.get_node("CooldownOverlay") as ColorRect)
		_spell_labels.append(panel.get_node("SpellLabel") as Label)
		_level_labels.append(panel.get_node("LevelLabel") as Label)
		_passive_icons.append(panel.get_node("PassiveIcon") as Label)
		var btn := panel.get_node("RankUpButton") as Button
		_rank_buttons.append(btn)
		btn.pressed.connect(_on_rank_up_button_pressed.bind(i))

	EventBus.hero_health_changed.connect(_on_hero_health_changed)
	EventBus.hero_xp_changed.connect(_on_hero_xp_changed)
	EventBus.spell_equipped.connect(_on_spell_equipped)
	EventBus.spells_changed.connect(_on_spells_changed)

	if _hero:
		_on_hero_health_changed(player_id, _hero.health, _hero.max_health)
	var ps := GameManager.player(player_id)
	_on_hero_xp_changed(player_id, ps.hero_xp, ps.xp_required_for_level(ps.hero_level), ps.hero_level)

func _process(_delta: float) -> void:
	if _hero == null:
		_hero = get_tree().get_first_node_in_group("hero_" + str(player_id))
	_update_cooldown_overlay()

func _update_cooldown_overlay() -> void:
	if _hero == null or spell_book == null:
		return
	for i in spell_book.active_spells.size():
		var ratio: float = _hero.get_spell_cooldown_ratio(i)
		_cooldown_overlays[i].offset_bottom = GLOBE_SIZE * ratio

func _on_hero_health_changed(pid: int, current: float, max_hp: float) -> void:
	if pid != player_id:
		return
	var ratio: float = clamp(current / max_hp, 0.0, 1.0) if max_hp > 0.0 else 0.0
	(hp_fill.material as ShaderMaterial).set_shader_parameter("fill_ratio", ratio)
	hp_label.text = "%d/%d" % [ceili(current), int(max_hp)]

func _on_hero_xp_changed(pid: int, current_xp: float, xp_required: float, _level: int) -> void:
	if pid != player_id:
		return
	var ratio: float = clamp(current_xp / xp_required, 0.0, 1.0) if xp_required > 0.0 else 0.0
	xp_fill.offset_right = BAR_TOTAL_WIDTH * ratio

func _on_spell_equipped(pid: int, slot_index: int, spell: SpellData) -> void:
	if pid != player_id:
		return
	if slot_index >= _spell_labels.size():
		return
	_spell_labels[slot_index].text = spell.name.substr(0, 7)
	_passive_icons[slot_index].visible = spell.is_passive
	_level_labels[slot_index].text = "★ %d" % spell.level
	_level_labels[slot_index].visible = true

func _on_spells_changed(pid: int) -> void:
	if pid != player_id or spell_book == null:
		return
	for i in spell_book.active_spells.size():
		var spell: SpellData = spell_book.active_spells[i]
		if spell != null:
			_level_labels[i].text = "★ %d" % spell.level
			_level_labels[i].visible = true
	if spell_book.ulti_spell != null:
		_spell_labels[4].text = spell_book.ulti_spell.name.substr(0, 7)
		_passive_icons[4].visible = spell_book.ulti_spell.is_passive
		_level_labels[4].text = "★ %d" % spell_book.ulti_spell.level
		_level_labels[4].visible = true

func show_rank_up_buttons(level: int) -> void:
	if spell_book == null:
		return
	_pending_rank_up_level = level
	for i in spell_book.active_spells.size():
		if spell_book.active_spells[i] != null:
			_rank_buttons[i].visible = true

func hide_rank_up_buttons() -> void:
	for btn in _rank_buttons:
		btn.visible = false

func _on_rank_up_button_pressed(slot_index: int) -> void:
	if spell_book == null:
		return
	var spell: SpellData = spell_book.active_spells[slot_index] if slot_index < spell_book.active_spells.size() else null
	if spell == null:
		return
	spell_book.apply_choice(_pending_rank_up_level, spell)
	hide_rank_up_buttons()
	spell_ranked_up.emit()
