extends Control

## Menu principal : pages et sous-menus construits en code (thème MenuTheme).
##   Solo (Didacticiel, Bac à sable, Survie) · Multijoueur local (Coop, Versus) ·
##   Multijoueur · Grimoire (Bestiaire, Sorts, Héros) · Options (+ Contrôles) ·
##   Crédits · Quitter
## Navigation souris, clavier et manette (focus) ; Échap / B = page précédente, avec le
## focus rendu au bouton qui avait ouvert la page.

const MENU_BACKDROP_SCRIPT: GDScript = preload("res://scripts/main_menu/menu_backdrop.gd")
## Préchargé (et non via class_name) : ne dépend pas du cache des classes de l'éditeur
const GRIMOIRE: GDScript = preload("res://scripts/ui/grimoire.gd")
const BUTTON_SIZE := Vector2(320.0, 50.0)
## Pages hautes : le grand titre est masqué pour leur laisser la place
const TALL_PAGES: Array[String] = ["controls", "credits", "bestiary", "spells", "heroes"]
const SCROLL_SPEED: float = 700.0

var _frame: PanelContainer
var _pages: Dictionary = {}        # nom -> VBoxContainer
var _parent_page: Dictionary = {}  # nom -> page précédente ("" pour l'accueil)
var _return_focus: Dictionary = {} # nom -> bouton à re-sélectionner en revenant
var _scrolls: Dictionary = {}      # nom -> ScrollContainer (défilement manette / clavier)
var _current: String = ""
var _header: Array[Control] = []  # titre + sous-titre
static var _welcome_asked: bool = false  # proposition du didacticiel déjà faite cette session

func _ready() -> void:
	# Retour au menu = fin de toute session réseau ; message éventuel (ex. hôte parti)
	if Network.is_online():
		Network.leave()
	_build()
	# Premier lancement : proposer le didacticiel (une fois par session au plus)
	if not GameSettings.tutorial_done and not _welcome_asked:
		_welcome_asked = true
		_show("welcome")
	else:
		_show("main")

func _process(delta: float) -> void:
	# Pages longues (crédits, grimoire) : défilement à la croix / au stick / aux flèches
	var scroll: ScrollContainer = _scrolls.get(_current)
	if scroll:
		var axis := Input.get_axis("ui_up", "ui_down")
		if absf(axis) > 0.2:
			scroll.scroll_vertical += int(axis * SCROLL_SPEED * delta)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _current != "main":
		_go_back()
		get_viewport().set_input_as_handled()

# --- Construction ---

func _build() -> void:
	# Fond animé : une ligne de jeu vivante, sous le menu (calque -1)
	var backdrop_layer := CanvasLayer.new()
	backdrop_layer.layer = -1
	add_child(backdrop_layer)
	backdrop_layer.add_child(MENU_BACKDROP_SCRIPT.new())
	# Titre fixe en haut ; panneau centré entre le titre et la rangée d'arbres du bas du
	# décor (96 px en 720 de haut). Une page trop haute déborde vers le bas, jamais sur
	# le titre (espaceurs extensibles plutôt qu'un CenterContainer).
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_top = 12.0
	column.offset_bottom = -96.0
	column.add_theme_constant_override("separation", 0)
	MenuTheme.apply(column)
	add_child(column)

	var title := Label.new()
	title.text = "EPIC LINE BATTLE"
	title.theme_type_variation = &"LightLabel"
	title.add_theme_font_override("font", MenuTheme.title_font())
	title.add_theme_font_size_override("font_size", 80)
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_outline_color", Color(0.18, 0.09, 0.04))
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 6)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_header.append(title)
	var subtitle := Label.new()
	subtitle.text = "alpha v0.1"
	subtitle.theme_type_variation = &"LightLabel"
	subtitle.add_theme_color_override("font_color", Color(0.85, 0.78, 0.65))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)
	_header.append(subtitle)
	if Network.pending_message != "":
		var msg := Label.new()
		msg.text = Network.pending_message
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		msg.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
		column.add_child(msg)
		Network.pending_message = ""

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 14.0)
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(gap)
	_frame = PanelContainer.new()
	_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_frame)
	var gap_bottom := Control.new()
	gap_bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(gap_bottom)

	var main := _page("main", "", "")
	_button(main, "Solo", _open.bind("solo"))
	_button(main, "Multijoueur local", _open.bind("local"))
	_button(main, "Multijoueur", func() -> void: SceneManager.goto("lobby"))
	_button(main, "Grimoire", _open.bind("grimoire"))
	_button(main, "Options", _open.bind("options"))
	_button(main, "Crédits", _open.bind("credits"))
	_button(main, "Quitter", func() -> void: get_tree().quit())

	var welcome := _page("welcome", "Bienvenue !", "main")
	_hint(welcome, "Première partie ? Le didacticiel t'apprend l'essentiel en quelques minutes.")
	_button(welcome, "Faire le didacticiel", func() -> void: SceneManager.goto("tutorial"))
	_button(welcome, "Plus tard", func() -> void: _show("main"))
	_button(welcome, "Ne plus demander", func() -> void:
		GameSettings.set_tutorial_done(true)
		_show("main"))

	var solo := _page("solo", "Solo", "main")
	_button(solo, "Didacticiel", func() -> void: SceneManager.goto("tutorial"))
	_button(solo, "Bac à sable", func() -> void: SceneManager.goto("solo"))
	_button(solo, "Survie", func() -> void: SceneManager.goto("survival"))
	_back_button(solo)

	var local := _page("local", "Multijoueur local", "main")
	_button(local, "Coop  (même ligne)", func() -> void: SceneManager.goto("coop"))
	_button(local, "Versus  (écran partagé)", func() -> void: SceneManager.goto("splitscreen"))
	_hint(local, "Clavier / souris + manette, sur le même écran.")
	_back_button(local)

	var grimoire := _page("grimoire", "Grimoire", "main")
	_button(grimoire, "Bestiaire", _open.bind("bestiary"))
	_button(grimoire, "Sorts", _open.bind("spells"))
	_button(grimoire, "Héros", _open.bind("heroes"))
	_back_button(grimoire)
	# Pages du Grimoire : générées depuis les données du jeu (Grimoire)
	for entry in [["bestiary", "Bestiaire", GRIMOIRE.build_bestiary], ["spells", "Sorts", GRIMOIRE.build_spells],
			["heroes", "Héros", GRIMOIRE.build_heroes]]:
		var page := _page(entry[0], entry[1], "grimoire")
		var content: Control = (entry[2] as Callable).call()
		page.add_child(content)
		_scrolls[entry[0]] = content.get_meta(&"scroll")
		_back_button(page)

	var options := _page("options", "Options", "main")
	MenuWidgets.build_options(options, _open.bind("controls"))
	_back_button(options)

	var controls := _page("controls", "Contrôles", "options")
	controls.add_child(MenuWidgets.build_controls())
	_back_button(controls)

	var credits := _page("credits", "Crédits", "main")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(800.0, 380.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(MenuWidgets.build_credits())
	credits.add_child(scroll)
	_scrolls["credits"] = scroll
	_back_button(credits)

func _page(page_name: String, title: String, parent: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.visible = false
	if title != "":
		var label := Label.new()
		label.text = title
		label.theme_type_variation = &"TitleBanner"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		page.add_child(label)
	_frame.add_child(page)
	_pages[page_name] = page
	_parent_page[page_name] = parent
	return page

func _button(page: Control, text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = BUTTON_SIZE
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(callback)
	page.add_child(b)
	return b

func _back_button(page: Control) -> void:
	var b := _button(page, "Retour", _go_back)
	b.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)

func _hint(page: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	page.add_child(l)

# --- Navigation ---

func _open(page_name: String) -> void:
	_return_focus[page_name] = get_viewport().gui_get_focus_owner()
	_show(page_name)

func _go_back() -> void:
	var from := _current
	var parent: String = _parent_page.get(from, "main")
	_show(parent if parent != "" else "main")
	var back_to: Control = _return_focus.get(from)
	if is_instance_valid(back_to) and back_to.is_visible_in_tree():
		back_to.grab_focus()

func _show(page_name: String) -> void:
	_current = page_name
	for h in _header:
		h.visible = page_name not in TALL_PAGES
	for p in _pages:
		_pages[p].visible = p == page_name
	var scroll: ScrollContainer = _scrolls.get(page_name)
	if scroll:
		scroll.scroll_vertical = 0
	var first := _first_focusable(_pages[page_name])
	if first:
		first.grab_focus()

func _first_focusable(node: Node) -> Control:
	for child in node.get_children():
		if child is Control and (child as Control).focus_mode == Control.FOCUS_ALL \
				and (child as Control).visible and not (child is BaseButton and child.disabled):
			return child
		var inner := _first_focusable(child)
		if inner:
			return inner
	return null
