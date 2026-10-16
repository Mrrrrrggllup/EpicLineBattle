extends CanvasLayer

## Barre de sorts (Phase 5, habillage Foozle UI « Lucifer » depuis la phase polish) :
## cadre Hotbar retouché avec sphère de vie (gauche), sphère de bouclier (droite), barre
## d'XP (haut, « Niv. N »), 4 sorts + ulti dans les 5 cases. Construite en code : ×3 en
## plein écran, ×2 dans une vue d'écran partagé (360 px de haut).

signal spell_ranked_up()

const KEYBOARD_LABELS: Array[String] = ["1", "2", "3", "4", "R"]
const GAMEPAD_LABELS: Array[String] = ["A", "B", "X", "Y", "R1"]

# --- Cadre Foozle retouché (assets/sprites/ui/hotbar_5.png, 178×40 : sans les logos de
# souris, 5 cases au lieu de 6 ; coordonnées en pixels de cette image) ---
const FRAME_TEX: Texture2D = preload("res://assets/sprites/ui/hotbar_5.png")
const HP_TEX: Texture2D = preload("res://assets/third_party/foozle_ui/HUD/Hotbar/MainBars/Png/MainBars1.png")
const SHIELD_TEX: Texture2D = preload("res://assets/third_party/foozle_ui/HUD/Hotbar/MainBars/Png/MainBars3.png")
const EMPTY_GLOBE_TEX: Texture2D = preload("res://assets/third_party/foozle_ui/HUD/Hotbar/MainBars/Png/MainBars4.png")
const XP_TEX: Texture2D = preload("res://assets/third_party/foozle_ui/HUD/Hotbar/LevelBar/Png/LevelBar.png")
const XP_BG_TEX: Texture2D = preload("res://assets/third_party/foozle_ui/HUD/Hotbar/LevelBar/Png/LevelBarBackground.png")
const SLOT_BG_TEX: Texture2D = preload("res://assets/third_party/foozle_ui/HUD/Hotbar/HotbarSkillBackground/Png/HotbarSkillBackground1.png")
const GLOBE_SHADER: Shader = preload("res://shaders/globe_fill.gdshader")
const FRAME_SIZE := Vector2(178.0, 40.0)
const GLOBE_PX: float = 30.0
const HP_GLOBE_POS := Vector2(4.0, 4.0)
const SHIELD_GLOBE_POS := Vector2(144.0, 4.0)
const XP_BAR_POS := Vector2(38.0, 15.0)
const XP_BAR_SIZE := Vector2(102.0, 3.0)
const SLOT_PX: float = 14.0
const SLOT_Y: float = 22.0
## Une case par slot de sort : 0-3 = sorts, 4 = ulti
const SLOT_X: Array[float] = [42.0, 62.0, 82.0, 102.0, 122.0]
const GRIMOIRE = preload("res://scripts/ui/grimoire.gd")
const SILENCE_OVERLAY_COLOR := Color(0.45, 0.15, 0.6, 0.8)
const COOLDOWN_COLOR := Color(0.0, 0.0, 0.0, 0.6)
## En recharge : icône grisée + secondes restantes ; éclair blanc quand le sort est prêt
const COOLDOWN_ICON_TINT := Color(0.42, 0.42, 0.42)
## Textes chiffrés (PV, bouclier, recharges) : Jersey 10 sans lissage, chiffres nets
## (la police par défaut, petite et agrandie sans lissage, confondait 5 et 8)
const NUMBER_FONT_SIZE: int = 20
## Zone des PV / du bouclier : haut des sphères, la partie que le cadre ne recouvre pas
const GLOBE_TEXT_Y: float = 6.0
const GLOBE_TEXT_H: float = 10.0

var player_id: int = 0:
	set(v):
		player_id = v
		_hero = null
		if is_node_ready():
			_update_key_labels()

var spell_book: SpellBook

var _scale: float = 3.0
var _bar: Control
var _hp_fill: TextureRect
var _hp_label: Label
var _shield_fill: TextureRect
var _shield_label: Label
var _xp_fill: TextureRect
var _level_text: Label
var _slot_panels: Array[Control] = []
var _cooldown_overlays: Array[ColorRect] = []
var _cooldown_texts: Array[Label] = []
var _ready_flashes: Array[ColorRect] = []
var _was_ready: Array[bool] = []
var _spell_labels: Array[Label] = []
var _level_labels: Array[Label] = []
var _passive_icons: Array[Label] = []
var _rank_buttons: Array[Button] = []
var _key_labels: Array[Label] = []
var _key_icons: Array[TextureRect] = []
## Icônes de touches (Kenney Input Prompts) — le texte reste en secours si absente
const KEY_GLYPHS_KBM: Array[String] = ["keyboard_1", "keyboard_2", "keyboard_3", "keyboard_4", "keyboard_r"]
const KEY_GLYPHS_PAD: Array[String] = ["xbox_button_color_a", "xbox_button_color_b",
	"xbox_button_color_x", "xbox_button_color_y", "xbox_rb"]
var _icon_rects: Array[TextureRect] = []
var _rank_tweens: Array = []
var _pending_rank_up_level: int = 0
var _hero: Node = null
# Infobulle au survol souris d'un slot (joueur clavier/souris uniquement)
var _tooltip: PanelContainer
var _tooltip_label: RichTextLabel
var _tooltip_key: String = ""  # "slot:id:rang" affiché, pour ne pas reconstruire le texte chaque frame

func _ready() -> void:
	_hero = get_tree().get_first_node_in_group("hero_" + str(player_id))
	# Plein écran ×3 ; vue d'écran partagé (360 px de haut) ×2
	_scale = 3.0 if get_viewport().get_visible_rect().size.y >= 600.0 else 2.0
	_build_bar()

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
	_update_cooldown_overlay()
	_update_shield_globe()
	_update_tooltip()

# --- Construction ---

func _px(v: Vector2) -> Vector2:
	return v * _scale

func _build_bar() -> void:
	var size := _px(FRAME_SIZE)
	_bar = Control.new()
	_bar.anchor_left = 0.5
	_bar.anchor_right = 0.5
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.offset_left = -size.x * 0.5
	_bar.offset_right = size.x * 0.5
	_bar.offset_top = -size.y - 6.0
	_bar.offset_bottom = -6.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_bar)

	# Sphères : fond vide + remplissage (shader), sous le cadre
	_tex_rect(EMPTY_GLOBE_TEX, HP_GLOBE_POS, Vector2.ONE * GLOBE_PX)
	_hp_fill = _globe_fill(HP_TEX, HP_GLOBE_POS)
	_tex_rect(EMPTY_GLOBE_TEX, SHIELD_GLOBE_POS, Vector2.ONE * GLOBE_PX)
	_shield_fill = _globe_fill(SHIELD_TEX, SHIELD_GLOBE_POS)
	# Barre d'XP
	_tex_rect(XP_BG_TEX, XP_BAR_POS, XP_BAR_SIZE)
	_xp_fill = _tex_rect(XP_TEX, XP_BAR_POS, XP_BAR_SIZE)
	# Cases : 4 sorts + l'ulti
	for i in SLOT_X.size():
		_build_slot(i, Vector2(SLOT_X[i], SLOT_Y))
	# Cadre par-dessus (ses fenêtres sont transparentes)
	_tex_rect(FRAME_TEX, Vector2.ZERO, FRAME_SIZE)

	# Textes par-dessus le cadre
	_hp_label = _number_label(Color.WHITE)
	_place(_hp_label, HP_GLOBE_POS + Vector2(0.0, GLOBE_TEXT_Y), Vector2(GLOBE_PX, GLOBE_TEXT_H))
	_shield_label = _number_label(Color(0.85, 0.9, 1.0))
	_place(_shield_label, SHIELD_GLOBE_POS + Vector2(0.0, GLOBE_TEXT_Y), Vector2(GLOBE_PX, GLOBE_TEXT_H))
	_level_text = _label(12, Color(1.0, 0.8, 0.3))
	_place(_level_text, Vector2(XP_BAR_POS.x, 3.0), Vector2(XP_BAR_SIZE.x, 11.0))
	_level_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _tex_rect(tex: Texture2D, pos: Vector2, size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(r, pos, size)
	return r

func _globe_fill(tex: Texture2D, pos: Vector2) -> TextureRect:
	var r := _tex_rect(tex, pos, Vector2.ONE * GLOBE_PX)
	var mat := ShaderMaterial.new()  # un matériau par barre (écran partagé)
	mat.shader = GLOBE_SHADER
	mat.set_shader_parameter("fill_ratio", 1.0)
	r.material = mat
	return r

func _place(node: Control, pos: Vector2, size: Vector2) -> void:
	node.position = _px(pos)
	node.size = _px(size)
	_bar.add_child(node)

func _label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _number_label(color: Color) -> Label:
	var l := _label(NUMBER_FONT_SIZE, color)
	l.add_theme_font_override("font", MenuTheme.title_font())
	l.add_theme_constant_override("outline_size", 6)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _build_slot(index: int, pos: Vector2) -> void:
	var slot := Control.new()
	slot.clip_contents = true
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	_place(slot, pos, Vector2.ONE * SLOT_PX)
	var slot_px := SLOT_PX * _scale
	var bg := TextureRect.new()
	bg.texture = SLOT_BG_TEX
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(bg)
	var icon := TextureRect.new()
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # icônes SVG lisses
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)
	_icon_rects.append(icon)
	var name_label := _slot_label(slot, 9, Color.WHITE)
	name_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.text = ""
	_spell_labels.append(name_label)
	var cooldown := ColorRect.new()
	cooldown.color = COOLDOWN_COLOR
	cooldown.position = Vector2.ZERO
	cooldown.size = Vector2(slot_px, 0.0)
	cooldown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(cooldown)
	_cooldown_overlays.append(cooldown)
	# Éclair blanc bref quand la recharge se termine
	var flash := ColorRect.new()
	flash.color = Color(1.0, 1.0, 0.85)
	flash.modulate.a = 0.0
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(flash)
	_ready_flashes.append(flash)
	_was_ready.append(false)
	# Secondes restantes, un peu au-dessus du centre (l'étoile du rang est en bas)
	var cd_text := _slot_label(slot, NUMBER_FONT_SIZE * 2, Color.WHITE)
	cd_text.add_theme_font_override("font", MenuTheme.title_font())
	cd_text.add_theme_constant_override("outline_size", 8)
	cd_text.position = Vector2(0.0, -slot_px * 0.14)
	cd_text.size = Vector2(slot_px, slot_px)
	cd_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cooldown_texts.append(cd_text)
	var level := _slot_label(slot, 9, Color(1.0, 0.85, 0.3))
	level.position = Vector2(0.0, slot_px - 13.0)
	level.size = Vector2(slot_px, 12.0)
	level.visible = false
	_level_labels.append(level)
	var passive := _slot_label(slot, 9, Color(0.7, 0.9, 1.0))
	passive.text = "P"
	passive.position = Vector2(slot_px - 12.0, 0.0)
	passive.size = Vector2(12.0, 12.0)
	passive.visible = false
	_passive_icons.append(passive)
	var key := _slot_label(slot, 10, Color.WHITE)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	key.position = Vector2(2.0, 0.0)
	key.size = Vector2(slot_px, 12.0)
	_key_labels.append(key)
	var key_icon := TextureRect.new()
	key_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	key_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	key_icon.size = Vector2(20.0, 20.0)
	key_icon.position = Vector2(1.0, 1.0)  # coin haut-gauche, dans la case (elle découpe ce qui dépasse)
	key_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	slot.add_child(key_icon)
	_key_icons.append(key_icon)
	var btn := Button.new()
	btn.text = "+"
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.visible = false
	var rank_style := StyleBoxFlat.new()
	rank_style.bg_color = Color(0.55, 0.4, 0.0, 0.85)
	for state in ["normal", "hover", "pressed"]:
		btn.add_theme_stylebox_override(state, rank_style)
	btn.add_theme_color_override("font_color", Color(1.0, 0.85, 0.1))
	btn.add_theme_font_size_override("font_size", 22)
	btn.pressed.connect(try_rank_up_slot.bind(index))
	slot.add_child(btn)
	_rank_buttons.append(btn)
	_slot_panels.append(slot)

func _slot_label(parent: Control, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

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
	# Souris = joueur clavier/souris uniquement
	if not PlayerInput.uses_keyboard_mouse(player_id) or spell_book == null:
		_hide_tooltip()
		return
	var mouse := get_viewport().get_mouse_position()
	# Niveau / barre d'XP : gains de stats au prochain niveau
	var level_rect := Rect2(_bar.global_position + _px(Vector2(XP_BAR_POS.x, 2.0)),
		_px(Vector2(XP_BAR_SIZE.x, XP_BAR_POS.y + XP_BAR_SIZE.y - 1.0)))
	if _hero and _hero.get("archetype") and level_rect.has_point(mouse):
		var ps := GameManager.player(player_id)
		var key := "level:%d:%d" % [ps.hero_level, int(ps.hero_xp)]
		if key != _tooltip_key:
			_tooltip_key = key
			_tooltip_label.text = "[b]Niveau %d[/b]  [color=#999]%d / %d XP[/color]\n[color=#fc6]Au niveau suivant :[/color] %s" % [
				ps.hero_level, int(ps.hero_xp), int(ps.xp_required_for_level(ps.hero_level)),
				(_hero.archetype as HeroArchetype).level_gains_text()]
			_tooltip.reset_size()
		_tooltip.visible = true
		_place_tooltip(level_rect)
		return
	for i in _slot_panels.size():
		var panel := _slot_panels[i]
		if not panel.is_visible_in_tree() or not panel.get_global_rect().has_point(mouse):
			continue
		var spell := spell_book.get_spell_in_slot(i)
		if spell == null:
			break
		var key := "%d:%s:%d:%d:%s" % [i, spell.id, spell.level, _pending_rank_up_level, spell.evolution]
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
	var evo := SpellEvolutions.chosen(spell)
	if not evo.is_empty():
		lines.append("[color=#fc6]Évolution — %s :[/color] %s" % [evo["name"], evo["desc"]])
	elif not SpellEvolutions.options(spell.id).is_empty() and spell.level < SpellEvolutions.RANK:
		lines.append("[color=#999]Évolution au rang %d[/color]" % SpellEvolutions.RANK)
	# Montée de rang en attente (« + ») : ce que le rang suivant apporte
	if _pending_rank_up_level > 0 and not spell.is_ulti:
		var changes := GRIMOIRE.rank_changes(spell, spell.level, spell.level + 1)
		if not changes.is_empty():
			lines.append("[color=#8f8]Rang %d → %d :[/color] %s" % [spell.level, spell.level + 1,
				"  ·  ".join(changes)])
	return "\n".join(lines)

func _fmt_number(n: float) -> String:
	return str(int(n)) if is_equal_approx(n, roundf(n)) else "%.1f" % n

# --- Mises à jour ---

func _update_key_labels() -> void:
	if _key_labels.is_empty():
		return
	var pad := PlayerInput.uses_gamepad(player_id)
	var labels := GAMEPAD_LABELS if pad else KEYBOARD_LABELS
	var glyphs := KEY_GLYPHS_PAD if pad else KEY_GLYPHS_KBM
	var dir := MenuWidgets.PROMPTS_PAD if pad else MenuWidgets.PROMPTS_KBM
	for i in _key_labels.size():
		_key_labels[i].text = labels[i]
		var path := dir + glyphs[i] + ".png" if i < glyphs.size() else ""
		var tex: Texture2D = load(path) if path != "" and ResourceLoader.exists(path) else null
		if i < _key_icons.size():
			_key_icons[i].texture = tex
			_key_icons[i].visible = tex != null
		_key_labels[i].visible = tex == null

## Sphère de droite : bouclier actif (part des PV max), vide sinon.
func _update_shield_globe() -> void:
	var value := 0.0
	if _hero:
		var sm = _hero.get("status_manager")
		if sm and sm.has_status(&"shield"):
			value = sm.get_status_value(&"shield")
	var ratio: float = clampf(value / maxf(_hero.max_health, 1.0), 0.0, 1.0) if _hero else 0.0
	(_shield_fill.material as ShaderMaterial).set_shader_parameter("fill_ratio", ratio)
	_shield_label.text = str(ceili(value)) if value > 0.0 else ""

func _update_cooldown_overlay() -> void:
	if _hero == null or spell_book == null:
		return
	# 4 slots actifs + slot ulti (SpellBook.ULTI_SLOT)
	var silenced: int = _hero.get_silenced_slot() if _hero.has_method("get_silenced_slot") else -1
	var slot_px := SLOT_PX * _scale
	for i in _cooldown_overlays.size():
		var ratio: float = _hero.get_spell_cooldown_ratio(i)
		var spell: SpellData = spell_book.get_spell_in_slot(i)
		var active := spell != null and not spell.is_passive
		var seconds: float = ratio * SpellLibrary.get_value(spell, "cooldown") if active and ratio > 0.0 else 0.0
		# Slot bloqué par un Saboteur : voile violet plein
		if i == silenced:
			ratio = 1.0
		_cooldown_overlays[i].size = Vector2(slot_px, slot_px * ratio)
		_cooldown_overlays[i].color = SILENCE_OVERLAY_COLOR if i == silenced else COOLDOWN_COLOR
		var ready: bool = active and ratio <= 0.0 and not _hero.is_dead
		_icon_rects[i].modulate = COOLDOWN_ICON_TINT if active and not ready else Color.WHITE
		var counting := seconds > 0.0 and i != silenced
		_cooldown_texts[i].text = str(ceili(seconds)) if counting else ""
		# Touche masquée pendant le décompte : le chiffre a toute la case
		_key_icons[i].modulate.a = 0.0 if counting else 1.0
		_key_labels[i].modulate.a = 0.0 if counting else 1.0
		if ready and not _was_ready[i]:
			_flash_ready(i)
		_was_ready[i] = ready

## La recharge se termine : éclair blanc qui s'efface (impossible à rater).
func _flash_ready(slot_index: int) -> void:
	var flash := _ready_flashes[slot_index]
	flash.modulate.a = 0.75
	create_tween().tween_property(flash, "modulate:a", 0.0, 0.35)

func _on_hero_health_changed(pid: int, current: float, max_hp: float) -> void:
	if pid != player_id:
		return
	var ratio: float = clamp(current / max_hp, 0.0, 1.0) if max_hp > 0.0 else 0.0
	(_hp_fill.material as ShaderMaterial).set_shader_parameter("fill_ratio", ratio)
	_hp_label.text = "%d/%d" % [ceili(current), int(max_hp)]

func _on_hero_xp_changed(pid: int, current_xp: float, xp_required: float, level: int) -> void:
	if pid != player_id:
		return
	var ratio: float = clamp(current_xp / xp_required, 0.0, 1.0) if xp_required > 0.0 else 0.0
	_xp_fill.size.x = XP_BAR_SIZE.x * _scale * ratio
	_level_text.text = "Niv. %d" % level

func _on_spell_equipped(pid: int, slot_index: int, spell: SpellData) -> void:
	if pid != player_id or slot_index >= _spell_labels.size():
		return
	_passive_icons[slot_index].visible = spell.is_passive
	_level_labels[slot_index].text = "★%d" % spell.level
	_level_labels[slot_index].visible = true
	_set_slot_icon(slot_index, spell)

func _on_spells_changed(pid: int) -> void:
	if pid != player_id or spell_book == null:
		return
	for i in spell_book.active_spells.size():
		var spell: SpellData = spell_book.active_spells[i]
		if spell != null:
			_passive_icons[i].visible = spell.is_passive
			_level_labels[i].text = "★%d" % spell.level
			_level_labels[i].visible = true
			_set_slot_icon(i, spell)
	if spell_book.ulti_spell != null:
		var ulti := spell_book.ulti_spell
		var u := SpellBook.ULTI_SLOT
		_passive_icons[u].visible = ulti.is_passive
		_level_labels[u].text = "★%d" % ulti.level
		_level_labels[u].visible = true
		_set_slot_icon(u, ulti)

func _set_slot_icon(slot_index: int, spell: SpellData) -> void:
	var tex := SpellLibrary.get_icon(spell)
	_icon_rects[slot_index].texture = tex
	# Sans icône : nom abrégé du sort
	_spell_labels[slot_index].text = "" if tex else spell.name.substr(0, 7)

# --- Rank up ---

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
