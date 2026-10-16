extends Node

## Didacticiel — scénario : docs/TUTORIAL.md (source de vérité des textes et des étapes).
## Créé par Match en mode "tutorial" (2 lignes, héros adverse = joueur 1 non local,
## vagues pilotées ici). Déroulé séquentiel (coroutine _run) : bulles du guide (Frère
## Reuf), mise en valeur d'éléments de l'écran (cadre doré + flèche), attentes d'actions
## du joueur. Tourne en PROCESS_MODE_ALWAYS : il met lui-même le jeu en pause.

const PORTRAIT_SHEET: String = "res://assets/third_party/has_creature_pack/castle/monk/sprite_sheet_monk_0_16x16.png"
const GUIDE_NAME: String = "Frère Reuf"
const LAYER: int = 35  # au-dessus du jeu, du level up et de la sélection ; sous le menu Échap (40)
const DUMMY_ARCHETYPE: StringName = &"hero_tank"
const DUMMY_FRAGILE_HEALTH: float = 12.0
const MARKER_OFFSET := Vector2(-260.0, 0.0)  # repère de l'étape 4, devant le château
const LOW_HEALTH_TIP: float = 0.5
## Repère de l'étape 8 bis : DANS la zone de soin (carré de 110 px centré sur le château,
## base.tscn), côté ligne
const BASE_MARKER_OFFSET := Vector2(-40.0, 0.0)
## Monstres envoyés sur la ligne adverse : plus rapides pendant le didacticiel (on les
## regarde marcher jusqu'au château)
const SENT_SPEED_FACTOR: float = 2.5

## Icônes de touches (Kenney Input Prompts) : [clavier / souris, manette]
const KEYS: Dictionary = {
	"move": [["keyboard_z", "keyboard_q", "keyboard_s", "keyboard_d"], ["xbox_stick_l"]],
	"aim": [["mouse_move"], ["xbox_stick_r"]],
	"spell1": [["keyboard_1"], ["xbox_button_color_a"]],
	"wheel": [["keyboard_tab"], ["xbox_lt"]],
	"view": [["keyboard_space"], ["xbox_stick_r_press"]],
	"zoom": [["mouse_scroll_vertical"], ["xbox_dpad_vertical"]],
	"upgrade": [["keyboard_u"], ["xbox_button_view"]],
	"escape": [["keyboard_escape"], ["xbox_button_menu"]],
	"continue": [["keyboard_e"], ["xbox_button_color_a"]],
}

var _view: PlayerView
var _lines: Dictionary
# Non typés : on appelle des méthodes de leurs scripts (hero.gd, wave_spawner.gd)
var _hero = null
var _dummy = null
var _ps: PlayerState
var _own_spawner = null
var _done: bool = false

# Interface
var _layer: CanvasLayer
var _box: PanelContainer
var _text: RichTextLabel
var _hint: RichTextLabel
var _highlight: Control
var _skip_button: Button
var _waiting_continue: bool = false
var _continue_pressed: bool = false
var _tip_shown: bool = false
var _follow_sent: bool = false  # caméra de la ligne adverse sur le dernier monstre envoyé
var _hold_sent: bool = false  # monstres envoyés immobiles tant que le joueur ne regarde pas

# Événements guettés
var _spell_cast: bool = false
var _monster_sent: bool = false
var _enemy_base_hit: bool = false

func setup(view: PlayerView, lines: Dictionary) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view = view
	_lines = lines
	_hero = view.hero
	_ps = GameManager.player(view.player_id)
	_own_spawner = (lines[0] as Node).get_node("WaveSpawner")
	# Héros adverse : mannequin (Tank), retiré de la ligne jusqu'à l'étape 12
	_dummy = (lines[1] as TeamLine).get_hero(1)
	if _dummy:
		_dummy.archetype = HeroLibrary.get_by_id(DUMMY_ARCHETYPE)
		_dummy.get_parent().remove_child.call_deferred(_dummy)
	GameSettings.force_attack_feedback = true
	_hero.spell_cast.connect(func(_slot: int) -> void: _spell_cast = true)
	EventBus.monster_sent.connect(func(pid: int, _id: StringName) -> void:
		if pid == _view.player_id:
			_monster_sent = true
			_close_wheel.call_deferred())  # un envoi à la fois : la roue se referme
	EventBus.base_health_changed.connect(func(tid: int, current: int, max_health: int) -> void:
		if tid == 1 and current < max_health:
			_enemy_base_hit = true)
	EventBus.hero_health_changed.connect(_on_hero_health)
	_build_ui()
	_run.call_deferred()

func _exit_tree() -> void:
	GameSettings.force_attack_feedback = false

# --- Scénario (docs/TUTORIAL.md §3) ---

func _run() -> void:
	# Étape 1 — Choisir un héros
	await _say([
		"Bienvenue, recrue ! Je suis %s. Je vais t'apprendre à défendre ta ligne." % GUIDE_NAME,
		"Commence par choisir ton héros. Le [b]Tank[/b] encaisse et tient face aux vagues, le [b]Bruiser[/b] est polyvalent, le [b]Distance[/b] frappe fort mais reste fragile, le [b]Moine[/b] renforce son équipe et ses tours.",
		"Le bouton [b]?[/b] de chaque carte montre ses statistiques. Choisis celui qui te plaît !",
	], &"low")
	await _objective("Choisis ton héros.", func() -> bool: return _view.hero_select_screen == null, &"low")
	if _done: return
	# Étape 2 — Trois familles
	await _say([
		"Les sorts sont rangés en [b]familles[/b] : dégâts, défense, soin, soutien, tours.",
		"À chaque niveau, tu choisiras un sort parmi les familles que tu prends maintenant.",
		"Choisis-en [b]trois[/b]. Pas d'inquiétude : il n'y a pas de mauvais choix.",
	], &"low")
	await _objective("Choisis trois familles.", func() -> bool: return _view.draft_screen == null, &"low")
	if _done: return
	# Étape 3 — Découverte de l'écran (pause)
	await _wait(func() -> bool: return not get_tree().paused)  # fin de la mise en place
	# La caméra ne se met à jour qu'hors pause : on la place sur le héros avant de figer
	_view.call("_update_camera", true)
	for i in 3:
		await _frame()
	get_tree().paused = true
	await _say(["Voici ton écran de jeu. Je te le présente bloc par bloc."])
	await _say(["Ici, le numéro de la [b]vague[/b] et le temps avant la suivante. Dessous, l'état de tes améliorations."], &"bottom", _hud_rect("left"))
	await _say(["Les [b]points de vie des bases[/b] : la tienne et celle de l'adversaire. Si la tienne tombe à zéro, la partie est perdue."], &"bottom", _hud_rect("center"))
	await _say(["Ton [b]or[/b] et ton [b]revenu[/b], gagné toutes les 20 secondes. Dessous, tes familles de sorts."], &"bottom", _hud_rect("right"))
	await _say(["Tes [b]sorts[/b] et ta vie. Ils se remplissent au fil des niveaux."], &"top", _rect_of(_view.spell_bar.get("_bar")))
	await _say(["La [b]carte[/b] : ta ligne, et celle de l'adversaire juste à côté."], &"top", _rect_of(_view.minimap.get("draw_control")))
	get_tree().paused = false
	if _done: return
	# Étape 4 — Se déplacer
	var marker := _make_marker(_hero.global_position + MARKER_OFFSET)
	await _objective("Déplace-toi avec {move} jusqu'au repère.",
		func() -> bool: return _hero.global_position.distance_to(marker.global_position) < 45.0)
	marker.queue_free()
	if _done: return
	# Étape 5 — Le premier monstre
	_own_spawner.start_scripted_wave(1)
	await _objective("Un monstre sort du portail. Tu attaques [b]automatiquement[/b] ce qui est à ta portée : approche-toi !",
		_target_shown)  # flèche de cible affichée (portée réelle, héros à distance compris)
	if _done: return
	# Étape 6 — Portée et cible (pause)
	get_tree().paused = true
	await _say([
		"Ce [b]cercle[/b], c'est ta portée d'attaque. Tout monstre dedans peut être frappé.",
		"La [b]flèche[/b] montre ta cible : le monstre à portée qui a le moins de vie.",
	], &"top")
	get_tree().paused = false
	await _objective("Élimine le monstre !", _lane_clear)
	if _done: return
	# Étape 7 — Niveau 2 et premier sort
	_grant_level()
	await _wait(func() -> bool: return _view.level_up_screen.visible)
	await _say([
		"Bravo ! À chaque niveau, tu choisis un [b]nouveau sort[/b], ou tu en améliores un.",
		"Les cartes viennent de tes familles. Lis-les et prends celui qui te tente.",
	], &"low")
	await _objective("Choisis ton sort.", func() -> bool: return not _view.level_up_screen.visible, &"low")
	if _done: return
	# Étape 8 — Une petite vague (on y lance le sort : certains exigent une cible à
	# portée, impossible sur une ligne vide), niveau 3
	_spell_cast = false
	_own_spawner.start_scripted_wave(3)
	await _objective("Une vague arrive ! Lance ton nouveau sort avec {spell1}. Certains se posent au sol : vise avec {aim}.",
		func() -> bool: return _spell_cast or _lane_clear())
	await _objective("Élimine la vague !", _lane_clear)
	_grant_level()
	await _wait(func() -> bool: return _view.level_up_screen.visible)
	await _objective("Nouveau niveau : choisis un sort.", func() -> bool: return not _view.level_up_screen.visible, &"low")
	if _done: return
	# Étape 8 bis — Se soigner au château (toujours montrée : l'astuce à 50 % PV peut ne
	# jamais se déclencher)
	_tip_shown = true
	var hurt: bool = _hero.health < _hero.max_health - 0.01
	await _say([("Les monstres t'ont blessé. " if hurt else "")
		+ "Ton [b]château[/b] te soigne : près de lui, ta vie remonte toute seule."])
	var base_marker := _make_marker((_lines[0] as TeamLine).base.global_position + BASE_MARKER_OFFSET)
	await _objective("Retourne près de ton château.", func() -> bool: return _hero.near_base)
	base_marker.queue_free()
	await _say(["Pense-y quand tu es blessé : un aller-retour au château vaut mieux qu'une défaite !"])
	if _done: return
	# Étape 9 — Envoyer un monstre (pause)
	_give_gold(MonsterRoster.get_cost(&"grunt", _ps.monster_tier) * 2)
	get_tree().paused = true
	await _say(["Défendre, c'est bien. [b]Attaquer[/b], c'est mieux !"])
	get_tree().paused = false
	_only_grunt(true)  # 2 premiers envois : le Grunt seul (un autre monstre bloquerait la suite)
	_monster_sent = false
	_follow_sent = true
	_hold_sent = true  # le Grunt attend que le joueur regarde la ligne adverse
	# Roue refermée sans envoi (Échap, clic à côté) : on redemande de l'ouvrir
	while not _monster_sent:
		await _objective("Appuie sur {wheel} pour ouvrir la [b]roue d'envoi[/b].",
			func() -> bool: return _view.radial_wheel.visible or _monster_sent)
		await _objective("Choisis le [b]Grunt[/b] pour l'envoyer dans la ligne adverse.",
			func() -> bool: return _monster_sent or not _view.radial_wheel.visible, &"low")
	if _done: return
	# Étape 10 — La ligne adverse et le revenu
	await _objective("Appuie sur {view} pour regarder la [b]ligne adverse[/b].", _viewing_enemy)
	_hold_sent = false
	await _say([
		"Ton Grunt marche vers le château adverse : la caméra le suit.",
		"Astuce : {zoom} pour zoomer ou dézoomer, et voir toute la ligne d'un coup.",
	])
	await _say(["Chaque monstre envoyé augmente ton [b]revenu[/b] : tu gagneras plus d'or toutes les 20 secondes."],
		&"bottom", _hud_rect("right"))
	if _done: return
	# Étape 11 — Toucher la base adverse
	await _objective("Suis ton Grunt jusqu'au château…", func() -> bool: return _enemy_base_hit)
	await _say([
		"Touché ! Chaque monstre qui atteint un château lui retire [b]1 point de vie[/b].",
		"Une base à [b]zéro[/b] : la partie est perdue pour son équipe. Protège la tienne !",
	], &"bottom", _hud_rect("center"))
	await _objective("Appuie de nouveau sur {view} pour revenir sur ta ligne.", func() -> bool: return not _viewing_enemy())
	if _done: return
	# Étape 12 — Le héros adverse
	_spawn_dummy()
	_give_gold(MonsterRoster.get_cost(&"grunt", _ps.monster_tier))
	await _say(["Attention : un [b]héros adverse[/b] garde maintenant son château."])
	_monster_sent = false
	_hold_sent = true
	await _objective("Renvoie un monstre avec {wheel}.", func() -> bool: return _monster_sent)
	await _objective("Regarde ce qui se passe : appuie sur {view}.", _viewing_enemy)
	_hold_sent = false
	_only_grunt(false)
	await _objective("Ton Grunt affronte le héros adverse…", func() -> bool: return _enemy_units() == 0)
	if _done: return
	# Étape 13 — Les améliorations (pause)
	_give_gold(int(MonsterRoster.TIER_UNLOCK_COSTS[2]))
	get_tree().paused = true
	await _say(["Ton Grunt était trop faible. Je viens de te donner de l'or : [b]améliore tes monstres[/b] !"])
	get_tree().paused = false
	# Améliorations de vagues verrouillées : les acheter dépenserait l'or du palier T2
	var upgrade_ui: Node = _view.get("_wave_upgrade_ui")
	upgrade_ui.set("lock_wave_options", true)
	await _objective("Ouvre le panneau des améliorations avec {upgrade}.", _upgrade_panel_open)
	await _say([
		"En haut, les [b]vagues[/b] : avec ton équipe, tu rends plus dangereuses celles qui attaquent l'adversaire.",
		"En bas, ton [b]palier de monstres[/b] : il les renforce tous et en débloque de nouveaux.",
	], &"low", _rect_of(upgrade_ui.get("_panel")), _upgrade_step_left)
	var tier_button := _rect_of(upgrade_ui.get("_monster_button"))
	await _say(["Pour le moment, on va tester le passage au [b]palier 2[/b] de tes monstres."], &"low", tier_button,
		_upgrade_step_left)
	await _objective("Débloque le palier [b]T2[/b] !", func() -> bool:
		if _ps.monster_tier >= 2:
			return true  # l'achat a refermé le panneau : on ne le rouvre pas
		if not _upgrade_panel_open():
			upgrade_ui.call("toggle_panel")  # fermé par erreur avant l'achat : on le rouvre
		return false, &"low", tier_button)
	upgrade_ui.set("lock_wave_options", false)
	if _done: return
	# Étape 14 — La revanche (mannequin fragile et passif)
	if is_instance_valid(_dummy):
		_dummy.tutorial_passive = true
		_dummy.health = minf(_dummy.health, DUMMY_FRAGILE_HEALTH)
		_dummy.health_bar.set_ratio(_dummy.health / _dummy.max_health)
	_give_gold(MonsterRoster.get_cost(&"grunt", _ps.monster_tier))
	_monster_sent = false
	_hold_sent = true
	await _objective("Renvoie un monstre : il est bien plus fort maintenant ! ({wheel})", func() -> bool: return _monster_sent)
	await _objective("Appuie sur {view} pour regarder ta revanche.", _viewing_enemy)
	_hold_sent = false
	await _objective("Ton monstre renforcé attaque le héros adverse…",
		func() -> bool: return not is_instance_valid(_dummy) or _dummy.is_dead)
	# Annoncé dès la mort (sinon le joueur ne sait pas ce qu'il attend)
	await _say([
		"Le héros adverse est tombé ! Il [b]réapparaît[/b] à sa base après quelques secondes.",
		"Ce sera pareil pour toi : si ton héros meurt, il revient à ton château.",
	])
	if is_instance_valid(_dummy):
		_dummy.tutorial_passive = false
	if _done: return
	# Étape 15 — Fin
	await _say([
		"Dernier secret : au [b]niveau 10[/b], tu débloques un [b]sort ultime[/b], bien plus puissant.",
		"Tu connais l'essentiel ! Continue à jouer pour t'entraîner, ou fais {escape} pour revenir au menu.",
	])
	_finish()

# --- Fin et partie libre (docs/TUTORIAL.md §5) ---

## Didacticiel terminé (ou passé) : partie libre — vagues normales sur la ligne du joueur,
## héros adverse = garde passif qui monte de niveau avec le joueur ; rien n'est envoyé.
func _finish() -> void:
	if _done:
		return
	_done = true
	GameSettings.set_tutorial_done(true)
	GameSettings.force_attack_feedback = false
	_hide_bubble()
	_highlight.visible = false
	_skip_button.visible = false
	_follow_sent = false
	
	_hold_sent = false
	_only_grunt(false)
	_view.camera_focus = null
	_view.get("_wave_upgrade_ui").set("lock_wave_options", false)
	if _viewing_enemy():
		_view.toggle_view()  # la partie libre reprend sur sa propre ligne
	if get_tree().paused and not _view.level_up_screen.visible:
		get_tree().paused = false
	_spawn_dummy()
	if is_instance_valid(_dummy):
		_dummy.tutorial_passive = false
		_match_dummy_level()
	EventBus.hero_leveled_up.connect(func(pid: int, _lvl: int) -> void:
		if pid == _view.player_id:
			_match_dummy_level())
	_own_spawner.enable_auto_waves()

func _match_dummy_level() -> void:
	var dummy_ps := GameManager.player(1)
	while dummy_ps.hero_level < _ps.hero_level:
		dummy_ps.add_xp(dummy_ps.xp_required_for_level(dummy_ps.hero_level) - dummy_ps.hero_xp + 0.01)

func _spawn_dummy() -> void:
	if is_instance_valid(_dummy) and not _dummy.is_inside_tree():
		(_lines[1] as Node).add_child(_dummy)

## Suivi caméra : dès qu'un monstre envoyé par le joueur marche sur la ligne adverse.
func _process(_delta: float) -> void:
	if _done:
		return
	_pace_sent_units()
	if _follow_sent and not is_instance_valid(_view.camera_focus):
		_view.camera_focus = _newest_enemy_unit()

## Monstres envoyés : immobiles tant que le joueur ne regarde pas la ligne adverse
## (_hold_sent), puis SENT_SPEED_FACTOR fois plus rapides.
func _pace_sent_units() -> void:
	for unit in get_tree().get_nodes_in_group(&"player_units"):
		if not (_lines[1] as Node).is_ancestor_of(unit):
			continue
		if not unit.has_meta(&"tuto_speed"):
			unit.set_meta(&"tuto_speed", unit.speed * SENT_SPEED_FACTOR)
		var want: float = 0.0 if _hold_sent else unit.get_meta(&"tuto_speed")
		if unit.speed != want:
			unit.speed = want

## Envois limités au Grunt (les autres grisés dans la roue) et Grunt mis en valeur.
func _only_grunt(on: bool) -> void:
	_ps.send_only = &"grunt" if on else &""
	_view.radial_wheel.highlight_id = &"grunt" if on else &""

func _close_wheel() -> void:
	if _view.radial_wheel.visible:
		_view.radial_wheel.close()

func _target_shown() -> bool:
	var marker: Node2D = _hero.get("_target_marker")
	return is_instance_valid(marker) and marker.visible

func _newest_enemy_unit() -> Node2D:
	var units := get_tree().get_nodes_in_group(&"player_units")
	for i in range(units.size() - 1, -1, -1):
		var unit := units[i] as Node2D
		if unit and (_lines[1] as Node).is_ancestor_of(unit) and not unit.is_queued_for_deletion():
			return unit
	return null

# --- Aides du scénario ---

signal _halted  # jamais émis : une coroutine qui l'attend s'arrête là pour de bon

func _wait(cond: Callable) -> void:
	while not cond.call():
		await _frame()

## Image suivante. Didacticiel passé ou quitté (nœud hors de l'arbre) : le scénario
## s'arrête définitivement ici, au lieu de reprendre sur un arbre absent.
func _frame() -> void:
	if not _done and is_inside_tree():
		await get_tree().process_frame
	if _done or not is_inside_tree():
		await _halted

## Bulles à faire défiler (clic, E / Entrée, A). `where` : "bottom" / "top" / "low"
## (tout en bas, par-dessus la barre de sorts : pour les écrans de choix) ;
## `focus` : rectangle (écran) mis en valeur pendant ces bulles ; `until` : si elle
## devient vraie (ex. l'élément mis en valeur a disparu), les bulles restantes et la
## mise en valeur sont retirées sans attendre « continuer ».
func _say(lines: Array, where: StringName = &"bottom", focus: Rect2 = Rect2(),
		until: Callable = Callable()) -> void:
	if _done:
		await _halted
	var interrupted := func() -> bool: return until.is_valid() and until.call()
	_show_focus(focus)
	for line: String in lines:
		if interrupted.call():
			break
		_show_bubble(line, true, where)
		_continue_pressed = false
		_waiting_continue = true
		await _wait(func() -> bool: return _continue_pressed or interrupted.call())
		_waiting_continue = false
	_hide_bubble()
	_show_focus(Rect2())

## Objectif affiché tant que `cond` n'est pas remplie (pas de bouton « continuer »).
func _objective(text: String, cond: Callable, where: StringName = &"bottom", focus: Rect2 = Rect2()) -> void:
	if _done:
		await _halted
	if cond.call():
		return
	_show_bubble(text, false, where)
	_show_focus(focus)
	await _wait(cond)
	_hide_bubble()
	_show_focus(Rect2())

## Ligne du joueur vide de monstres (après qu'ils sont tous sortis du portail).
func _lane_clear() -> bool:
	return _own_spawner.enemies_to_spawn <= 0 and _hero.get_lane_hostiles().is_empty()

func _enemy_units() -> int:
	var n := 0
	for unit in get_tree().get_nodes_in_group(&"player_units"):
		if (_lines[1] as Node).is_ancestor_of(unit):
			n += 1
	return n

func _viewing_enemy() -> bool:
	return bool(_view.get("_viewing_enemy"))

## Étape 13 : panneau refermé (achat fait sans valider la bulle, ou fermé à la main) —
## la mise en valeur du panneau n'a plus d'objet.
func _upgrade_step_left() -> bool:
	return _ps.monster_tier >= 2 or not _upgrade_panel_open()

func _upgrade_panel_open() -> bool:
	var ui: Node = _view.get("_wave_upgrade_ui")
	return ui != null and (ui.get("_panel") as Control).visible

func _grant_level() -> void:
	_ps.add_xp(_ps.xp_required_for_level(_ps.hero_level) - _ps.hero_xp + 0.01)

func _give_gold(amount: int) -> void:
	var missing := amount - _ps.gold
	if missing > 0:
		_ps.add_gold(missing)

func _hud_rect(block: String) -> Rect2:
	return _view.hud.call("get_block_rect", block)

func _rect_of(control: Variant) -> Rect2:
	return (control as Control).get_global_rect() if control is Control else Rect2()

## Astuce contextuelle (§4) : première fois sous 50 % de PV → se soigner à la base.
func _on_hero_health(pid: int, current: float, max_health: float) -> void:
	if not is_inside_tree() or _tip_shown or pid != _view.player_id or max_health <= 0.0 or current / max_health >= LOW_HEALTH_TIP:
		return
	_tip_shown = true
	_show_tip("Tu es blessé ! Retourne près de ton château : tu y récupères de la vie.")

# --- Interface : bulle du guide, mise en valeur, passer ---

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = LAYER
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuTheme.apply(root)
	_layer.add_child(root)
	_highlight = HIGHLIGHT.new()
	_highlight.set_anchors_preset(Control.PRESET_FULL_RECT)
	_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight.visible = false
	root.add_child(_highlight)

	_box = PanelContainer.new()
	_box.theme_type_variation = &"WoodPanel"
	_box.custom_minimum_size = Vector2(700.0, 0.0)
	_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.gui_input.connect(func(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _waiting_continue:
			_continue_pressed = true)
	_box.visible = false
	root.add_child(_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(row)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", MenuTheme.box("frame_blue.png", 18.0, 18.0, 4.0))
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(frame)
	var portrait: TextureRect = preload("res://scripts/ui/animated_icon.gd").from_sheet(PORTRAIT_SHEET, 80.0)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(portrait)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var name_label := Label.new()
	name_label.text = GUIDE_NAME
	name_label.add_theme_font_override("font", MenuTheme.title_font())
	name_label.add_theme_font_size_override("font_size", 24)
	name_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.3))
	name_label.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.04))
	name_label.add_theme_constant_override("outline_size", 4)
	col.add_child(name_label)
	_text = _rich(17)
	col.add_child(_text)
	_hint = _rich(13)
	_hint.add_theme_color_override("default_color", Color(0.85, 0.78, 0.65))
	col.add_child(_hint)

	_skip_button = Button.new()
	_skip_button.text = "Passer le didacticiel"
	_skip_button.custom_minimum_size = Vector2(230.0, 40.0)
	_skip_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_skip_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip_button.offset_left = 10.0
	_skip_button.offset_bottom = -10.0
	_skip_button.focus_mode = Control.FOCUS_NONE
	_skip_button.pressed.connect(_finish)
	root.add_child(_skip_button)

func _rich(size: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", MenuTheme.TEXT_LIGHT)
	r.add_theme_font_override("bold_font", MenuTheme.regular_font())
	r.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.03))
	r.add_theme_constant_override("outline_size", 3)
	return r

func _show_bubble(text: String, needs_continue: bool, where: StringName) -> void:
	_text.text = _with_keys(text)
	_hint.text = _with_keys("{continue} ou clic : continuer") if needs_continue else "[i]À toi de jouer…[/i]"
	_box.visible = true
	# Une bulle d'objectif laisse passer les clics (cartes, boutons dessous)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP if needs_continue else Control.MOUSE_FILTER_IGNORE
	if where == &"top":
		_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_box.grow_vertical = Control.GROW_DIRECTION_END
		_box.offset_top = 110.0
		_box.offset_bottom = 110.0
	else:
		_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
		var margin := 8.0 if where == &"low" else 150.0
		_box.offset_top = -margin
		_box.offset_bottom = -margin

func _hide_bubble() -> void:
	_box.visible = false

## Astuce non bloquante : bulle 5 s, sans pause ni « continuer ».
func _show_tip(text: String) -> void:
	if _box.visible:
		return  # une bulle est déjà affichée : on ne la recouvre pas
	_show_bubble(text, false, &"bottom")
	_hint.text = "[i]Astuce[/i]"
	# Méthode connectée (pas d'await) : déconnectée d'office si le didacticiel disparaît
	get_tree().create_timer(5.0, true).timeout.connect(_end_tip)

func _end_tip() -> void:
	if _hint.text == "[i]Astuce[/i]":
		_hide_bubble()

func _show_focus(rect: Rect2) -> void:
	_highlight.visible = rect.has_area()
	_highlight.set("target", rect)

## {clé} → icône(s) de touche selon le périphérique du joueur.
func _with_keys(text: String) -> String:
	var pad := PlayerInput.uses_gamepad(_view.player_id)
	var dir := MenuWidgets.PROMPTS_PAD if pad else MenuWidgets.PROMPTS_KBM
	for key: String in KEYS:
		var token := "{%s}" % key
		if not text.contains(token):
			continue
		var imgs := ""
		for glyph: String in KEYS[key][1 if pad else 0]:
			var path := dir + glyph + ".png"
			if ResourceLoader.exists(path):
				imgs += "[img=28x28]%s[/img]" % path
		text = text.replace(token, imgs)
	return text

func _input(event: InputEvent) -> void:
	if not _waiting_continue:
		return
	var go := false
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		go = k == KEY_E or k == KEY_ENTER or k == KEY_KP_ENTER
	elif event is InputEventJoypadButton and event.pressed:
		go = (event as InputEventJoypadButton).button_index == JOY_BUTTON_A
	if go:
		_continue_pressed = true
		get_viewport().set_input_as_handled()

## Repère au sol (étape 4) : cercle doré pulsant + flèche qui rebondit.
func _make_marker(pos: Vector2) -> Node2D:
	var m: Node2D = MARKER.new()
	(_lines[0] as Node).add_child(m)
	m.global_position = pos
	return m

const HIGHLIGHT: GDScript = preload("res://scripts/tutorial/tutorial_highlight.gd")
const MARKER: GDScript = preload("res://scripts/tutorial/tutorial_marker.gd")
