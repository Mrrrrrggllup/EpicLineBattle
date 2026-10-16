extends CanvasLayer

## Choix d'un sort au level up (habillage Kenney, cartes construites en code) : icône,
## nom à la couleur de sa famille + liseré, rang, description dans un encart.
## Souris : clic sur une carte. Manette : croix ← / →, A pour choisir.
## Sert aussi au choix de l'évolution d'un sort au rang 5 (show_evolutions).

signal spell_chosen(level: int, spell: SpellData)
signal evolution_chosen(spell_id: StringName, evo_id: StringName)

const EVOLUTION_COLOR := Color(1.0, 0.78, 0.3)

const CARD_COUNT: int = 4
const GRIMOIRE = preload("res://scripts/ui/grimoire.gd")
const CHANGES_COLOR := Color(0.16, 0.45, 0.12)
const HOVER_TINT := Color(0.96, 0.93, 0.86)
const HIGHLIGHT_TINT := Color(1.0, 0.86, 0.55)

var spell_book: SpellBook
var player_id: int = 0
## Solo hors ligne (un seul joueur local : bac à sable, survie) : le choix met le jeu en
## pause, comme le menu Échap. « Masquer » relance le jeu le temps de regarder.
var pause_game: bool = false

@onready var title_label: Label = $Center/VBoxContainer/TitleLabel
@onready var vbox: VBoxContainer = $Center/VBoxContainer
@onready var cards_container: HBoxContainer = $Center/VBoxContainer/CardsContainer
@onready var overlay: ColorRect = $Overlay
@onready var hide_button: Button = $HideButton

var current_level: int = 0
var current_choices: Array[SpellData] = []
var _compact: bool = false
var _cards: Array[PanelContainer] = []
var _card_parts: Array[Dictionary] = []  # icon, name, bar, rank, desc
var _hovered: int = -1
var _gamepad_idx: int = 0
var _gamepad_cards: Array = []
var _style_normal: StyleBoxTexture
var _style_hover: StyleBoxTexture
var _style_highlight: StyleBoxTexture
var _gains_label: Label  # gains de stats du héros à ce niveau, sous le titre
var _reroll_button: Button  # relance du tirage (SpellBook.REROLLS_PER_MATCH par partie)
## Choix d'évolution en cours (null = level up normal) et ses deux options
var _evolution_spell: SpellData = null
var _evolution_options: Array = []

func _ready() -> void:
	visible = false
	_compact = get_viewport().get_visible_rect().size.y < 600.0
	var pad := 16.0 if _compact else 20.0
	_style_normal = MenuTheme.box("panel_parchment.png", 18.0, 18.0, pad)
	_style_hover = MenuTheme.box("panel_parchment.png", 18.0, 18.0, pad, HOVER_TINT)
	_style_highlight = MenuTheme.box("panel_parchment.png", 18.0, 18.0, pad, HIGHLIGHT_TINT)
	# Habillage Kenney : cartes sur parchemin, titre sur la plaque parchemin
	MenuTheme.apply(vbox)
	MenuTheme.apply(hide_button)
	title_label.theme_type_variation = &"TitleBanner"
	title_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if _compact:
		title_label.add_theme_font_size_override("font_size", 24)
	_gains_label = Label.new()
	_gains_label.theme_type_variation = &"LightLabel"
	_gains_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gains_label.add_theme_font_size_override("font_size", 13 if _compact else 15)
	_gains_label.add_theme_constant_override("outline_size", 4)
	vbox.add_child(_gains_label)
	vbox.move_child(_gains_label, title_label.get_index() + 1)
	for i in CARD_COUNT:
		cards_container.add_child(_make_card(i))
	_reroll_button = Button.new()
	_reroll_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_reroll_button.custom_minimum_size = Vector2(260.0, 0.0)
	_reroll_button.focus_mode = Control.FOCUS_NONE
	_reroll_button.pressed.connect(_on_reroll_pressed)
	vbox.add_child(_reroll_button)
	hide_button.pressed.connect(_on_hide_button_pressed)

func _make_card(idx: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style_normal)
	card.gui_input.connect(func(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_on_card_pressed(idx)
	)
	card.mouse_entered.connect(func() -> void:
		_hovered = idx
		_refresh_styles()
	)
	card.mouse_exited.connect(func() -> void:
		if _hovered == idx:
			_hovered = -1
			_refresh_styles()
	)
	_cards.append(card)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(160.0 if _compact else 190.0, 0.0)
	box.add_theme_constant_override("separation", 4 if _compact else 6)
	card.add_child(box)

	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # icônes SVG
	icon.custom_minimum_size = Vector2.ONE * (28.0 if _compact else 40.0)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)

	var name_lbl := Label.new()
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_override("font", MenuTheme.title_font())
	name_lbl.add_theme_font_size_override("font_size", 20 if _compact else 24)
	name_lbl.add_theme_constant_override("outline_size", 3)
	box.add_child(name_lbl)
	var bar := ColorRect.new()  # liseré à la couleur de la famille sous le nom
	bar.custom_minimum_size = Vector2(0.0, 3.0)
	box.add_child(bar)
	var rank := Label.new()
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rank.add_theme_font_size_override("font_size", 11 if _compact else 12)
	rank.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	box.add_child(rank)

	# Description dans un encart
	var inset := PanelContainer.new()
	var inset_style := StyleBoxFlat.new()
	inset_style.bg_color = Color(0.45, 0.28, 0.12, 0.13)
	inset_style.border_color = Color(0.5, 0.36, 0.22, 0.45)
	inset_style.set_border_width_all(2)
	inset_style.content_margin_left = 8.0
	inset_style.content_margin_right = 8.0
	inset_style.content_margin_top = 6.0
	inset_style.content_margin_bottom = 6.0
	inset.add_theme_stylebox_override("panel", inset_style)
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL  # encarts de même hauteur
	box.add_child(inset)
	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 12 if _compact else 14)
	desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var inset_box := VBoxContainer.new()
	inset_box.add_theme_constant_override("separation", 4)
	inset.add_child(inset_box)
	inset_box.add_child(desc)
	# Amélioration : ce qui change d'un rang à l'autre (« Dégâts : 23 → 26 »)
	var changes := Label.new()
	changes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	changes.add_theme_font_size_override("font_size", 11 if _compact else 13)
	changes.add_theme_color_override("font_color", CHANGES_COLOR)
	inset_box.add_child(changes)

	_ignore_mouse(box)
	_card_parts.append({"icon": icon, "name": name_lbl, "bar": bar, "rank": rank, "desc": desc,
		"changes": changes})
	return card

func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)

func show_choices(level: int, choices: Array[SpellData]) -> void:
	_evolution_spell = null
	current_level = level
	current_choices = choices
	title_label.text = "Ultime débloqué  ·  Niveau %d" % level if spell_book.is_ulti_level(level) \
		else "Niveau %d" % level
	_refresh_reroll()
	var hero := get_tree().get_first_node_in_group("hero_" + str(player_id))
	var arch: HeroArchetype = hero.get("archetype") if hero else null
	_gains_label.text = "Ton héros gagne : %s" % arch.level_gains_text() if arch else ""
	_gains_label.visible = arch != null
	var visible_cards: Array = []
	for i in _cards.size():
		if i < choices.size():
			_cards[i].visible = true
			_fill_card(i, choices[i])
			visible_cards.append(_cards[i])
		else:
			_cards[i].visible = false
	_open(visible_cards)

## Évolution du rang 5 : deux cartes, choix définitif (SpellEvolutions).
func show_evolutions(spell: SpellData) -> void:
	_evolution_spell = spell
	_evolution_options = SpellEvolutions.options(spell.id)
	current_choices = []
	title_label.text = "Évolution : %s" % spell.name
	_reroll_button.visible = false
	_gains_label.text = "Rang %d atteint ! Choisis son évolution (définitif)." % spell.level
	_gains_label.visible = true
	var visible_cards: Array = []
	for i in _cards.size():
		if i < _evolution_options.size():
			_cards[i].visible = true
			_fill_evolution_card(i, spell, _evolution_options[i])
			visible_cards.append(_cards[i])
		else:
			_cards[i].visible = false
	_open(visible_cards)

func _fill_evolution_card(i: int, spell: SpellData, evo: Dictionary) -> void:
	var parts := _card_parts[i]
	var color: Color = SpellLibrary.FAMILY_COLORS.get(spell.family, MenuTheme.TEXT_COLOR)
	(parts["icon"] as TextureRect).texture = SpellLibrary.get_icon(spell)
	var name_lbl := parts["name"] as Label
	name_lbl.text = evo["name"]
	name_lbl.add_theme_color_override("font_color", EVOLUTION_COLOR)
	name_lbl.add_theme_color_override("font_outline_color", color.darkened(0.7))
	(parts["bar"] as ColorRect).color = EVOLUTION_COLOR
	(parts["rank"] as Label).text = "Évolution · %s" % spell.name
	(parts["desc"] as Label).text = evo["desc"]
	(parts["changes"] as Label).visible = false

## Affiche l'écran (choix de sort ou d'évolution) : pause en solo, manette prête.
func _open(visible_cards: Array) -> void:
	vbox.visible = true
	hide_button.text = "[ Masquer ]"
	visible = true
	if pause_game:
		process_mode = Node.PROCESS_MODE_ALWAYS  # clics et manette pendant la pause
		get_tree().paused = true
	_hovered = -1
	_gamepad_cards.clear()
	if PlayerInput.uses_gamepad(player_id) and not visible_cards.is_empty():
		_gamepad_cards = visible_cards
		_gamepad_idx = 0
	_refresh_styles()

func _fill_card(i: int, spell: SpellData) -> void:
	var parts := _card_parts[i]
	var color: Color = SpellLibrary.FAMILY_COLORS.get(spell.family, MenuTheme.TEXT_COLOR)
	var equipped := _find_equipped(spell.id)
	(parts["icon"] as TextureRect).texture = SpellLibrary.get_icon(spell)
	var name_lbl := parts["name"] as Label
	name_lbl.text = spell.name
	name_lbl.add_theme_color_override("font_color", color.lightened(0.15))
	name_lbl.add_theme_color_override("font_outline_color", color.darkened(0.7))
	(parts["bar"] as ColorRect).color = color
	var rank := parts["rank"] as Label
	var desc := parts["desc"] as Label
	var changes := parts["changes"] as Label
	if equipped != null:
		rank.text = "Amélioration : rang %d → %d" % [equipped.level, equipped.level + 1]
		if equipped.level + 1 == SpellEvolutions.RANK and not SpellEvolutions.options(equipped.id).is_empty():
			rank.text += "  ·  Évolution !"
		desc.text = SpellLibrary.format_description(equipped, equipped.level + 1)
		changes.text = "\n".join(GRIMOIRE.rank_changes(equipped, equipped.level, equipped.level + 1))
	else:
		rank.text = "Ultime" if spell.is_ulti else "Nouveau sort"
		desc.text = SpellLibrary.format_description(spell)
		changes.text = ""
	changes.visible = not changes.text.is_empty()

func _refresh_styles() -> void:
	for i in _cards.size():
		var highlighted: bool = not _gamepad_cards.is_empty() and _gamepad_cards[_gamepad_idx] == _cards[i]
		var style := _style_highlight if highlighted else (_style_hover if i == _hovered else _style_normal)
		_cards[i].add_theme_stylebox_override("panel", style)

func _unhandled_input(event: InputEvent) -> void:
	if not PlayerInput.uses_gamepad(player_id) or not visible or _gamepad_cards.is_empty():
		return
	if event.is_action_pressed("ui_left"):
		_gamepad_idx = (_gamepad_idx - 1 + _gamepad_cards.size()) % _gamepad_cards.size()
		_refresh_styles()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_gamepad_idx = (_gamepad_idx + 1) % _gamepad_cards.size()
		_refresh_styles()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("p2_spell_1"):
		_on_card_pressed(_cards.find(_gamepad_cards[_gamepad_idx]))
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed \
			and (event as InputEventJoypadButton).button_index == JOY_BUTTON_Y:
		_on_reroll_pressed()
		get_viewport().set_input_as_handled()

# --- Relance du tirage ---

func _refresh_reroll() -> void:
	_reroll_button.visible = spell_book.can_reroll(current_level, current_choices)
	_reroll_button.text = "Relancer le tirage (1 fois par partie)"
	if PlayerInput.uses_gamepad(player_id):
		_reroll_button.text += "  ·  Y"

func _on_reroll_pressed() -> void:
	if not visible or not spell_book.can_reroll(current_level, current_choices):
		return
	show_choices(current_level, spell_book.reroll_choices(current_level, current_choices))

func _find_equipped(id: StringName) -> SpellData:
	for spell in spell_book.active_spells:
		if spell != null and spell.id == id:
			return spell
	if spell_book.ulti_spell != null and spell_book.ulti_spell.id == id:
		return spell_book.ulti_spell
	return null

## Fin de partie : fermeture sans choix (et sans laisser le jeu en pause).
func close() -> void:
	_gamepad_cards.clear()
	if visible and pause_game:
		get_tree().paused = false
	visible = false

func _on_hide_button_pressed() -> void:
	vbox.visible = not vbox.visible
	overlay.visible = vbox.visible
	if pause_game:
		get_tree().paused = vbox.visible
	hide_button.text = "[ Choix ]" if not vbox.visible else "[ Masquer ]"

func _on_card_pressed(index: int) -> void:
	if _evolution_spell != null:
		if index < 0 or index >= _evolution_options.size():
			return
		var spell_id := _evolution_spell.id
		_evolution_spell = null
		_gamepad_cards.clear()
		visible = false
		if pause_game:
			get_tree().paused = false
		evolution_chosen.emit(spell_id, _evolution_options[index]["id"])
		return
	if index < 0 or index >= current_choices.size():
		return
	var spell := current_choices[index]
	_gamepad_cards.clear()
	visible = false
	if pause_game:
		get_tree().paused = false
	spell_chosen.emit(current_level, spell)
