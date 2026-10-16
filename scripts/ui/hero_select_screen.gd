extends CanvasLayer

## Sélection du héros (habillage Kenney, construit en code) : une carte par archétype —
## portrait animé sur cadre, accroche, forces / faiblesses (docs/STATS.md § Présentation).
## Les stats chiffrées sont dans l'infobulle « ? » (survol, ou clic pour l'épingler).
## Souris : clic sur une carte (double-clic = valider) puis Confirmer.
## Manette : croix ← / →, A pour valider, Y pour les stats.
## Écran partagé (360 px de haut) : cartes compactes, portrait à gauche du texte.

signal hero_chosen(archetype: HeroArchetype)

const ANIM_FPS: float = 8.0
const HOVER_TINT := Color(0.96, 0.93, 0.86)
const SELECTED_TINT := Color(1.0, 0.86, 0.55)

var player_id: int = 0:
	set(v):
		player_id = v
		if PlayerInput.uses_gamepad(v) and is_node_ready():
			_setup_gamepad_nav()
		if _hint:
			_hint.visible = PlayerInput.uses_gamepad(v)

var _compact: bool = false
var _archetypes: Array[HeroArchetype] = []
var _cards: Array[PanelContainer] = []
var _portraits: Array[TextureRect] = []
var _portrait_frames: Array[PanelContainer] = []
var _sprite_frames: Array[SpriteFrames] = []
var _help_buttons: Array[Button] = []
var _anim_time: float = 0.0
var _hovered: int = -1
var _selected: int = -1
var _gamepad_idx: int = 0
var _stats_hover: int = -1
var _stats_pinned: int = -1
var _stats_panel: PanelContainer
var _stats_label: Label
var _confirm_button: Button
var _hint: Label
var _style_normal: StyleBoxTexture
var _style_hover: StyleBoxTexture
var _style_selected: StyleBoxTexture
var _frame_normal: StyleBoxTexture
var _frame_selected: StyleBoxTexture

func _ready() -> void:
	_compact = get_viewport().get_visible_rect().size.y < 600.0
	var pad := 18.0 if _compact else 24.0  # bordure du parchemin : 15 px
	_style_normal = MenuTheme.box("panel_parchment.png", 18.0, 18.0, pad)
	_style_hover = MenuTheme.box("panel_parchment.png", 18.0, 18.0, pad, HOVER_TINT)
	_style_selected = MenuTheme.box("panel_parchment.png", 18.0, 18.0, pad, SELECTED_TINT)
	_frame_normal = MenuTheme.box("frame_blue.png", 18.0, 18.0, 6.0)
	_frame_selected = MenuTheme.box("frame_green.png", 18.0, 18.0, 6.0)
	_build()
	if PlayerInput.uses_gamepad(player_id):
		_setup_gamepad_nav()

func _process(delta: float) -> void:
	_anim_time += delta
	# Portrait : attaque si choisi, marche au survol, sinon attente
	for i in _portraits.size():
		var frames := _sprite_frames[i]
		var anim: StringName = &"attack" if i == _selected else (&"walk" if i == _hovered else &"idle")
		if not frames.has_animation(anim):
			anim = &"idle"
		var count := frames.get_frame_count(anim)
		if count > 0:
			_portraits[i].texture = frames.get_frame_texture(anim, int(_anim_time * ANIM_FPS) % count)
	if _stats_panel.visible:
		_place_stats()  # suit la mise en page (et un redimensionnement)

# --- Construction ---

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuTheme.apply(root)
	add_child(root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"WoodPanel"
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8 if _compact else 16)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "Choisis ton héros"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if _compact:
		title.theme_type_variation = &"LightLabel"
		title.add_theme_font_override("font", MenuTheme.title_font())
		title.add_theme_font_size_override("font_size", 24)
	else:
		title.theme_type_variation = &"TitleBanner"
	vbox.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10 if _compact else 16)
	vbox.add_child(row)
	for archetype in HeroLibrary.get_all():
		row.add_child(_make_card(archetype))

	_confirm_button = Button.new()
	_confirm_button.text = "Confirmer"
	_confirm_button.custom_minimum_size = Vector2(180.0, 36.0) if _compact else Vector2(220.0, 48.0)
	_confirm_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_confirm_button.disabled = true
	_confirm_button.focus_mode = Control.FOCUS_NONE
	_confirm_button.pressed.connect(_on_confirm_pressed)
	vbox.add_child(_confirm_button)
	_hint = Label.new()
	_hint.text = "← → : choisir  ·  A : valider  ·  Y : stats"
	_hint.theme_type_variation = &"LightLabel"
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.visible = PlayerInput.uses_gamepad(player_id)
	vbox.add_child(_hint)

	# Infobulle des stats (au-dessus de tout, positionnée près du « ? »)
	_stats_panel = PanelContainer.new()
	_stats_panel.theme_type_variation = &"WoodPanel"
	_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_panel.visible = false
	root.add_child(_stats_panel)
	_stats_label = Label.new()
	_stats_label.theme_type_variation = &"LightLabel"
	_stats_label.add_theme_font_size_override("font_size", 12 if _compact else 14)
	_stats_panel.add_child(_stats_label)

func _make_card(archetype: HeroArchetype) -> PanelContainer:
	var idx := _archetypes.size()
	_archetypes.append(archetype)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style_normal)
	card.gui_input.connect(_on_card_input.bind(idx))
	card.mouse_entered.connect(func() -> void:
		_hovered = idx
		_refresh_cards()
	)
	card.mouse_exited.connect(func() -> void:
		if _hovered == idx:
			_hovered = -1
			_refresh_cards()
	)
	_cards.append(card)
	var layout: BoxContainer = HBoxContainer.new() if _compact else VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10 if _compact else 6)
	card.add_child(layout)

	# Portrait animé (planche HAS 16 px, agrandie sans lissage) sur cadre ardoise
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _frame_normal)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	layout.add_child(frame)
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2.ONE * archetype.sprite_sheet_frame * (4.0 if _compact else 6.0)
	frame.add_child(pic)
	_portraits.append(pic)
	_portrait_frames.append(frame)
	_sprite_frames.append(SheetFrames.build(archetype.sprite_sheet, archetype.sprite_sheet_frame,
		SheetFrames.HAS_ROWS, {}, []))

	# Texte : nom + « ? », accroche, forces, faiblesses
	var text := VBoxContainer.new()
	text.custom_minimum_size = Vector2(250.0 if _compact else 210.0, 0.0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2 if _compact else 4)
	layout.add_child(text)
	var header := HBoxContainer.new()
	text.add_child(header)
	var help_size := Vector2(26.0, 26.0) if _compact else Vector2(30.0, 30.0)
	if not _compact:
		var spacer := Control.new()  # équilibre le « ? » pour centrer le nom
		spacer.custom_minimum_size = help_size
		header.add_child(spacer)
	var name_lbl := Label.new()
	name_lbl.text = archetype.name
	name_lbl.add_theme_font_override("font", MenuTheme.title_font())
	name_lbl.add_theme_font_size_override("font_size", 24 if _compact else 30)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _compact else HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(name_lbl)
	var help := Button.new()
	help.text = "?"
	help.custom_minimum_size = help_size
	help.focus_mode = Control.FOCUS_NONE
	# Pastille ronde brune, « ? » clair (le bouton parchemin était trop petit pour le texte)
	help.add_theme_font_override("font", MenuTheme.title_font())
	help.add_theme_font_size_override("font_size", 20 if _compact else 24)
	for state in ["normal", "hover", "pressed"]:
		var dot := StyleBoxFlat.new()
		dot.bg_color = MenuTheme.TEXT_MUTED if state == "normal" \
			else (MenuTheme.ACCENT_GOLD if state == "hover" else MenuTheme.TEXT_COLOR)
		dot.set_corner_radius_all(int(help_size.x * 0.5))
		dot.set_content_margin_all(0.0)
		help.add_theme_stylebox_override(state, dot)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		help.add_theme_color_override(state, MenuTheme.TEXT_LIGHT)
	help.mouse_entered.connect(_on_help_hover.bind(idx, true))
	help.mouse_exited.connect(_on_help_hover.bind(idx, false))
	help.pressed.connect(_toggle_stats_pin.bind(idx))
	header.add_child(help)
	_help_buttons.append(help)

	var font_size := 11 if _compact else 13
	var tagline := Label.new()
	tagline.text = archetype.description
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.add_theme_font_size_override("font_size", font_size + 1)
	tagline.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _compact else HORIZONTAL_ALIGNMENT_CENTER
	text.add_child(tagline)
	for line in _strengths(archetype):
		text.add_child(_line("+  " + line, MenuTheme.ACCENT_GOOD, font_size))
	for line in archetype.weaknesses:
		text.add_child(_line("–  " + line, MenuTheme.ACCENT_BAD, font_size))

	_ignore_mouse(layout)  # les clics vont à la carte (sauf le « ? »)
	return card

func _line(content: String, color: Color, font_size: int) -> Label:
	var l := Label.new()
	l.text = content
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l

func _ignore_mouse(node: Node) -> void:
	if node is Control and not node is BaseButton:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)

## Forces de la carte + bonus de famille (ex. « Sorts Tank renforcés (+20 %) »).
func _strengths(a: HeroArchetype) -> PackedStringArray:
	var list := a.strengths.duplicate()
	for family: StringName in a.family_bonuses:
		if a.get_family_bonus(family) > 1.0:
			list.append("Sorts %s renforcés (+%d %%)" % [family,
				roundi((a.get_family_bonus(family) - 1.0) * 100.0)])
	if a.lifesteal > 0.0:
		list.append("Vol de vie : %d %% des dégâts de ses attaques" % roundi(a.lifesteal * 100.0))
	return list

func _stats_text(a: HeroArchetype) -> String:
	var lines: Array[String] = [
		"%s — stats" % a.name,
		"PV : %d  (+%s / niveau)" % [roundi(a.base_health), _num(a.health_per_level)],
		"Armure : %d %%" % roundi(a.base_armor * 100.0),
		"Attaque : %s  (+%s / niveau)" % [_num(a.base_attack_damage), _num(a.attack_damage_per_level)],
		"Vitesse d'attaque : %s / s" % _num(a.base_attack_speed),
		"Portée : %d  (%s)" % [roundi(a.base_attack_range),
			"corps à corps" if a.base_attack_range <= 80.0 else "distance"],
		"Déplacement : %d" % roundi(a.base_move_speed),
	]
	if a.cleave_ratio > 0.0:
		lines.append("Balayage : %d %% des dégâts autour de la cible" % roundi(a.cleave_ratio * 100.0))
	if a.lifesteal > 0.0:
		lines.append("Vol de vie : %d %% des dégâts d'attaque" % roundi(a.lifesteal * 100.0))
	for family: StringName in a.family_bonuses:
		lines.append("Sorts %s : ×%s" % [family, _num(a.get_family_bonus(family))])
	return "\n".join(lines)

func _num(v: float) -> String:
	return String.num(v, 2)

# --- Sélection ---

func _on_card_input(event: InputEvent, idx: int) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	_select(idx)
	if mb.double_click:
		_on_confirm_pressed()

func _select(idx: int) -> void:
	_selected = idx
	_anim_time = 0.0  # l'attaque repart de la première image
	_confirm_button.disabled = false
	_refresh_cards()

func _refresh_cards() -> void:
	for i in _cards.size():
		var style := _style_selected if i == _selected else (_style_hover if i == _hovered else _style_normal)
		_cards[i].add_theme_stylebox_override("panel", style)
		_portrait_frames[i].add_theme_stylebox_override("panel",
			_frame_selected if i == _selected else _frame_normal)

func _on_confirm_pressed() -> void:
	if _selected >= 0:
		hero_chosen.emit(_archetypes[_selected])

# --- Infobulle des stats ---

func _on_help_hover(idx: int, entered: bool) -> void:
	if entered:
		_stats_hover = idx
	elif _stats_hover == idx:
		_stats_hover = -1
	_update_stats()

func _toggle_stats_pin(idx: int) -> void:
	_stats_pinned = -1 if _stats_pinned == idx else idx
	_update_stats()

func _update_stats() -> void:
	var idx := _stats_hover if _stats_hover >= 0 else _stats_pinned
	if idx < 0:
		_stats_panel.visible = false
		return
	_stats_label.text = _stats_text(_archetypes[idx])
	_stats_panel.set_meta(&"card", idx)
	_stats_panel.visible = true
	_stats_panel.reset_size()
	_place_stats()

## À droite du « ? », ou à gauche s'il n'y a pas la place, sans sortir de l'écran.
func _place_stats() -> void:
	var anchor := _help_buttons[_stats_panel.get_meta(&"card", 0)].get_global_rect()
	var size := _stats_panel.get_combined_minimum_size()
	var vp := get_viewport().get_visible_rect().size
	var pos := Vector2(anchor.end.x + 6.0, anchor.position.y)
	if pos.x + size.x > vp.x - 8.0:
		pos.x = anchor.position.x - size.x - 6.0
	pos.x = clampf(pos.x, 8.0, maxf(vp.x - size.x - 8.0, 8.0))
	pos.y = clampf(pos.y, 8.0, maxf(vp.y - size.y - 8.0, 8.0))
	_stats_panel.position = pos

# --- Manette ---

func _setup_gamepad_nav() -> void:
	_gamepad_idx = 0
	if not _cards.is_empty():
		_select(_gamepad_idx)

func _unhandled_input(event: InputEvent) -> void:
	if not PlayerInput.uses_gamepad(player_id) or _cards.is_empty():
		return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		var step := -1 if event.is_action_pressed("ui_left") else 1
		_gamepad_idx = (_gamepad_idx + step + _cards.size()) % _cards.size()
		_select(_gamepad_idx)
		if _stats_pinned >= 0:
			_stats_pinned = _gamepad_idx  # l'infobulle suit la carte choisie
			_update_stats()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed \
			and (event as InputEventJoypadButton).button_index == JOY_BUTTON_Y:
		_toggle_stats_pin(_gamepad_idx)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("p2_spell_1"):
		_select(_gamepad_idx)
		_on_confirm_pressed()
		get_viewport().set_input_as_handled()
