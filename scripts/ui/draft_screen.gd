extends CanvasLayer

## Draft des familles de sorts (habillage Kenney, construit en code) : une carte par
## famille — nom à sa couleur, rôle, icônes de ses 4 sorts (nom au survol), coche.
## Clic pour cocher / décocher (3 familles), puis Confirmer.
## Manette : croix ← / →, A pour cocher (ou valider sur le bouton Confirmer).
## Écran partagé (360 px de haut) : cartes plus compactes.

signal families_confirmed(families: Array[StringName])

const REQUIRED_FAMILY_COUNT: int = 3
const FAMILY_ROLES: Dictionary = {
	&"DPS": "Dégâts directs et de zone pour nettoyer les vagues.",
	&"Tank": "Encaisser et contrôler : armure, étourdissement, charge, provocation.",
	&"Heal": "Soins, vol de vie et bouclier de riposte.",
	&"Assist": "Ralentir les ennemis, frappes givrantes et or bonus pour l'équipe.",
	&"Fortify": "Tours d'archer, de givre et de brèche pour défendre la ligne.",
}
const HOVER_TINT := Color(0.96, 0.93, 0.86)

var player_id: int = 0:
	set(v):
		player_id = v
		if PlayerInput.uses_gamepad(v) and is_node_ready():
			_setup_gamepad_nav()

var selected_families: Array[StringName] = []

var _compact: bool = false
var _families: Array[StringName] = []
var _cards: Array[PanelContainer] = []
var _checks: Array[TextureRect] = []
var _hovered: int = -1
var _gamepad_idx: int = -1  # -1 : pas de navigation manette ; == _cards.size() : Confirmer
var _title: Label
var _confirm_button: Button
var _style_normal: StyleBoxTexture
var _style_hover: StyleBoxTexture
var _style_selected: Dictionary = {}  # famille -> parchemin teinté de sa couleur
var _check_on: Texture2D
var _check_off: Texture2D

func _ready() -> void:
	_compact = get_viewport().get_visible_rect().size.y < 600.0
	var pad := 18.0 if _compact else 24.0  # bordure du parchemin : 15 px
	_style_normal = MenuTheme.box("panel_parchment.png", 18.0, 18.0, pad)
	_style_hover = MenuTheme.box("panel_parchment.png", 18.0, 18.0, pad, HOVER_TINT)
	for family in SpellLibrary.FAMILIES:
		var color: Color = SpellLibrary.FAMILY_COLORS.get(family, Color.WHITE)
		_style_selected[family] = MenuTheme.box("panel_parchment.png", 18.0, 18.0, pad,
			Color.WHITE.lerp(color, 0.4))
	_check_on = load(MenuTheme.DIR + "check_on.png")
	_check_off = load(MenuTheme.DIR + "check_off.png")
	_build()
	if PlayerInput.uses_gamepad(player_id):
		_setup_gamepad_nav()

# --- Construction ---

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	MenuTheme.apply(center)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"WoodPanel"
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8 if _compact else 16)
	panel.add_child(vbox)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if _compact:
		_title.theme_type_variation = &"LightLabel"
		_title.add_theme_font_override("font", MenuTheme.title_font())
		_title.add_theme_font_size_override("font_size", 24)
	else:
		_title.theme_type_variation = &"TitleBanner"
	vbox.add_child(_title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8 if _compact else 12)
	vbox.add_child(row)
	for family in SpellLibrary.FAMILIES:
		row.add_child(_make_card(family))

	_confirm_button = Button.new()
	_confirm_button.text = "Confirmer"
	_confirm_button.custom_minimum_size = Vector2(180.0, 36.0) if _compact else Vector2(220.0, 48.0)
	_confirm_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_confirm_button.focus_mode = Control.FOCUS_NONE
	_confirm_button.pressed.connect(_on_confirm_pressed)
	vbox.add_child(_confirm_button)
	_refresh()

func _make_card(family: StringName) -> PanelContainer:
	var idx := _families.size()
	_families.append(family)
	var color: Color = SpellLibrary.FAMILY_COLORS.get(family, Color.WHITE)
	var card := PanelContainer.new()
	card.gui_input.connect(_on_card_input.bind(idx))
	card.mouse_entered.connect(func() -> void:
		_hovered = idx
		_refresh()
	)
	card.mouse_exited.connect(func() -> void:
		if _hovered == idx:
			_hovered = -1
			_refresh()
	)
	_cards.append(card)
	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(150.0 if _compact else 160.0, 0.0)
	vbox.add_theme_constant_override("separation", 4 if _compact else 6)
	card.add_child(vbox)

	# Nom centré à la couleur de la famille + coche (équilibrée à gauche)
	var check_size := Vector2(20.0, 20.0) if _compact else Vector2(24.0, 24.0)
	var header := HBoxContainer.new()
	vbox.add_child(header)
	var spacer := Control.new()
	spacer.custom_minimum_size = check_size
	header.add_child(spacer)
	var name_lbl := Label.new()
	name_lbl.text = String(family)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_override("font", MenuTheme.title_font())
	name_lbl.add_theme_font_size_override("font_size", 22 if _compact else 26)
	name_lbl.add_theme_color_override("font_color", color.lightened(0.15))
	name_lbl.add_theme_color_override("font_outline_color", color.darkened(0.7))
	name_lbl.add_theme_constant_override("outline_size", 3)
	header.add_child(name_lbl)
	var check := TextureRect.new()
	check.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	check.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	check.custom_minimum_size = check_size
	check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(check)
	_checks.append(check)
	var bar := ColorRect.new()  # liseré de couleur sous le nom
	bar.color = color
	bar.custom_minimum_size = Vector2(0.0, 3.0)
	vbox.add_child(bar)

	var role := Label.new()
	role.text = FAMILY_ROLES.get(family, "")
	role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	role.size_flags_vertical = Control.SIZE_EXPAND_FILL
	role.add_theme_font_size_override("font_size", 11 if _compact else 13)
	vbox.add_child(role)

	# Icônes des sorts de la famille (nom au survol)
	var icons := HBoxContainer.new()
	icons.alignment = BoxContainer.ALIGNMENT_CENTER
	icons.add_theme_constant_override("separation", 4)
	vbox.add_child(icons)
	var icon_size := 24.0 if _compact else 30.0
	for spell in SpellLibrary.get_spells_by_family(family):
		var tex := TextureRect.new()
		tex.texture = SpellLibrary.get_icon(spell)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # icônes SVG
		tex.custom_minimum_size = Vector2(icon_size, icon_size)
		tex.tooltip_text = spell.name
		icons.add_child(tex)

	_ignore_mouse(vbox, icons)
	return card

## Les clics vont à la carte ; les icônes laissent passer (PASS) pour garder leur infobulle.
func _ignore_mouse(node: Node, icons: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_PASS \
			if node.get_parent() == icons else Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child, icons)

# --- Sélection ---

func _on_card_input(event: InputEvent, idx: int) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_toggle(idx)

func _toggle(idx: int) -> void:
	var family := _families[idx]
	if family in selected_families:
		selected_families.erase(family)
	elif selected_families.size() < REQUIRED_FAMILY_COUNT:
		selected_families.append(family)
	_refresh()

func _refresh() -> void:
	var full := selected_families.size() >= REQUIRED_FAMILY_COUNT
	for i in _cards.size():
		var family := _families[i]
		var chosen := family in selected_families
		var highlighted := i == _hovered or i == _gamepad_idx
		var style: StyleBoxTexture = _style_selected[family] if chosen \
			else (_style_hover if highlighted else _style_normal)
		_cards[i].add_theme_stylebox_override("panel", style)
		_checks[i].texture = _check_on if chosen else _check_off
		# 3 familles cochées : les autres s'effacent
		var alpha := 0.55 if full and not chosen else 1.0
		_cards[i].modulate = Color(1.0, 1.0, 1.0, alpha)
	_title.text = "Choisis %d familles de sorts  (%d / %d)" % [REQUIRED_FAMILY_COUNT,
		selected_families.size(), REQUIRED_FAMILY_COUNT]
	_confirm_button.disabled = selected_families.size() != REQUIRED_FAMILY_COUNT
	var on_confirm := _gamepad_idx == _cards.size()
	_confirm_button.modulate = Color(1.15, 1.05, 0.7) if on_confirm else Color.WHITE

func _on_confirm_pressed() -> void:
	if selected_families.size() == REQUIRED_FAMILY_COUNT:
		families_confirmed.emit(selected_families)

# --- Manette ---

func _setup_gamepad_nav() -> void:
	_gamepad_idx = 0
	if is_instance_valid(_confirm_button):
		_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not PlayerInput.uses_gamepad(player_id) or _cards.is_empty():
		return
	var count := _cards.size() + 1  # cartes + Confirmer
	if event.is_action_pressed("ui_left"):
		_gamepad_idx = (_gamepad_idx - 1 + count) % count
		_refresh()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_gamepad_idx = (_gamepad_idx + 1) % count
		_refresh()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("p2_spell_1"):
		if _gamepad_idx == _cards.size():
			_on_confirm_pressed()
		else:
			_toggle(_gamepad_idx)
			# 3 familles cochées : on saute directement sur Confirmer
			if selected_families.size() == REQUIRED_FAMILY_COUNT:
				_gamepad_idx = _cards.size()
				_refresh()
		get_viewport().set_input_as_handled()
