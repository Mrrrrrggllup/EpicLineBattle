extends CanvasLayer

## HUD en jeu, construit en code : trois blocs (MenuTheme.hud_panel) en haut de l'écran.
## - Gauche : vague, compte à rebours, état des vagues / monstres (écrit par
##   WaveUpgradeUI dans `upgrades_label`).
## - Centre : notre base et la base adverse (icône de château aux couleurs de l'équipe,
##   barre de PV) — utile quand la base n'est pas à l'écran.
## - Droite : or (+ revenu, + or d'équipe) et familles draftées en pastilles.
## Le niveau du héros est affiché par la barre de sorts.

const CASTLE_TEX: Texture2D = preload("res://assets/third_party/stone_castle/48x80 Side Scroller TD Stone Castle.png")
const TEAM_FLAG_SHADER: Shader = preload("res://shaders/team_flag.gdshader")
const GOLD_COLOR := Color(1.0, 0.82, 0.3)
const MUTED := Color(0.78, 0.72, 0.62)
const BAR_SIZE := Vector2(120.0, 8.0)
const MARGIN: float = 10.0

var player_id: int = 0
## Bloc gauche : texte des vagues reçues / envoyées (rempli par WaveUpgradeUI)
var upgrades_label: Label

var _income_per_tick: int = 0
var _gold_visible: bool = true
var _wave_label: Label
var _wave_timer_label: Label
var _own_base: Dictionary = {}
var _enemy_base: Dictionary = {}
var _versus_label: Label
var _right_panel: PanelContainer
var _left_panel: PanelContainer
var _center_panel: PanelContainer
var _gold_box: VBoxContainer
var _gold_label: Label
var _income_label: Label
var _team_gold_label: Label
var _families_box: HBoxContainer

func _init() -> void:
	# Construit dès l'instanciation : PlayerView branche upgrades_label dans son _ready
	_build()

func _ready() -> void:
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.base_health_changed.connect(_on_base_health_changed)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.income_changed.connect(_on_income_changed)
	EventBus.families_chosen.connect(_on_families_chosen)
	EventBus.wave_countdown.connect(_on_wave_countdown)
	# player_id est posé par PlayerView APRÈS notre _ready (enfant prêt avant le parent)
	_initial_refresh.call_deferred()

func _initial_refresh() -> void:
	var ps := GameManager.player(player_id)
	var ts := GameManager.team_of(player_id)
	_income_per_tick = ps.get_effective_income_per_tick()
	_on_wave_started(ts.team_id, ts.current_wave)
	_on_base_health_changed(ts.team_id, ts.base_health, ts.base_max_health)
	_set_team_color(_own_base, ts.team_id)
	var opp := GameManager.opponent_team_of(player_id)
	var has_enemy: bool = opp != null and not opp.player_ids.is_empty()
	_enemy_base["root"].visible = has_enemy
	_versus_label.visible = has_enemy
	if has_enemy:
		_set_team_color(_enemy_base, opp.team_id)
		_on_base_health_changed(opp.team_id, opp.base_health, opp.base_max_health)
	_refresh_gold_label()
	_refresh_right_panel()

# --- Construction ---

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuTheme.apply(root)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	# Gauche : vague + état des améliorations
	var left := _panel(root)
	left.position = Vector2(MARGIN, MARGIN)
	_left_panel = left
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 2)
	left.add_child(lv)
	_wave_label = _label(lv, "Vague 0", 26, GOLD_COLOR, true)
	_wave_timer_label = _label(lv, "", 12, MUTED)
	var sep := ColorRect.new()
	sep.color = Color(0.55, 0.38, 0.2, 0.8)
	sep.custom_minimum_size = Vector2(0.0, 2.0)
	lv.add_child(sep)
	upgrades_label = _label(lv, "", 12, Color(0.95, 0.92, 0.85))

	# Centre : bases
	var center := _panel(root)
	_center_panel = center
	center.set_anchors_preset(Control.PRESET_CENTER_TOP)
	center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center.offset_top = MARGIN
	var cv := HBoxContainer.new()
	cv.add_theme_constant_override("separation", 14)
	center.add_child(cv)
	_own_base = _base_widget(cv, "Votre base")
	_versus_label = _label(cv, "VS", 20, MUTED, true)
	_versus_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_enemy_base = _base_widget(cv, "Base adverse")

	# Droite : or + familles
	_right_panel = _panel(root)
	_right_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_right_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_right_panel.offset_right = -MARGIN
	_right_panel.offset_top = MARGIN
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	_right_panel.add_child(rv)
	_gold_box = VBoxContainer.new()
	_gold_box.add_theme_constant_override("separation", 0)
	rv.add_child(_gold_box)
	_gold_label = _label(_gold_box, "0 or", 24, GOLD_COLOR, true)
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_income_label = _label(_gold_box, "", 12, MUTED)
	_income_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_team_gold_label = _label(_gold_box, "", 12, MUTED)
	_team_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_families_box = HBoxContainer.new()
	_families_box.add_theme_constant_override("separation", 4)
	_families_box.alignment = BoxContainer.ALIGNMENT_END
	_families_box.visible = false
	rv.add_child(_families_box)

func _panel(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", MenuTheme.hud_panel())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

func _label(parent: Control, text: String, size: int, color: Color, title := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	l.add_theme_constant_override("outline_size", 4 if title else 3)
	if title:
		l.add_theme_font_override("font", MenuTheme.title_font())
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

## Château (1re image de l'animation du Nexus, drapeau aux couleurs de l'équipe),
## nom, barre de PV et valeur.
func _base_widget(parent: Control, title: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var icon := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = CASTLE_TEX
	atlas.region = Rect2(0, 0, 48, 80)
	icon.texture = atlas
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(24.0, 40.0)
	var mat := ShaderMaterial.new()
	mat.shader = TEAM_FLAG_SHADER
	icon.material = mat
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)
	var name_label := _label(col, title, 11, MUTED)
	var bar_bg := Panel.new()
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.0, 0.0, 0.0, 0.7)
	bg_style.border_color = Color(0.0, 0.0, 0.0, 0.9)
	bg_style.set_border_width_all(1)
	bar_bg.add_theme_stylebox_override("panel", bg_style)
	bar_bg.custom_minimum_size = BAR_SIZE
	col.add_child(bar_bg)
	var fill := ColorRect.new()
	fill.position = Vector2(1.0, 1.0)
	fill.size = BAR_SIZE - Vector2(2.0, 2.0)
	bar_bg.add_child(fill)
	var value := _label(col, "", 16, Color(0.98, 0.95, 0.88), true)
	return {"root": row, "icon": icon, "fill": fill, "value": value, "name": name_label}

func _set_team_color(widget: Dictionary, team_id: int) -> void:
	var color := TeamState.color_of(team_id)
	(widget["icon"].material as ShaderMaterial).set_shader_parameter("team_color", color)
	(widget["fill"] as ColorRect).color = color

## Rectangle (écran) d'un bloc : "left", "center", "right" — mis en valeur par le
## didacticiel.
func get_block_rect(block: String) -> Rect2:
	match block:
		"left":
			return _left_panel.get_global_rect()
		"center":
			return _center_panel.get_global_rect()
		"right":
			return _right_panel.get_global_rect()
	return Rect2()

# --- Vagues ---

## Vagues : par équipe (une ligne par équipe, Phase 22)
func _on_wave_started(tid: int, wave_number: int) -> void:
	if tid != GameManager.team_of(player_id).team_id:
		return
	_wave_label.text = "Vague %d" % wave_number
	_wave_timer_label.text = ""

func _on_wave_countdown(tid: int, seconds_left: float) -> void:
	if tid != GameManager.team_of(player_id).team_id:
		return
	_wave_timer_label.text = "Prochaine vague : %d s" % int(ceil(seconds_left)) if seconds_left > 0.0 else ""

# --- Bases ---

## Notre base + la base adverse (retour du test n°1 : savoir s'il faut pousser).
func _on_base_health_changed(tid: int, current_health: int, max_health: int) -> void:
	var mine := GameManager.team_of(player_id)
	var opp := GameManager.opponent_team_of(player_id)
	var widget: Dictionary
	if tid == mine.team_id:
		widget = _own_base
	elif opp and tid == opp.team_id:
		widget = _enemy_base
	else:
		return
	var ratio := clampf(float(current_health) / maxf(float(max_health), 1.0), 0.0, 1.0)
	(widget["fill"] as ColorRect).size.x = (BAR_SIZE.x - 2.0) * ratio
	(widget["value"] as Label).text = "%d / %d" % [current_health, max_health]
	# Base en danger : valeur en rouge
	(widget["value"] as Label).add_theme_color_override("font_color",
		Color(1.0, 0.45, 0.35) if ratio <= 0.33 else Color(0.98, 0.95, 0.88))

# --- Or et familles ---

func _on_income_changed(pid: int, income_per_tick: int) -> void:
	if pid != player_id:
		return
	_income_per_tick = income_per_tick
	_refresh_gold_label()

func _on_gold_changed(pid: int, _new_gold: int) -> void:
	# L'or d'un coéquipier change aussi l'or d'équipe affiché
	if pid not in GameManager.team_of(player_id).player_ids:
		return
	_refresh_gold_label()

## « X or », « +Y / 20 s », et l'or d'équipe si l'équipe compte plusieurs joueurs.
func _refresh_gold_label() -> void:
	var team := GameManager.team_of(player_id)
	_gold_label.text = "%d or" % GameManager.player(player_id).gold
	_income_label.text = "+%d / 20 s" % _income_per_tick
	_team_gold_label.visible = team.player_ids.size() > 1
	_team_gold_label.text = "Équipe : %d or" % team.get_team_gold()

func set_gold_visible(v: bool) -> void:
	_gold_visible = v
	_refresh_right_panel()

func _refresh_right_panel() -> void:
	_gold_box.visible = _gold_visible
	_right_panel.visible = _gold_visible or _families_box.visible

## Familles draftées : pastilles compactes (liseré et texte à la couleur de la famille).
func _on_families_chosen(pid: int, families: Array[StringName]) -> void:
	if pid != player_id:
		return
	for child in _families_box.get_children():
		child.queue_free()
	for family in families:
		var color: Color = SpellLibrary.FAMILY_COLORS.get(family, Color.WHITE)
		var pill := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(color.darkened(0.6), 0.9)
		style.border_color = color
		style.set_border_width_all(2)
		style.content_margin_left = 6.0
		style.content_margin_right = 6.0
		style.content_margin_top = 0.0
		style.content_margin_bottom = 1.0
		pill.add_theme_stylebox_override("panel", style)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label(pill, String(family), 16, color.lightened(0.35), true)
		_families_box.add_child(pill)
	_families_box.visible = not families.is_empty()
	_refresh_right_panel()
