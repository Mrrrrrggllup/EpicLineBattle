class_name MenuWidgets
extends RefCounted

## Briques de menu partagées par le menu principal et le menu Échap (thème MenuTheme) :
## formulaire d'options, aide des contrôles (icônes Kenney Input Prompts), crédits,
## banderole « Coming soon ».

const PROMPTS_KBM: String = "res://assets/third_party/kenney_input_prompts/Keyboard & Mouse/Default/"
const PROMPTS_PAD: String = "res://assets/third_party/kenney_input_prompts/Xbox Series/Default/"
const CREDITS_PATH: String = "res://CREDITS.md"  # inclus à l'export (include_filter)

# --- Banderole « Coming soon » ---

## Marque un bouton pas encore disponible : désactivé, sans focus, petite écharpe
## semi-transparente en biais dans le coin droit (le nom du bouton reste lisible).
static func coming_soon(button: Button) -> void:
	button.disabled = true
	button.focus_mode = Control.FOCUS_NONE
	var ribbon := Label.new()
	ribbon.text = "COMING SOON"
	ribbon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ribbon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_theme_font_override("font", MenuTheme.title_font())
	ribbon.add_theme_font_size_override("font_size", 17)
	ribbon.add_theme_color_override("font_color", MenuTheme.TEXT_LIGHT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(MenuTheme.ACCENT_BAD, 0.8)
	style.border_color = Color(0.4, 0.08, 0.05, 0.8)
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	ribbon.add_theme_stylebox_override("normal", style)
	ribbon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ribbon.grow_horizontal = Control.GROW_DIRECTION_BEGIN  # s'étend vers la gauche
	ribbon.offset_right = 10.0
	ribbon.offset_top = -4.0
	ribbon.rotation = deg_to_rad(12.0)
	ribbon.resized.connect(func() -> void: ribbon.pivot_offset = ribbon.size * 0.5)
	button.add_child(ribbon)

# --- Options ---

## Remplit `parent` avec les réglages (GameSettings, enregistrés à chaque changement).
## on_controls : ouvre l'aide des contrôles.
static func build_options(parent: Control, on_controls: Callable) -> void:
	_slider(parent, "Volume musique", GameSettings.music_volume, GameSettings.set_music_volume)
	_slider(parent, "Volume effets", GameSettings.sfx_volume, GameSettings.set_sfx_volume)
	_check(parent, "Smartcast (sorts de zone posés directement)", GameSettings.smartcast,
		GameSettings.save_smartcast)
	_check(parent, "Cercle de portée de l'attaque", GameSettings.show_range_ring,
		GameSettings.set_show_range_ring)
	_check(parent, "Flèche sur la cible visée", GameSettings.show_target_marker,
		GameSettings.set_show_target_marker)
	_check(parent, "Plein écran", GameSettings.fullscreen, GameSettings.set_fullscreen)
	var controls := Button.new()
	controls.text = "Contrôles"
	controls.custom_minimum_size = Vector2(0.0, 44.0)
	controls.pressed.connect(on_controls)
	parent.add_child(controls)
	var remap := Button.new()
	remap.text = "Remappage des touches"
	remap.custom_minimum_size = Vector2(0.0, 44.0)
	parent.add_child(remap)
	coming_soon(remap)

static func _slider(parent: Control, text: String, value: float, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(150.0, 0.0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.custom_minimum_size = Vector2(240.0, 24.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.set_value_no_signal(value)
	slider.value_changed.connect(on_change)
	row.add_child(slider)

static func _check(parent: Control, text: String, value: bool, on_change: Callable) -> void:
	var check := CheckBox.new()
	check.text = text
	check.button_pressed = value
	check.toggled.connect(on_change)
	parent.add_child(check)

# --- Contrôles ---

## Deux colonnes (clavier / souris, manette Xbox) : icônes + action.
static func build_controls() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	# Touches physiques ZQSD / WASD : on affiche la lettre de la disposition du joueur
	var move: Array = []
	for physical in [KEY_W, KEY_A, KEY_S, KEY_D]:
		var key := DisplayServer.keyboard_get_keycode_from_physical(physical)
		move.append("keyboard_" + OS.get_keycode_string(key).to_lower())
	move.append("keyboard_arrows")
	row.add_child(_controls_column("Clavier / souris", PROMPTS_KBM, [
		[move, "Se déplacer"],
		[["mouse_move"], "Viser, placer un sort de zone"],
		[["keyboard_1", "keyboard_2", "keyboard_3", "keyboard_4"], "Sorts"],
		[["keyboard_r"], "Ultime"],
		[["keyboard_ctrl", "keyboard_1"], "Monter le rang d'un sort"],
		[["keyboard_tab"], "Envoyer des monstres"],
		[["keyboard_u"], "Améliorations de vagues"],
		[["keyboard_space"], "Voir la ligne adverse"],
		[["mouse_scroll_vertical"], "Zoom"],
		[["keyboard_alt"], "Scores (maintenu)"],
		[["keyboard_escape"], "Menu"],
	]))
	row.add_child(_controls_column("Manette", PROMPTS_PAD, [
		[["xbox_stick_l"], "Se déplacer"],
		[["xbox_stick_r"], "Viser"],
		[["xbox_button_color_a", "xbox_button_color_b", "xbox_button_color_x",
			"xbox_button_color_y"], "Sorts"],
		[["xbox_rb"], "Ultime"],
		[["xbox_rt", "xbox_button_color_a"], "Monter le rang d'un sort"],
		[["xbox_lt"], "Envoyer des monstres (LB / RB : page)"],
		[["xbox_button_view"], "Améliorations de vagues"],
		[["xbox_stick_r_press"], "Voir la ligne adverse"],
		[["xbox_dpad_vertical"], "Zoom"],
		[["xbox_stick_l_press"], "Scores (maintenu)"],
		[["xbox_button_menu"], "Menu"],
	]))
	return row

## Colonne sur panneau bois : les icônes Kenney (touches blanches) sont faites pour un
## fond sombre, illisibles sur le parchemin.
static func _controls_column(title: String, dir: String, rows: Array) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"WoodPanel"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	panel.add_child(col)
	var head := Label.new()
	head.text = title
	head.theme_type_variation = &"LightLabel"
	head.add_theme_font_override("font", MenuTheme.title_font())
	head.add_theme_font_size_override("font_size", 26)
	col.add_child(head)
	for entry in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 2)
		var icons := HBoxContainer.new()
		icons.custom_minimum_size = Vector2(150.0, 0.0)
		icons.add_theme_constant_override("separation", 0)
		for glyph: String in entry[0]:
			var path := dir + glyph + ".png"
			if not ResourceLoader.exists(path):
				continue
			var tex := TextureRect.new()
			tex.texture = load(path)
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex.custom_minimum_size = Vector2(26.0, 26.0)
			icons.add_child(tex)
		line.add_child(icons)
		var label := Label.new()
		label.text = entry[1]
		label.theme_type_variation = &"LightLabel"
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(label)
		col.add_child(line)
	return panel

# --- Crédits ---

## CREDITS.md (source de vérité) mis en forme, puis Godot Engine et ses composants.
static func build_credits() -> Control:
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.selection_enabled = false
	text.custom_minimum_size = Vector2(760.0, 0.0)
	text.add_theme_font_override("bold_font", MenuTheme.title_font())
	text.add_theme_font_size_override("bold_font_size", 19)
	text.add_theme_font_size_override("normal_font_size", 14)
	text.text = _credits_bbcode()
	return text

static func _credits_bbcode() -> String:
	var out := ""
	var file := FileAccess.open(CREDITS_PATH, FileAccess.READ)
	if file:
		var bold := RegEx.create_from_string("\\*\\*(.+?)\\*\\*")
		var code := RegEx.create_from_string("`([^`]+)`")
		var new_paragraph := false
		for raw in file.get_as_text().split("\n"):
			var line := raw.strip_edges()
			if line.is_empty():
				new_paragraph = true  # ligne vide : le texte suivant ne prolonge pas la puce
				continue
			if line.begins_with("# "):
				continue
			line = code.sub(bold.sub(line, "[b]$1[/b]", true), "$1", true)
			if line.begins_with("## "):
				out += "\n[font_size=28][b]%s[/b][/font_size]\n" % line.substr(3)
			elif line.begins_with("- "):
				out += "\n•  " + line.substr(2)
			elif new_paragraph:
				out += "\n\n" + line
			else:
				out += " " + line  # suite de la puce précédente
			new_paragraph = false
		out += "\n"
	# Godot Engine : licence MIT à reproduire dans le jeu distribué
	out += "\n[font_size=28][b]Moteur[/b][/font_size]\n\n•  Ce jeu utilise [b]Godot Engine[/b] (godotengine.org/license), "
	out += "sous licence MIT :\n\n" + Engine.get_license_text().strip_edges() + "\n"
	out += "\n[font_size=28][b]Composants de Godot[/b][/font_size]\n"
	for component: Dictionary in Engine.get_copyright_info():
		var licenses: Array[String] = []
		for part: Dictionary in component.get("parts", []):
			var lic: String = part.get("license", "")
			if lic != "" and not lic in licenses:
				licenses.append(lic)
		out += "\n•  %s — %s" % [component.get("name", ""), ", ".join(licenses)]
	return out
