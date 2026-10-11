extends CanvasLayer

signal spell_ranked_up()

const GLOBE_SIZE: float = 64.0
const BAR_TOTAL_WIDTH: float = 424.0
const KEYBOARD_LABELS: Array[String] = ["1", "2", "3", "4", "R"]
const GAMEPAD_LABELS: Array[String] = ["A", "B", "X", "Y", "R1"]

var player_id: int = 0:
	set(v):
		player_id = v
		_hero = null
		if is_node_ready():
			_update_key_labels()

var spell_book: SpellBook

@onready var hp_fill: ColorRect = $MainContainer/Row/Globe/HPFill
@onready var hp_label: Label = $MainContainer/Row/Globe/HPLabel
@onready var xp_fill: ColorRect = $MainContainer/XPBarContainer/XPBarFill
@onready var stats_label: Label = $MainContainer/StatsLabel

var _cooldown_overlays: Array[ColorRect] = []
var _spell_labels: Array[Label] = []
var _level_labels: Array[Label] = []
var _passive_icons: Array[Label] = []
var _rank_buttons: Array[Button] = []
var _key_labels: Array[Label] = []
var _icon_rects: Array[TextureRect] = []
var _rank_tweens: Array = []
var _pending_rank_up_level: int = 0
var _hero: Node = null
var _shield_bar: ColorRect = null
var _slot_panels: Array[Control] = []
const SILENCE_OVERLAY_COLOR := Color(0.45, 0.15, 0.6, 0.8)
var _overlay_color: Color  # couleur d'origine du voile de cooldown
# Infobulle au survol souris d'un slot (joueur 0 uniquement)
var _tooltip: PanelContainer
var _tooltip_label: RichTextLabel
var _tooltip_key: String = ""  # "slot:id:rang" affiché, pour ne pas reconstruire le texte chaque frame

func _ready() -> void:
	_hero = get_tree().get_first_node_in_group("hero_" + str(player_id))
	# Chaque instance a son propre ShaderMaterial — évite la contamination en splitscreen
	hp_fill.material = hp_fill.material.duplicate()
	# Barre bouclier grise dans le globe HP (superposée, depuis le haut)
	var globe := hp_fill.get_parent().get_parent()
	_shield_bar = ColorRect.new()
	_shield_bar.color = Color(0.65, 0.65, 0.7, 0.55)
	_shield_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_bar.offset_left = 0.0
	_shield_bar.offset_top = 0.0
	_shield_bar.offset_right = GLOBE_SIZE
	_shield_bar.offset_bottom = 0.0
	_shield_bar.visible = false
	globe.add_child(_shield_bar)

	var rank_style := StyleBoxFlat.new()
	rank_style.bg_color = Color(0.55, 0.4, 0.0, 0.9)
	rank_style.corner_radius_top_left = 4
	rank_style.corner_radius_top_right = 4
	rank_style.corner_radius_bottom_right = 4
	rank_style.corner_radius_bottom_left = 4

	var slot_names: Array[String] = ["Slot1", "Slot2", "Slot3", "Slot4", "SlotUlti"]
	var row := $MainContainer/Row
	for i in slot_names.size():
		var panel := row.get_node(slot_names[i])
		_slot_panels.append(panel as Control)
		_cooldown_overlays.append(panel.get_node("CooldownOverlay") as ColorRect)
		_spell_labels.append(panel.get_node("SpellLabel") as Label)
		_level_labels.append(panel.get_node("LevelLabel") as Label)
		_passive_icons.append(panel.get_node("PassiveIcon") as Label)
		_key_labels.append(panel.get_node("KeyLabel") as Label)

		var icon_rect := TextureRect.new()
		icon_rect.anchor_right = 1.0
		icon_rect.anchor_bottom = 1.0
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.modulate = Color(1.0, 1.0, 1.0, 0.9)
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(icon_rect)
		panel.move_child(icon_rect, 0)
		_icon_rects.append(icon_rect)

		var btn := panel.get_node("RankUpButton") as Button
		_rank_buttons.append(btn)
		btn.pressed.connect(try_rank_up_slot.bind(i))
		btn.add_theme_stylebox_override("normal", rank_style)
		btn.add_theme_stylebox_override("hover", rank_style)
		btn.add_theme_stylebox_override("pressed", rank_style)
		btn.add_theme_color_override("font_color", Color(1.0, 0.85, 0.1))
		btn.add_theme_font_size_override("font_size", 24)

	_overlay_color = _cooldown_overlays[0].color
	EventBus.hero_health_changed.connect(_on_hero_health_changed)
	EventBus.hero_xp_changed.connect(_on_hero_xp_changed)
	EventBus.spell_equipped.connect(_on_spell_equipped)
	EventBus.spells_changed.connect(_on_spells_changed)

	if _hero:
		_on_hero_health_changed(player_id, _hero.health, _hero.max_health)
	var ps := GameManager.player(player_id)
	_on_hero_xp_changed(player_id, ps.hero_xp, ps.xp_required_for_level(ps.hero_level), ps.hero_level)

	_update_key_labels()
	_build_tooltip()

func _process(_delta: float) -> void:
	if _hero == null:
		_hero = get_tree().get_first_node_in_group("hero_" + str(player_id))
		if _hero != null:
			_update_stats_label()
	_update_cooldown_overlay()
	_update_shield_bar()
	_update_tooltip()

# --- Infobulle des spells ---

func _build_tooltip() -> void:
	_tooltip = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.06, 0.1, 0.95)
	style.border_color = Color(0.45, 0.45, 0.55, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8.0)
	_tooltip.add_theme_stylebox_override("panel", style)
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.visible = false
	_tooltip_label = RichTextLabel.new()
	_tooltip_label.bbcode_enabled = true
	_tooltip_label.fit_content = true
	_tooltip_label.scroll_active = false
	_tooltip_label.custom_minimum_size = Vector2(260.0, 0.0)
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_label.add_theme_font_size_override("normal_font_size", 13)
	_tooltip_label.add_theme_font_size_override("bold_font_size", 14)
	_tooltip.add_child(_tooltip_label)
	add_child(_tooltip)  # dernier enfant → au-dessus du reste de la SpellBar

func _update_tooltip() -> void:
	# Souris = joueur 0 uniquement (le joueur 2 joue à la manette)
	if not PlayerInput.uses_keyboard_mouse(player_id) or spell_book == null:
		_hide_tooltip()
		return
	var mouse := get_viewport().get_mouse_position()
	for i in _slot_panels.size():
		var panel := _slot_panels[i]
		if not panel.is_visible_in_tree() or not panel.get_global_rect().has_point(mouse):
			continue
		var spell := spell_book.get_spell_in_slot(i)
		if spell == null:
			break
		var key := "%d:%s:%d" % [i, spell.id, spell.level]
		if key != _tooltip_key:
			_tooltip_key = key
			_tooltip_label.text = _tooltip_text(spell)
			_tooltip.reset_size()
		_tooltip.visible = true
		_place_tooltip(panel.get_global_rect())
		return
	_hide_tooltip()

func _hide_tooltip() -> void:
	if _tooltip and _tooltip.visible:
		_tooltip.visible = false
	_tooltip_key = ""

## Au-dessus du slot, centré, sans sortir de l'écran.
func _place_tooltip(slot_rect: Rect2) -> void:
	var vp := get_viewport().get_visible_rect().size
	var size := _tooltip.size
	var pos := Vector2(
		slot_rect.position.x + slot_rect.size.x * 0.5 - size.x * 0.5,
		slot_rect.position.y - size.y - 8.0
	)
	pos.x = clampf(pos.x, 4.0, maxf(4.0, vp.x - size.x - 4.0))
	pos.y = maxf(pos.y, 4.0)
	_tooltip.position = pos

## Valeurs "pures" du spell (sans bonus d'archétype), comme LevelUpScreen.
func _tooltip_text(spell: SpellData) -> String:
	var kind := "Actif"
	if spell.is_ulti:
		kind = "Ultime"
	elif spell.is_passive:
		# Les passifs Assist profitent à toute l'équipe (cf. SPELLBOOK)
		kind = "Passif d'équipe" if spell.family == &"Assist" else "Passif"
	var lines: Array[String] = [
		"[b]%s[/b]  [color=#fc6]Rang %d[/color]" % [spell.name, spell.level],
		"[color=#999]%s · %s[/color]" % [kind, spell.family],
		SpellLibrary.format_description(spell),
	]
	var details: Array[String] = []
	if spell.base_values.has("cooldown"):
		details.append("Recharge %s s" % _fmt_number(SpellLibrary.get_value(spell, "cooldown")))
	if spell.cast_range > 0.0:
		details.append("Portée %d" % int(spell.cast_range))
	if not details.is_empty():
		lines.append("[color=#999]%s[/color]" % "  ·  ".join(details))
	return "\n".join(lines)

func _fmt_number(n: float) -> String:
	return str(int(n)) if is_equal_approx(n, roundf(n)) else "%.1f" % n

func _update_key_labels() -> void:
	if _key_labels.is_empty():
		return
	var labels := GAMEPAD_LABELS if PlayerInput.uses_gamepad(player_id) else KEYBOARD_LABELS
	for i in _key_labels.size():
		_key_labels[i].text = labels[i]

func _update_shield_bar() -> void:
	if _shield_bar == null or _hero == null:
		return
	var sm = _hero.get("status_manager")
	if sm and sm.has_status(&"shield"):
		var remaining: float = sm.get_status_value(&"shield")
		var ratio: float = clamp(remaining / maxf(_hero.max_health, 1.0), 0.0, 1.0)
		_shield_bar.offset_bottom = GLOBE_SIZE * ratio
		_shield_bar.visible = true
	else:
		_shield_bar.visible = false

func _update_cooldown_overlay() -> void:
	if _hero == null or spell_book == null:
		return
	# 4 slots actifs + slot ulti (SpellBook.ULTI_SLOT)
	var silenced: int = _hero.get_silenced_slot() if _hero.has_method("get_silenced_slot") else -1
	for i in _cooldown_overlays.size():
		var ratio: float = _hero.get_spell_cooldown_ratio(i)
		# Slot bloqué par un Saboteur : voile violet plein
		if i == silenced:
			ratio = 1.0
		_cooldown_overlays[i].offset_bottom = GLOBE_SIZE * ratio
		_cooldown_overlays[i].color = SILENCE_OVERLAY_COLOR if i == silenced else _overlay_color

func _on_hero_health_changed(pid: int, current: float, max_hp: float) -> void:
	if pid != player_id:
		return
	var ratio: float = clamp(current / max_hp, 0.0, 1.0) if max_hp > 0.0 else 0.0
	(hp_fill.material as ShaderMaterial).set_shader_parameter("fill_ratio", ratio)
	hp_label.text = "%d/%d" % [ceili(current), int(max_hp)]
	_update_stats_label()

func _update_stats_label() -> void:
	if _hero == null:
		return
	stats_label.text = "ATK %.1f  |  DEF %d%%  |  SPD %d" % [
		_hero.attack_damage,
		int(_hero.armor * 100),
		int(_hero.speed)
	]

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
	_passive_icons[slot_index].visible = spell.is_passive
	_level_labels[slot_index].text = "★ %d" % spell.level
	_level_labels[slot_index].visible = true
	_set_slot_icon(slot_index, spell)

func _on_spells_changed(pid: int) -> void:
	if pid != player_id or spell_book == null:
		return
	for i in spell_book.active_spells.size():
		var spell: SpellData = spell_book.active_spells[i]
		if spell != null:
			_level_labels[i].text = "★ %d" % spell.level
			_level_labels[i].visible = true
			_set_slot_icon(i, spell)
	if spell_book.ulti_spell != null:
		var ulti := spell_book.ulti_spell
		_passive_icons[4].visible = ulti.is_passive
		_level_labels[4].text = "★ %d" % ulti.level
		_level_labels[4].visible = true
		_set_slot_icon(4, ulti)

func _set_slot_icon(slot_index: int, spell: SpellData) -> void:
	var icon_rect := _icon_rects[slot_index]
	var tex: Texture2D = null
	var icon_path := "res://assets/sprites/icons/%s.svg" % spell.id
	if ResourceLoader.exists(icon_path):
		tex = load(icon_path)
	if tex:
		icon_rect.texture = tex
		_spell_labels[slot_index].visible = false
	else:
		icon_rect.texture = null
		_spell_labels[slot_index].text = spell.name.substr(0, 7)
		_spell_labels[slot_index].visible = true

func show_rank_up_buttons(level: int) -> void:
	if spell_book == null:
		return
	_pending_rank_up_level = level
	for t in _rank_tweens:
		t.kill()
	_rank_tweens.clear()
	for i in spell_book.active_spells.size():
		if spell_book.active_spells[i] != null:
			_rank_buttons[i].visible = true
			var tween := create_tween().set_loops()
			tween.tween_property(_rank_buttons[i], "modulate", Color(1.5, 1.2, 0.1), 0.5)
			tween.tween_property(_rank_buttons[i], "modulate", Color.WHITE, 0.5)
			_rank_tweens.append(tween)

func hide_rank_up_buttons() -> void:
	for t in _rank_tweens:
		t.kill()
	_rank_tweens.clear()
	_pending_rank_up_level = 0
	for btn in _rank_buttons:
		btn.visible = false
		btn.modulate = Color.WHITE

func try_rank_up_slot(slot_index: int) -> void:
	if _pending_rank_up_level == 0 or spell_book == null:
		return
	if slot_index >= spell_book.active_spells.size():
		return
	var spell: SpellData = spell_book.active_spells[slot_index]
	if spell == null:
		return
	spell_book.apply_choice(_pending_rank_up_level, spell)
	hide_rank_up_buttons()
	spell_ranked_up.emit()
