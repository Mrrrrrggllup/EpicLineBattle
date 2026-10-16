extends CanvasLayer

## Console de debug — autoload "DebugConsole".
## Disponible uniquement en build debug ET en partie (solo, survie, coop local).
## Désactivée en splitscreen 1v1 et dans le menu. Agit sur le premier joueur local.
## Ouvrir/fermer : touche ² (au-dessus de Tab) ou F1 ; Échap ferme.
## Le jeu est en pause tant que la console est ouverte.
## Syntaxe : "--" facultatif → "lvl+", "--lvl+5", "xp*5", "lvl=10", "ulti ulti_frenzy".

const HISTORY_MAX: int = 30
## Joueur sur lequel agit la console : le premier joueur local de ce PC.
var PLAYER_ID: int:
	get:
		return PlayerInput.primary_local_player()

var _panel: PanelContainer
var _log: RichTextLabel
var _line_edit: LineEdit
var _history: Array[String] = []
var _history_idx: int = -1
var _was_paused: bool = false
var _no_cooldown: bool = false
var _parser := RegEx.new()

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	# nom, opérateur (+ * = ou rien), argument libre
	_parser.compile("^([a-z_]+)\\s*([+*=]?)\\s*(.*)$")
	_build_ui()
	_panel.visible = false

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_right = 1.0
	_panel.offset_bottom = 260.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.04, 0.07, 0.93)
	style.border_color = Color(0.3, 0.8, 0.4, 0.8)
	style.border_width_bottom = 2
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var vbox := VBoxContainer.new()
	_panel.add_child(vbox)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 13)
	vbox.add_child(_log)

	_line_edit = LineEdit.new()
	_line_edit.placeholder_text = "Commande… (help pour la liste)"
	_line_edit.text_submitted.connect(_on_submitted)
	vbox.add_child(_line_edit)

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if key.physical_keycode == KEY_QUOTELEFT or key.physical_keycode == KEY_F1:
		get_viewport().set_input_as_handled()
		if _panel.visible:
			close()
		elif _is_available():
			open()
		return
	if not _panel.visible:
		return
	# Ctrl+V géré à la main : le paste natif du LineEdit ne passe pas toujours
	# (ex. jeu lancé dans la fenêtre embarquée de l'éditeur).
	if key.is_command_or_control_pressed() and (key.keycode == KEY_V or key.physical_keycode == KEY_V):
		var pasted := DisplayServer.clipboard_get().replace("\r", " ").replace("\n", " ")
		_line_edit.insert_text_at_caret(pasted)
		get_viewport().set_input_as_handled()
		return
	match key.physical_keycode:
		KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
		KEY_UP:
			_browse_history(1)
			get_viewport().set_input_as_handled()
		KEY_DOWN:
			_browse_history(-1)
			get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if _no_cooldown:
		var hero := _hero()
		if hero:
			hero.reset_cooldowns()

func _is_available() -> bool:
	if not OS.is_debug_build():
		return false
	# En partie (une ligne existe), sauf en 1v1 local : pas de triche en versus
	return get_tree().get_first_node_in_group("line_0") != null \
		and GameManager.config.mode not in ["splitscreen", "online"]

func open() -> void:
	_was_paused = get_tree().paused
	get_tree().paused = true
	_panel.visible = true
	_line_edit.grab_focus()
	if _log.get_parsed_text().is_empty():
		_print("[color=#7f7]Console de debug[/color] — tape [b]help[/b] pour la liste des commandes.")
	_print_modifiers()

func close() -> void:
	_panel.visible = false
	_line_edit.release_focus()
	get_tree().paused = _was_paused

# --- Saisie ---

func _on_submitted(text: String) -> void:
	var raw := text.strip_edges()
	_line_edit.clear()
	if raw.is_empty():
		return
	_history.push_front(raw)
	if _history.size() > HISTORY_MAX:
		_history.pop_back()
	_history_idx = -1
	_print("[color=gray]> %s[/color]" % raw)
	_execute(raw)

func _browse_history(step: int) -> void:
	if _history.is_empty():
		return
	_history_idx = clampi(_history_idx + step, -1, _history.size() - 1)
	_line_edit.text = "" if _history_idx == -1 else _history[_history_idx]
	_line_edit.caret_column = _line_edit.text.length()

func _execute(raw: String) -> void:
	var m := _parser.search(raw.trim_prefix("--").strip_edges().to_lower())
	if m == null:
		_error("Commande invalide.")
		return
	var cmd := m.get_string(1)
	var op := m.get_string(2)
	var arg := m.get_string(3).strip_edges()
	match cmd:
		"help": _cmd_help(arg)
		"clear": _log.clear()
		"lvl", "level": _cmd_level(op, arg)
		"xp": _cmd_xp(op, arg)
		"gold", "or": _cmd_gold(op, arg)
		"heal": _cmd_heal()
		"god": _cmd_god()
		"cd": _cmd_cd()
		"nocd": _cmd_nocd()
		"kill": _cmd_kill()
		"base": _cmd_base(arg)
		"spell": _cmd_spell(arg)
		"ulti": _cmd_ulti(arg)
		"rank": _cmd_rank(arg)
		"evo": _cmd_evo(arg)
		"spells": _cmd_spells()
		"teammate": _cmd_teammate()
		"vote": _cmd_vote(arg)
		"propose": _cmd_propose(arg)
		"incoming": _cmd_incoming(arg)
		"stock":
			GameManager.player(PLAYER_ID).refill_monster_stock()
			_ok("Stocks de monstres remplis.")
		"tier":
			var n := _parse_number(arg, NAN)
			if not is_nan(n):
				var ps := GameManager.player(PLAYER_ID)
				ps.monster_tier = clampi(int(n), 1, MonsterRoster.MAX_TIER)
				EventBus.monster_tier_changed.emit(PLAYER_ID, ps.monster_tier)
				_ok("Palier de monstres : T%d." % ps.monster_tier)
		_: _error("Commande inconnue : %s (tape help)" % cmd)

# --- Commandes ---

func _cmd_help(arg: String = "") -> void:
	if arg == "spell" or arg == "spells":
		_cmd_spells()
		return
	_print("[b]Progression[/b]")
	_print("  lvl+ / lvl+N     gagne 1 / N niveaux (déclenche les choix de level up)")
	_print("  lvl=N            monte jusqu'au niveau N")
	_print("  xp+N             ajoute N XP")
	_print("  xp*N             multiplie tout gain d'XP par N (xp*1 pour annuler)")
	_print("[b]Économie / base[/b]")
	_print("  gold+N / gold=N  ajoute / fixe l'or")
	_print("  gold*N           multiplie tout gain d'or par N (gold*1 pour annuler)")
	_print("  base / base+N    répare la base (full / N PV)")
	_print("[b]Combat[/b]")
	_print("  heal             soigne le héros")
	_print("  god              invulnérabilité on/off")
	_print("  kill             tue tous les ennemis de la lane (gains or/XP inclus)")
	_print("  cd               remet tous les cooldowns à zéro")
	_print("  nocd             plus aucun cooldown on/off")
	_print("[b]Spells[/b]")
	_print("  help spell       liste les spells (aussi : spells)")
	_print("  spell <id> [1-4] équipe un spell (slot libre ou slot donné)")
	_print("  ulti <id>        équipe un ulti")
	_print("  rank <1-4|r>     +1 rang au spell du slot (r = ulti)")
	_print("  evo <1-4> <a|b>  évolution du rang 5 (monte le sort au rang 5 si besoin)")
	_print("[b]Monstres envoyables[/b]  — Tab ouvre/ferme la roue, molette ou flèches = page")
	_print("  stock            remplit tous les stocks de monstres")
	_print("  tier=N           palier de monstres (1-3) sans payer")
	_print("[b]Améliorations de vagues (vote d'équipe)[/b]  — U pour ouvrir le panneau")
	_print("  teammate         ajoute/retire un coéquipier simulé (J2, 200 or)")
	_print("  vote o / vote n  J2 répond au vote en cours")
	_print("  propose <option> J2 propose une amélioration (swarm, brutes, siege, elite)")
	_print("  incoming <t2> [t3] force les vagues que TU reçois, ex. incoming brutes siege")
	_print("  incoming reset   vagues reçues remises en T1")
	_print("[b]Console[/b]  clear, ↑/↓ historique, Échap ou ² pour fermer")

func _cmd_level(op: String, arg: String) -> void:
	var ps := GameManager.player(PLAYER_ID)
	var target: int
	match op:
		"+", "":
			var n := _parse_number(arg, 1.0)
			if is_nan(n):
				return
			target = ps.hero_level + int(n)
		"=":
			var n := _parse_number(arg, NAN)
			if is_nan(n):
				return
			target = int(n)
		_:
			_error("Utilise lvl+N ou lvl=N.")
			return
	if target <= ps.hero_level:
		_error("Niveau cible (%d) ≤ niveau actuel (%d)." % [target, ps.hero_level])
		return
	# XP exacte jusqu'au niveau cible ; divisée par le multiplicateur de debug
	# pour ne pas sur-monter si xp*N est actif.
	var needed := ps.xp_required_for_level(ps.hero_level) - ps.hero_xp
	for lvl in range(ps.hero_level + 1, target):
		needed += ps.xp_required_for_level(lvl)
	ps.add_xp(needed / ps.debug_xp_multiplier + 0.01)
	_ok("Niveau %d. Les choix de level up s'afficheront à la fermeture de la console." % ps.hero_level)

func _cmd_xp(op: String, arg: String) -> void:
	var ps := GameManager.player(PLAYER_ID)
	match op:
		"+":
			var n := _parse_number(arg, NAN)
			if is_nan(n):
				return
			ps.add_xp(n / ps.debug_xp_multiplier)
			_ok("+%d XP (niveau %d)." % [int(n), ps.hero_level])
		"*":
			var n := _parse_number(arg, NAN)
			if is_nan(n) or n <= 0.0:
				_error("Multiplicateur invalide.")
				return
			ps.debug_xp_multiplier = n
			_ok("Gains d'XP ×%s." % _fmt(n))
		_:
			_ok("XP %.1f / %.1f (niveau %d, ×%s)." % [ps.hero_xp, ps.xp_required_for_level(ps.hero_level), ps.hero_level, _fmt(ps.debug_xp_multiplier)])

func _cmd_gold(op: String, arg: String) -> void:
	var ps := GameManager.player(PLAYER_ID)
	match op:
		"+", "=":
			var n := _parse_number(arg, NAN)
			if is_nan(n):
				return
			# Écriture directe : ne passe pas par Gold Rush / multiplicateurs
			ps.gold = maxi(0, (ps.gold if op == "+" else 0) + int(n))
			EventBus.gold_changed.emit(PLAYER_ID, ps.gold)
			_ok("Or : %d." % ps.gold)
		"*":
			var n := _parse_number(arg, NAN)
			if is_nan(n) or n <= 0.0:
				_error("Multiplicateur invalide.")
				return
			ps.debug_gold_multiplier = n
			_ok("Gains d'or ×%s." % _fmt(n))
		_:
			_ok("Or : %d (×%s)." % [ps.gold, _fmt(ps.debug_gold_multiplier)])

func _cmd_heal() -> void:
	var hero := _hero()
	if hero == null:
		return
	if hero.is_dead:
		_error("Le héros est mort (respawn en cours).")
		return
	hero._heal(hero.max_health)
	_ok("Héros soigné.")

func _cmd_god() -> void:
	var hero := _hero()
	if hero == null:
		return
	if hero.status_manager.has_status(&"invulnerable"):
		hero.status_manager.remove_status(&"invulnerable")
		_ok("God mode OFF.")
	else:
		hero.status_manager.apply_status(&"invulnerable", INF, 1.0, PLAYER_ID)
		_ok("God mode ON.")

func _cmd_cd() -> void:
	var hero := _hero()
	if hero:
		hero.reset_cooldowns()
		_ok("Cooldowns remis à zéro.")

func _cmd_nocd() -> void:
	_no_cooldown = not _no_cooldown
	_ok("Sans cooldown : %s." % ("ON" if _no_cooldown else "OFF"))

func _cmd_kill() -> void:
	var hero := _hero()
	if hero == null:
		return
	var targets: Array[Node2D] = hero.get_lane_hostiles()
	for body in targets:
		body.take_damage(1000000.0, PLAYER_ID)
	_ok("%d ennemi(s) tué(s)." % targets.size())

func _cmd_base(arg: String) -> void:
	var team := GameManager.team_of(PLAYER_ID)
	var n := _parse_number(arg, float(team.base_max_health))
	if is_nan(n):
		return
	team.heal_base(int(n))
	_ok("Base : %d / %d." % [team.base_health, team.base_max_health])

func _cmd_spell(arg: String) -> void:
	var parts := arg.split(" ", false)
	if parts.is_empty():
		_error("Usage : spell <id> [1-4] (spells pour la liste).")
		return
	var spell := SpellLibrary.get_by_id(StringName(parts[0]))
	if spell == null or spell.is_ulti:
		_error("Spell introuvable (ou c'est un ulti → commande ulti) : %s" % parts[0])
		return
	var sb := GameManager.player(PLAYER_ID).spell_book
	for equipped in sb.active_spells:
		if equipped != null and equipped.id == spell.id:
			_error("%s est déjà équipé." % spell.id)
			return
	var slot := -1
	if parts.size() > 1:
		slot = int(parts[1]) - 1
		if slot < 0 or slot >= SpellBook.ACTIVE_SLOT_COUNT:
			_error("Slot invalide (1-4).")
			return
	else:
		slot = sb.active_spells.find(null)
		if slot == -1:
			_error("Slots pleins : précise un slot, ex. spell %s 2" % spell.id)
			return
	sb.force_equip(slot, spell)
	_ok("%s équipé en slot %d." % [spell.name, slot + 1])

func _cmd_ulti(arg: String) -> void:
	var spell := SpellLibrary.get_by_id(StringName(arg))
	if spell == null or not spell.is_ulti:
		_error("Ulti introuvable : %s (spells pour la liste)." % arg)
		return
	GameManager.player(PLAYER_ID).spell_book.force_equip(SpellBook.ULTI_SLOT, spell)
	_ok("%s équipé en ulti (touche R)." % spell.name)

func _cmd_rank(arg: String) -> void:
	var slot := SpellBook.ULTI_SLOT if arg == "r" or arg == "5" else int(arg) - 1
	var sb := GameManager.player(PLAYER_ID).spell_book
	if slot < 0 or slot > SpellBook.ULTI_SLOT:
		_error("Usage : rank <1-4|r>.")
		return
	var spell := sb.get_spell_in_slot(slot)
	if spell == null:
		_error("Slot vide.")
		return
	spell.level += 1
	EventBus.spells_changed.emit(PLAYER_ID)
	_ok("%s → rang %d." % [spell.name, spell.level])

## Évolution du rang 5 (SpellEvolutions), sans passer par l'écran de choix.
func _cmd_evo(arg: String) -> void:
	var parts := arg.split(" ", false)
	var sb := GameManager.player(PLAYER_ID).spell_book
	var slot := int(parts[0]) - 1 if parts.size() == 2 else -1
	if slot < 0 or slot >= SpellBook.ACTIVE_SLOT_COUNT or not parts[1] in ["a", "b"]:
		_error("Usage : evo <1-4> <a|b>.")
		return
	var spell := sb.get_spell_in_slot(slot)
	var options := SpellEvolutions.options(spell.id) if spell else []
	if options.size() < 2:
		_error("Slot vide ou sort sans évolution.")
		return
	spell.level = maxi(spell.level, SpellEvolutions.RANK)
	spell.evolution = &""
	var evo: Dictionary = options[0 if parts[1] == "a" else 1]
	sb.apply_evolution(spell.id, evo["id"])
	_ok("%s → rang %d, évolution %s." % [spell.name, spell.level, evo["name"]])

## Liste dynamique : lue depuis SpellLibrary (tous les .tres de resources/spells/),
## donc un nouveau spell apparaît ici sans toucher à la console.
func _cmd_spells() -> void:
	var by_family: Dictionary = {}
	for spell: SpellData in SpellLibrary.spells:
		if not by_family.has(spell.family):
			by_family[spell.family] = []
		by_family[spell.family].append(spell)
	# Handlers des actifs/ultis côté héros, pour signaler ceux pas encore codés
	var hero := get_tree().get_first_node_in_group("hero_%d" % PLAYER_ID)
	var cast_handlers: Dictionary = hero.get("_cast_handlers") if hero else {}
	var families: Array = by_family.keys()
	families.sort()
	for family in families:
		_print("[b]%s[/b]" % family)
		var spells: Array = by_family[family]
		spells.sort_custom(func(a: SpellData, b: SpellData) -> bool:
			if a.is_ulti != b.is_ulti:
				return not a.is_ulti
			return String(a.id) < String(b.id)
		)
		for spell: SpellData in spells:
			var tag := "ulti" if spell.is_ulti else ("passif" if spell.is_passive else "actif")
			var line := "  %s  [color=gray]%s · %s[/color]" % [spell.id, spell.name, tag]
			if not spell.is_passive and hero and not cast_handlers.has(spell.id):
				line += "  [color=#f77](non codé)[/color]"
			_print(line)
	_print("[color=gray]Équiper : spell <id> [1-4]  ·  ulti <id>[/color]")

## Simule un 2v2 côté joueur : J2 (PlayerState 1, sans héros ni lane) rejoint
## l'équipe 0 → le vote devient nécessaire (2/2). Relancer pour annuler.
func _cmd_teammate() -> void:
	const MATE_ID := 1
	var mine := GameManager.team(0)
	var other := GameManager.team(1)
	if MATE_ID in mine.player_ids:
		mine.player_ids.erase(MATE_ID)
		if MATE_ID not in other.player_ids:
			other.player_ids.append(MATE_ID)
		_ok("Coéquipier simulé retiré.")
	else:
		other.player_ids.erase(MATE_ID)
		mine.player_ids.append(MATE_ID)
		var mate := GameManager.player(MATE_ID)
		mate.gold = maxi(mate.gold, 200)
		EventBus.gold_changed.emit(MATE_ID, mate.gold)
		_ok("J2 simulé ajouté à ton équipe (%d or). Votes : vote o / vote n." % mate.gold)
	EventBus.gold_changed.emit(PLAYER_ID, GameManager.player(PLAYER_ID).gold)

func _cmd_vote(arg: String) -> void:
	var team := GameManager.team_of(1)
	if not team.is_vote_active():
		_error("Aucun vote en cours dans l'équipe de J2.")
		return
	if arg != "o" and arg != "n":
		_error("Usage : vote o (valider) / vote n (refuser).")
		return
	team.cast_vote(1, arg == "o")
	_ok("J2 a voté %s." % ("OUI" if arg == "o" else "NON"))

func _cmd_propose(arg: String) -> void:
	var err := GameManager.team_of(1).propose_upgrade(1, StringName(arg))
	if err != "":
		_error(err)
	else:
		_ok("J2 propose %s : réponds dans la notification (O / N)." % WaveUpgrades.get_display_name(StringName(arg)))

## Force les améliorations des vagues que le joueur REÇOIT (équipe adverse, ou sa
## propre équipe sans adversaire : GameManager.wave_upgrade_source). Dès la vague suivante.
func _cmd_incoming(arg: String) -> void:
	var opp := GameManager.wave_upgrade_source(GameManager.team_of(PLAYER_ID).team_id)
	var choices: Array[StringName] = []
	if arg != "reset":
		var parts := arg.split(" ", false)
		if parts.is_empty() or parts.size() > 2:
			_error("Usage : incoming <swarm|brutes> [siege|elite]  ou  incoming reset")
			return
		for i in parts.size():
			var opt := StringName(parts[i])
			if opt not in WaveUpgrades.get_options(i + 2):
				_error("Option T%d invalide : %s (choix : %s)" % [i + 2, parts[i], WaveUpgrades.get_options(i + 2)])
				return
			choices.append(opt)
	opp.wave_choices = choices
	opp.wave_tier = 1 + choices.size()
	EventBus.wave_upgrade_purchased.emit(opp.team_id, opp.wave_tier, choices.back() if not choices.is_empty() else &"")
	_ok("Vagues reçues : %s (dès la prochaine vague)." % WaveUpgrades.describe(opp.wave_tier, choices))

# --- Utilitaires ---

func _hero() -> Node:
	var hero := get_tree().get_first_node_in_group("hero_%d" % PLAYER_ID)
	if hero == null and _panel.visible:
		_error("Aucun héros en jeu.")
	return hero

## Nombre depuis l'argument ; `default` si vide ; NAN (+ erreur) si invalide.
func _parse_number(arg: String, default: float) -> float:
	if arg.is_empty():
		if is_nan(default):
			_error("Valeur manquante.")
		return default
	if not arg.is_valid_float():
		_error("Nombre invalide : %s" % arg)
		return NAN
	return float(arg)

func _print_modifiers() -> void:
	var ps := GameManager.player(PLAYER_ID)
	var mods: Array[String] = []
	if ps.debug_xp_multiplier != 1.0:
		mods.append("XP ×%s" % _fmt(ps.debug_xp_multiplier))
	if ps.debug_gold_multiplier != 1.0:
		mods.append("or ×%s" % _fmt(ps.debug_gold_multiplier))
	if _no_cooldown:
		mods.append("sans cooldown")
	var hero := get_tree().get_first_node_in_group("hero_%d" % PLAYER_ID)
	if hero and hero.status_manager.has_status(&"invulnerable"):
		mods.append("god")
	if not mods.is_empty():
		_print("[color=#fc6]Actifs : %s[/color]" % ", ".join(mods))

func _fmt(n: float) -> String:
	return str(int(n)) if is_equal_approx(n, roundf(n)) else "%.2f" % n

func _print(text: String) -> void:
	_log.append_text(text + "\n")

func _ok(text: String) -> void:
	_print("[color=#7f7]%s[/color]" % text)

func _error(text: String) -> void:
	_print("[color=#f77]%s[/color]" % text)
