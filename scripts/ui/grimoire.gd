class_name Grimoire
extends RefCounted

## Grimoire du menu principal : Sorts, Bestiaire, Héros. Tout est généré depuis les
## données du jeu (SpellLibrary, MonsterRoster, WaveUpgrades, WaveSpawner, HeroLibrary)
## pour rester à jour après chaque rééquilibrage — aucune valeur recopiée ici, seulement
## des libellés et une phrase par capacité spéciale.
## Chaque page renvoie un VBox [onglets, zone défilante] ; la ScrollContainer est en
## méta "scroll" (défilement à la manette / aux flèches par le menu principal).

const WAVE_SPAWNER: GDScript = preload("res://scripts/wave_spawner/wave_spawner.gd")
const ANIMATED_ICON: GDScript = preload("res://scripts/ui/animated_icon.gd")
const VIEW_SIZE := Vector2(940.0, 440.0)
const RANKS: Array[int] = [1, 3, 5]

## Libellés des valeurs de sorts (clés de base_values)
const KEY_LABELS: Dictionary = {
	"damage": "Dégâts", "damage_per_tick": "Dégâts / tick", "damage_per_second": "Dégâts / s",
	"damage_per_target": "Dégâts / cible", "shell_damage": "Dégâts / obus", "heal_amount": "Soin",
	"heal_per_tick": "Soin / tick", "heal_per_target": "Soin / cible", "heal_percent": "Soin (% PV max)",
	"shield_amount": "Bouclier", "shield_percent": "Bouclier (% PV max)", "radius": "Rayon",
	"explosion_radius": "Rayon d'explosion", "shell_radius": "Rayon d'obus", "range": "Portée",
	"max_range": "Portée max", "chain_range": "Portée du rebond", "chain_count": "Rebonds",
	"damage_falloff": "Dégâts conservés / rebond", "duration": "Durée", "cooldown": "Recharge",
	"stun_duration": "Étourdissement", "slow_percent": "Ralentissement", "slow_duration": "Durée du ralenti",
	"slow_cap": "Ralenti max (équipe)", "speed": "Vitesse", "speed_bonus": "Bonus de vitesse",
	"knockback_force": "Recul", "charge_distance": "Distance de charge", "attack_debuff": "Attaque ennemie",
	"damage_reduction": "Réduction des dégâts", "damage_bonus": "Bonus de dégâts",
	"attack_speed_bonus": "Bonus de vitesse d'attaque", "attack_speed_multiplier": "Vitesse d'attaque des tours",
	"lifesteal": "Vol de vie", "execute_threshold": "Seuil d'exécution", "execute_multiplier": "Dégâts sous le seuil",
	"hits_required": "Attaques nécessaires", "max_targets": "Cibles max", "gold_bonus_percent": "Or bonus",
	"gold_bonus_cap": "Or bonus max (équipe)", "reward_multiplier": "Récompenses", "health_bonus": "PV max bonus",
	"base_health_bonus": "PV de la base", "size_scale": "Taille", "length": "Longueur", "width": "Largeur",
	"impact_delay": "Délai d'impact", "attack_interval": "Cadence de tir", "pulse_interval": "Cadence",
	"shot_interval": "Cadence de tir", "tower_health": "PV de la tour", "tower_bonus": "Bonus des tours",
	"range_bonus": "Bonus de portée", "vulnerability": "Dégâts subis en plus", "wall_radius": "Distance devant la base",
	"target_max_health_ratio": "Bonus (PV max de la cible)", "missing_health_ratio": "Bonus (PV manquants)",
}
## Valeurs affichées en pourcentage (0.3 → 30 %)
const PERCENT_KEYS: Array[String] = ["heal_percent", "shield_percent", "slow_percent", "slow_cap",
	"damage_falloff", "attack_debuff", "damage_reduction", "damage_bonus", "attack_speed_bonus",
	"lifesteal", "execute_threshold", "gold_bonus_percent", "gold_bonus_cap", "health_bonus",
	"tower_bonus", "vulnerability", "speed_bonus", "target_max_health_ratio", "missing_health_ratio"]
const SECOND_KEYS: Array[String] = ["duration", "cooldown", "stun_duration", "slow_duration",
	"impact_delay", "attack_interval", "pulse_interval", "shot_interval"]
const MULTIPLIER_KEYS: Array[String] = ["execute_multiplier", "reward_multiplier", "size_scale",
	"attack_speed_multiplier"]
## Capacité spéciale de chaque monstre envoyable (docs/MONSTERS.md §5)
const MONSTER_NOTES: Dictionary = {
	&"grunt": "Monstre de mêlée de base, pas cher.",
	&"archer": "Attaque à distance.",
	&"runner": "Ignore le héros et fonce vers la base.",
	&"swarm": "Un envoi = %d petits monstres.",
	&"brute": "Encaisse énormément de dégâts.",
	&"sapper": "Siège : cible les tours en priorité, dégâts ×%s contre elles.",
	&"shaman": "Soigne le monstre allié le plus blessé à portée (jamais un autre Chaman).",
	&"kamikaze": "Explose au contact du héros ou d'une tour, puis meurt.",
	&"assassin": "Ignore les tours et traque le héros de loin.",
	&"saboteur": "À son premier coup, bloque un sort du héros pendant %s s.",
}

# --- Briques communes ---

static func _tabbed(tabs: Array) -> VBoxContainer:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 6)
	root.add_child(bar)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = VIEW_SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	root.set_meta(&"scroll", scroll)
	var group := ButtonGroup.new()
	for tab in tabs:
		var b := Button.new()
		b.text = tab[0]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(118.0, 40.0)
		if tab[1] is Color:
			for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(state, (tab[1] as Color).darkened(0.35))
		var builder: Callable = tab[2]
		b.toggled.connect(func(on: bool) -> void:
			if on:
				_show(scroll, builder)
		)
		bar.add_child(b)
	if bar.get_child_count() > 0:
		(bar.get_child(0) as Button).button_pressed = true
	return root

static func _show(scroll: ScrollContainer, builder: Callable) -> void:
	for child in scroll.get_children():
		child.queue_free()
	var content: Control = builder.call()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	scroll.scroll_vertical = 0

static func _list() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	return v

## Encart d'une fiche (même style que la description des cartes de level up).
static func _card() -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.45, 0.28, 0.12, 0.1)
	s.border_color = Color(0.5, 0.36, 0.22, 0.45)
	s.set_border_width_all(2)
	s.set_content_margin_all(10.0)
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

## wrap : retour à la ligne (textes longs) ; jamais dans une grille ou à côté d'un nom
## (une cellule qui peut se replier est écrasée à 1 caractère de large).
static func _label(text: String, size: int = 14, color: Color = MenuTheme.TEXT_COLOR, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

## Nom en police de titre, à une couleur (famille, équipe) avec contour sombre.
static func _name(text: String, color: Color, size: int = 24) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", MenuTheme.title_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color.lightened(0.15))
	l.add_theme_color_override("font_outline_color", color.darkened(0.7))
	l.add_theme_constant_override("outline_size", 3)
	return l

static func _section(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", MenuTheme.title_font())
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", MenuTheme.TEXT_COLOR)
	return l

static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else String.num(v, 1)

## Ce qui change entre deux rangs d'un sort, une ligne par valeur : « Dégâts : 23 → 26 »
## (valeurs pures, sans bonus de héros, comme le reste de l'interface).
static func rank_changes(spell: SpellData, from_rank: int, to_rank: int) -> PackedStringArray:
	var lines := PackedStringArray()
	for key: String in spell.base_values:
		var before := SpellLibrary.get_value(spell, key, from_rank)
		var after := SpellLibrary.get_value(spell, key, to_rank)
		if not is_equal_approx(before, after):
			lines.append("%s : %s → %s" % [KEY_LABELS.get(key, key), _fmt(key, before), _fmt(key, after)])
	return lines

static func _fmt(key: String, v: float) -> String:
	if key in PERCENT_KEYS:
		return "%d %%" % roundi(v * 100.0)
	if key in MULTIPLIER_KEYS:
		return "×%s" % _num(v)
	if key in SECOND_KEYS:
		return "%s s" % _num(v)
	return _num(v)

# --- Sorts ---

static func build_spells() -> VBoxContainer:
	var tabs: Array = []
	for family in SpellLibrary.FAMILIES:
		tabs.append([String(family), SpellLibrary.FAMILY_COLORS[family], _spells_of.bind(family)])
	tabs.append(["Ultis", MenuTheme.ACCENT_GOLD, _ultis])
	return _tabbed(tabs)

static func _spells_of(family: StringName) -> Control:
	var list := _list()
	for spell in SpellLibrary.get_spells_by_family(family):
		list.add_child(_spell_card(spell))
	return list

static func _ultis() -> Control:
	var list := _list()
	list.add_child(_label("Au niveau 10, une carte d'ulti par famille draftée ; aux niveaux 20, 30… l'ulti équipé monte de rang.",
		13, MenuTheme.TEXT_MUTED))
	for family in SpellLibrary.FAMILIES:
		var ultis := SpellLibrary.get_ultis(family)
		if ultis.is_empty():
			continue
		list.add_child(_name(String(family), SpellLibrary.FAMILY_COLORS[family], 28))
		for spell in ultis:
			list.add_child(_spell_card(spell))
	return list

static func _spell_card(spell: SpellData) -> PanelContainer:
	var color: Color = SpellLibrary.FAMILY_COLORS.get(spell.family, MenuTheme.TEXT_COLOR)
	var card := _card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var icon := TextureRect.new()
	icon.texture = SpellLibrary.get_icon(spell)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(52.0, 52.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	info.add_child(head)
	head.add_child(_name(spell.name, color))
	var kind := "Ultime" if spell.is_ulti else ("Passif" if spell.is_passive else "Actif")
	var tag := _label("%s · %s" % [kind, spell.family], 12, MenuTheme.TEXT_MUTED, false)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tag)
	info.add_child(_label(SpellLibrary.format_description(spell, 1), 14))
	# Valeurs aux rangs 1 / 3 / 5 (valeurs fixes : une seule colonne)
	var grid := GridContainer.new()
	grid.columns = RANKS.size() + 1
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 1)
	info.add_child(grid)
	grid.add_child(_label("", 12, MenuTheme.TEXT_COLOR, false))
	for r in RANKS:
		grid.add_child(_label("Rang %d" % r, 12, MenuTheme.TEXT_MUTED, false))
	for key: String in spell.base_values:
		grid.add_child(_label(KEY_LABELS.get(key, key), 12, MenuTheme.TEXT_MUTED, false))
		var fixed: bool = SpellLibrary.is_fixed_key(spell, key)
		for i in RANKS.size():
			var text := _fmt(key, SpellLibrary.get_value(spell, key, RANKS[i])) if (i == 0 or not fixed) else "—"
			grid.add_child(_label(text, 12, MenuTheme.TEXT_COLOR, false))
	if spell.cast_range > 0.0:
		info.add_child(_label("Portée de lancement : %s" % _num(spell.cast_range), 12, MenuTheme.TEXT_MUTED))
	var evolutions := SpellEvolutions.options(spell.id)
	if not evolutions.is_empty():
		info.add_child(_label("Évolutions au rang %d (une au choix) :" % SpellEvolutions.RANK, 12, MenuTheme.ACCENT_GOLD))
		for evo: Dictionary in evolutions:
			info.add_child(_label("• %s — %s" % [evo["name"], evo["desc"]], 12, MenuTheme.TEXT_COLOR))
	return card

# --- Bestiaire ---

static func build_bestiary() -> VBoxContainer:
	return _tabbed([
		["Vagues neutres", null, _neutral_waves],
		["Monstres envoyables", null, _roster],
	])

## Planche HAS d'un monstre : variante 0 (de base) ou 1 (améliorée : Élites), avec repli
## sur la 0 si la variante n'existe pas.
static func _sheet_path(base: String, variant: int = 0) -> String:
	var path := WaveUpgrades.HAS_ROOT + base + "_%d_16x16.png" % variant
	if not ResourceLoader.exists(path):
		path = WaveUpgrades.HAS_ROOT + base + "_0_16x16.png"
	return path

static func _monster_row(sheets: Array, title: String, title_color: Color, lines: Array,
		variant: int = 0, tint: Color = Color.WHITE) -> PanelContainer:
	var card := _card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var icons := HBoxContainer.new()
	icons.custom_minimum_size = Vector2(150.0, 0.0)
	icons.add_theme_constant_override("separation", 0)
	icons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icons)
	for base: String in sheets:
		var icon: TextureRect = ANIMATED_ICON.from_sheet(_sheet_path(base, variant), 72.0)
		icon.modulate = tint
		icons.add_child(icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)
	info.add_child(_name(title, title_color))
	for line in lines:
		info.add_child(_label(line[0], line[1], line[2]))
	return card

static func _neutral_waves() -> Control:
	var list := _list()
	var gold: int = WAVE_SPAWNER.BASE_GOLD
	list.add_child(_section("Vagues neutres"))
	list.add_child(_label(("Chaque ligne reçoit ses vagues ; elles attaquent la base de l'équipe. " +
		"Les monstres gagnent +%d %% de PV et de dégâts par niveau moyen des héros qui défendent. " +
		"%d monstres par vague, +1 toutes les 2 vagues (%d max). Chaque kill : %d or (au tueur) et %s XP " +
		"(aux héros vivants à proximité).") % [roundi(WAVE_SPAWNER.SCALING_PER_LEVEL * 100.0),
		WAVE_SPAWNER.BASE_COUNT, WAVE_SPAWNER.MAX_COUNT, gold, _num(WAVE_SPAWNER.BASE_XP)], 13, MenuTheme.TEXT_MUTED))
	var base_look: Dictionary = WaveUpgrades.NEUTRAL_LOOKS[&""]
	list.add_child(_monster_row(base_look["sheets"], "Monstre de vague (T1)", MenuTheme.TEXT_COLOR, [
		["PV %s · Dégâts %s · Vitesse %s · Attaque toutes les %s s" % [_num(WAVE_SPAWNER.BASE_HEALTH),
			_num(WAVE_SPAWNER.BASE_DAMAGE), _num(WAVE_SPAWNER.BASE_SPEED), _num(WAVE_SPAWNER.BASE_ATTACK_COOLDOWN)], 14, MenuTheme.TEXT_COLOR],
	]))
	list.add_child(_section("Améliorations des vagues (achat d'équipe)"))
	list.add_child(_label("L'équipe améliore les vagues qu'elle ENVOIE à l'adversaire, à la majorité des votes. " +
		"T2 puis T3 : un choix définitif parmi deux options à chaque palier.", 13, MenuTheme.TEXT_MUTED))
	for tier in [2, 3]:
		for option: StringName in WaveUpgrades.get_options(tier):
			var mults: Dictionary = WaveUpgrades.MULTIPLIERS.get(option, {})
			var parts: Array[String] = []
			for key in [["count", "Nombre"], ["health", "PV"], ["damage", "Dégâts"], ["speed", "Vitesse"], ["reward", "Récompense"]]:
				if mults.has(key[0]):
					parts.append("%s ×%s" % [key[1], _num(mults[key[0]])])
			# Apparence comme en jeu (WaveUpgrades.pick_neutral_look) : T2 = sprites du
			# type ; T3 = créatures du trait
			var look: Dictionary = (WaveUpgrades.NEUTRAL_LOOKS if tier == 2 else WaveUpgrades.T3_LOOKS).get(option, {})
			var sheets: Array = look.get("sheets", [])
			var variant := int(look.get("variant", 0))
			var tint := Color.WHITE
			list.add_child(_monster_row(sheets, "T%d · %s — %d or / joueur" % [tier, WaveUpgrades.get_display_name(option),
				WaveUpgrades.get_cost(tier)], MenuTheme.ACCENT_GOLD if tier == 3 else MenuTheme.TEXT_COLOR, [
				[WaveUpgrades.get_description(option), 14, MenuTheme.TEXT_COLOR],
				["  ·  ".join(parts), 12, MenuTheme.TEXT_MUTED],
			], variant, tint))
	return list

static func _roster() -> Control:
	var list := _list()
	list.add_child(_section("Monstres envoyables"))
	var tiers: Array[String] = []
	for t in [2, 3]:
		tiers.append("T%d : %d or (stats ×%s)" % [t, MonsterRoster.TIER_UNLOCK_COSTS[t],
			_num(MonsterRoster.TIER_STAT_MULT[t])])
	list.add_child(_label(("Envoyés depuis la roue (Tab / LT) dans la ligne adverse ; chaque envoi augmente ton revenu. " +
		"Paliers personnels : %s. Un palier renforce aussi les monstres déjà débloqués.") % ", ".join(tiers),
		13, MenuTheme.TEXT_MUTED))
	for id in MonsterRoster.IDS:
		if id not in MonsterRoster.IMPLEMENTED:
			continue
		var d := MonsterRoster.get_data(id)
		var note := monster_note(id)
		var stats := "PV %s · Dégâts %s · Vitesse %s · Portée %s" % [_num(d.get("health", 0.0)),
			_num(d.get("damage", 0.0)), _num(d.get("speed", 0.0)), _num(d.get("range", 0.0))]
		if d.has("heal_amount"):
			stats += " · Soin %s toutes les %s s" % [_num(d["heal_amount"]), _num(d["heal_interval"])]
		if d.has("explosion_damage"):
			stats += " · Explosion %s (rayon %s)" % [_num(d["explosion_damage"]), _num(d["explosion_radius"])]
		var tier := MonsterRoster.get_unlock_tier(id)
		list.add_child(_monster_row([d.get("sheet", "")], "%s  (T%d)" % [MonsterRoster.get_display_name(id), tier],
			d.get("color", MenuTheme.TEXT_COLOR), [
			[note, 14, MenuTheme.TEXT_COLOR],
			[stats, 12, MenuTheme.TEXT_MUTED],
			["Coût %d or · Stock %d · +1 toutes les %s s" % [MonsterRoster.get_cost(id, tier),
				MonsterRoster.get_max_stock(id), _num(MonsterRoster.get_regen_time(id))], 12, MenuTheme.TEXT_MUTED],
		]))
	return list

## Capacité spéciale d'un monstre envoyable, valeurs comprises (Grimoire, roue d'envoi).
static func monster_note(id: StringName) -> String:
	var note: String = MONSTER_NOTES.get(id, "")
	if id == &"swarm":
		note = note % MonsterRoster.get_count(id)
	elif id == &"sapper":
		note = note % _num(WaveUpgrades.SIEGE_TOWER_DAMAGE_MULT)
	elif id == &"saboteur":
		note = note % _num(float(MonsterRoster.get_data(id).get("silence_duration", 0.0)))
	return note

# --- Héros ---

static func build_heroes() -> VBoxContainer:
	return _tabbed([["Archétypes", null, _heroes]])

static func _heroes() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for a in HeroLibrary.get_all():
		row.add_child(_hero_card(a))
	return row

static func _hero_card(a: HeroArchetype) -> PanelContainer:
	var card := _card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var portrait: TextureRect = ANIMATED_ICON.new()
	if a.sprite_sheet:
		portrait.set("frames", SheetFrames.build(a.sprite_sheet, a.sprite_sheet_frame, SheetFrames.HAS_ROWS, {}, []))
	portrait.custom_minimum_size = Vector2(80.0, 80.0)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(portrait)
	var title := _name(a.name, MenuTheme.TEXT_COLOR, 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var tagline := _label(a.description, 13, MenuTheme.TEXT_MUTED)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tagline)
	for s in a.strengths:
		v.add_child(_label("+  " + s, 12, MenuTheme.ACCENT_GOOD))
	for w in a.weaknesses:
		v.add_child(_label("–  " + w, 12, MenuTheme.ACCENT_BAD))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	v.add_child(grid)
	for cell in ["", "Niveau 1", "Par niveau"]:
		grid.add_child(_label(cell, 12, MenuTheme.TEXT_MUTED, false))
	var rows := [
		["PV", _num(a.base_health), "+" + _num(a.health_per_level)],
		["Armure", "%d %%" % roundi(a.base_armor * 100.0), "+%s %%" % _num(a.armor_per_level * 100.0)],
		["Attaque", _num(a.base_attack_damage), "+" + _num(a.attack_damage_per_level)],
		["Vit. d'attaque", "%s / s" % _num(a.base_attack_speed), "+" + String.num(a.attack_speed_per_level, 2)],
		["Portée", _num(a.base_attack_range), "—"],
		["Déplacement", _num(a.base_move_speed), "—"],
	]
	for r in rows:
		for cell in r:
			grid.add_child(_label(cell, 12, MenuTheme.TEXT_COLOR, false))
	if a.cleave_ratio > 0.0:
		v.add_child(_label("Passif — Balayage : %d %% des dégâts aux monstres proches de la cible." %
			roundi(a.cleave_ratio * 100.0), 12, MenuTheme.TEXT_COLOR))
	if a.lifesteal > 0.0:
		v.add_child(_label("Passif — Vol de vie : %d %% des dégâts d'auto-attaque rendus en PV." %
			roundi(a.lifesteal * 100.0), 12, MenuTheme.TEXT_COLOR))
	for family: StringName in a.family_bonuses:
		v.add_child(_label("Bonus : sorts %s ×%s." % [family, _num(a.get_family_bonus(family))],
			12, MenuTheme.TEXT_COLOR))
	return card
