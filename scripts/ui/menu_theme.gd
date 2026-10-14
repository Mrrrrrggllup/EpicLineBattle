class_name MenuTheme
extends RefCounted

## Thème des menus (phase polish) : Kenney UI Pack Pixel Adventure, parchemin et bois.
## Textures agrandies ×3 sans lissage dans assets/sprites/ui/kenney/ (pixels nets).
## Appliqué menu par menu (`control.theme = MenuTheme.get_theme()`) : le HUD en jeu
## (textes blancs par-dessus la ligne) n'est pas concerné.
##
## Variations : "TitleBanner" (titre sur plaque parchemin à coins en métal), "WoodPanel" (PanelContainer
## en bois), "LightLabel" (texte clair, sur bois ou bannière).

const DIR: String = "res://assets/sprites/ui/kenney/"
## Polices des menus (OFL, accents français) : Pixelify Sans pour les textes, Jersey 10
## pour les titres et les noms (Pixelify en gras rendait B / G et e / o ambigus).
const FONT_PATH: String = "res://assets/fonts/PixelifySans.ttf"
const TITLE_FONT_PATH: String = "res://assets/fonts/Jersey10.ttf"
const TEXT_COLOR := Color(0.33, 0.2, 0.09)        # brun foncé sur parchemin
const TEXT_MUTED := Color(0.5, 0.36, 0.22)
const TEXT_LIGHT := Color(1.0, 0.95, 0.85)
const ACCENT_GOOD := Color(0.2, 0.55, 0.15)       # vert lisible sur parchemin
const ACCENT_BAD := Color(0.75, 0.2, 0.15)        # rouge lisible sur parchemin
const ACCENT_GOLD := Color(0.75, 0.45, 0.0)

static var _theme: Theme = null
static var _regular: Font = null
static var _title: Font = null

static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme

static func regular_font() -> Font:
	if _regular == null:
		_regular = _font_weight(400)
	return _regular

## Titres (bannières, noms des cartes) : Jersey 10, sans lissage (pixels nets). Petite
## police : prévoir ~1,3× la taille d'un texte en Pixelify.
static func title_font() -> Font:
	if _title == null:
		var f: FontFile = load(TITLE_FONT_PATH)
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.hinting = TextServer.HINTING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_title = f
	return _title

static func _font_weight(weight: int) -> Font:
	var v := FontVariation.new()
	v.base_font = load(FONT_PATH)
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return v

## Bloc du HUD en jeu : fond sombre translucide, liseré bois (moins lourd que les
## panneaux de menu par-dessus l'action), angles nets.
static func hud_panel(padding: float = 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.06, 0.04, 0.78)
	s.border_color = Color(0.55, 0.38, 0.2, 0.95)
	s.set_border_width_all(2)
	s.set_content_margin_all(padding)
	s.content_margin_left = padding + 2.0
	s.content_margin_right = padding + 2.0
	return s

## Applique le thème à un menu (et à tout son contenu), pixels nets.
static func apply(root: Control) -> void:
	root.theme = get_theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

## Cadre 9-slice d'une texture du pack (bordures répétées), réutilisable par les écrans.
static func box(file: String, margin_lr: float, margin_tb: float, content: float,
		modulate := Color.WHITE) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load(DIR + file)
	s.texture_margin_left = margin_lr
	s.texture_margin_right = margin_lr
	s.texture_margin_top = margin_tb
	s.texture_margin_bottom = margin_tb
	s.set_content_margin_all(content)
	s.modulate_color = modulate
	# Bordures répétées (pas étirées) : les détails du bois restent nets
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return s

static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = regular_font()
	t.default_font_size = 16
	# Panneaux
	# Bordure de 15 px : marge intérieure de 26 pour que le texte ne colle pas au bord
	var parchment := box("panel_parchment.png", 18.0, 18.0, 26.0)
	t.set_stylebox("panel", "Panel", parchment)
	t.set_stylebox("panel", "PanelContainer", parchment)
	t.set_type_variation("WoodPanel", "PanelContainer")
	t.set_stylebox("panel", "WoodPanel", box("panel_wood.png", 15.0, 15.0, 16.0))
	# Textes
	t.set_color("font_color", "Label", TEXT_COLOR)
	t.set_color("default_color", "RichTextLabel", TEXT_COLOR)
	t.set_type_variation("LightLabel", "Label")
	t.set_color("font_color", "LightLabel", TEXT_LIGHT)
	t.set_color("font_outline_color", "LightLabel", Color(0.2, 0.1, 0.05))
	t.set_constant("outline_size", "LightLabel", 4)
	t.set_type_variation("TitleBanner", "Label")
	# Titres : plaque parchemin à coins en métal (Kenney, tuile 5,1 des grandes tuiles
	# « Thick outline »). La bannière rouge pliée a été écartée (2026-10-14).
	var plate := box("plate_parchment.png", 30.0, 30.0, 0.0)
	plate.content_margin_left = 34.0
	plate.content_margin_right = 34.0
	plate.content_margin_top = 16.0
	plate.content_margin_bottom = 16.0
	t.set_stylebox("normal", "TitleBanner", plate)
	t.set_color("font_color", "TitleBanner", TEXT_COLOR)
	t.set_font_size("font_size", "TitleBanner", 32)
	t.set_font("font", "TitleBanner", title_font())
	# Boutons : parchemin, plus clair au survol, plus sombre enfoncé
	t.set_stylebox("normal", "Button", box("button.png", 12.0, 15.0, 12.0))
	t.set_stylebox("hover", "Button", box("button.png", 12.0, 15.0, 12.0, Color(1.12, 1.08, 1.0)))
	t.set_stylebox("pressed", "Button", box("button.png", 12.0, 15.0, 12.0, Color(0.82, 0.74, 0.62)))
	t.set_stylebox("disabled", "Button", box("button.png", 12.0, 15.0, 12.0, Color(0.7, 0.7, 0.7, 0.6)))
	var focus := StyleBoxFlat.new()  # navigation manette : liseré doré
	focus.draw_center = false
	focus.border_color = Color(1.0, 0.75, 0.15)
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(4)
	t.set_stylebox("focus", "Button", focus)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		t.set_color(state, "Button", TEXT_COLOR)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.4, 0.35, 0.8))
	# Cases à cocher (cases rondes Kenney)
	# Tous les états d'icône (le défaut de Godot gardait des icônes plus hautes et
	# donnait des lignes de 56 px)
	var on: Texture2D = load(DIR + "check_on.png")
	var off: Texture2D = load(DIR + "check_off.png")
	for icon in ["checked", "checked_disabled", "radio_checked", "radio_checked_disabled"]:
		t.set_icon(icon, "CheckBox", on)
	for icon in ["unchecked", "unchecked_disabled", "radio_unchecked", "radio_unchecked_disabled"]:
		t.set_icon(icon, "CheckBox", off)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		t.set_stylebox(state, "CheckBox", empty)
	t.set_stylebox("focus", "CheckBox", focus)  # liseré doré visible à la manette
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(state, "CheckBox", TEXT_COLOR)
	# Champs de texte (salon)
	t.set_stylebox("normal", "LineEdit", box("button.png", 12.0, 15.0, 10.0, Color(1.05, 1.05, 1.05)))
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_stylebox("read_only", "LineEdit", box("button.png", 12.0, 15.0, 10.0, Color(0.92, 0.88, 0.8)))
	t.set_color("font_color", "LineEdit", TEXT_COLOR)
	t.set_color("font_uneditable_color", "LineEdit", TEXT_COLOR)
	t.set_color("font_placeholder_color", "LineEdit", Color(TEXT_MUTED, 0.7))
	t.set_color("caret_color", "LineEdit", TEXT_COLOR)
	t.set_color("selection_color", "LineEdit", Color(ACCENT_GOLD, 0.35))
	t.set_color("font_selected_color", "LineEdit", TEXT_COLOR)
	return t
