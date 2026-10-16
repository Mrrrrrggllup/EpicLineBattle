class_name PlayerState
extends Node

const PASSIVE_INCOME_BASE: int = 8
const PASSIVE_INCOME_INTERVAL: float = 20.0
const BASE_XP: float = 20.0
const XP_LEVEL_EXPONENT: float = 1.5

var player_id: int = 0
var gold: int = 0
var income_level: int = 0
var hero_level: int = 1
var hero_xp: float = 0.0
var spell_book: SpellBook
var stats: MatchStats
var _gold_remainder: float = 0.0
# Multiplicateurs de test, réglés par la console de debug (xp*N / gold*N).
var debug_xp_multiplier: float = 1.0
var debug_gold_multiplier: float = 1.0
# Roster envoyable (docs/MONSTERS.md §5) : palier global du joueur + stock par monstre
var monster_tier: int = 1
var monster_stock: Dictionary = {}    # id → unités disponibles
## Didacticiel : seul ce monstre peut être envoyé (vide = tous). Local, non synchronisé.
var send_only: StringName = &""
var _stock_progress: Dictionary = {}  # id → secondes accumulées vers la prochaine unité
# Réseau (B3b) : l'hôte fait foi sur tout l'état du joueur et l'envoie aux autres PC
# (copies "miroir" lues par l'UI). Envoi périodique, seulement si l'état a changé.
const NET_SYNC_INTERVAL: float = 0.1
var _net_accum: float = 0.0
var _net_last: Dictionary = {}

func _ready() -> void:
	stats = MatchStats.new()
	spell_book = SpellBook.new()
	spell_book.player_id = player_id
	spell_book.name = "SpellBook"
	add_child(spell_book)
	EventBus.spells_changed.connect(_on_spells_changed)
	refill_monster_stock()

	# Income passif : +get_income_per_tick() toutes les PASSIVE_INCOME_INTERVAL secondes
	var income_timer := Timer.new()
	income_timer.wait_time = PASSIVE_INCOME_INTERVAL
	income_timer.autostart = true
	income_timer.timeout.connect(_on_passive_income)
	add_child(income_timer)

func _process(delta: float) -> void:
	if not Network.is_simulation_authority():
		return  # copie miroir : tout arrive de l'hôte (_net_apply)
	if Network.is_online():
		_net_accum += delta
		if _net_accum >= NET_SYNC_INTERVAL:
			_net_accum = 0.0
			_net_push_state()
	# Recharge du stock : +1 unité toutes les `regen` secondes tant qu'il n'est pas plein
	for id in monster_stock:
		var max_stock := MonsterRoster.get_max_stock(id)
		if monster_stock[id] >= max_stock:
			_stock_progress[id] = 0.0
			continue
		_stock_progress[id] += delta
		var regen := MonsterRoster.get_regen_time(id)
		if _stock_progress[id] >= regen:
			_stock_progress[id] -= regen
			monster_stock[id] += 1

func refill_monster_stock() -> void:
	for id in MonsterRoster.IDS:
		monster_stock[id] = MonsterRoster.get_max_stock(id)
		_stock_progress[id] = 0.0

## Ratio de recharge de la prochaine unité (0..1), pour l'UI.
func get_stock_progress(id: StringName) -> float:
	return clampf(_stock_progress.get(id, 0.0) / MonsterRoster.get_regen_time(id), 0.0, 1.0)

func is_monster_unlocked(id: StringName) -> bool:
	return MonsterRoster.get_unlock_tier(id) <= monster_tier

func can_send_monster(id: StringName) -> bool:
	if send_only != &"" and id != send_only:
		return false
	return is_monster_unlocked(id) and monster_stock.get(id, 0) > 0 \
		and gold >= MonsterRoster.get_cost(id, monster_tier)

## Achète le palier suivant de l'arbre de monstres (or personnel).
## Renvoie un message d'erreur, ou "" si OK. En ligne, hors hôte : vérifié sur la
## copie miroir puis demandé à l'hôte (le nouveau palier revient par _net_apply).
func unlock_next_monster_tier() -> String:
	if monster_tier >= MonsterRoster.MAX_TIER:
		return "Arbre de monstres déjà au palier maximum."
	var next := monster_tier + 1
	var cost: int = MonsterRoster.TIER_UNLOCK_COSTS.get(next, 0)
	if not Network.is_simulation_authority():
		if gold < cost:
			return "Or insuffisant (%d / %d)." % [gold, cost]
		_net_request_tier.rpc_id(1)
		return ""
	if not spend_gold(cost):
		return "Or insuffisant (%d / %d)." % [gold, cost]
	monster_tier = next
	EventBus.monster_tier_changed.emit(player_id, monster_tier)
	return ""

@rpc("any_peer", "reliable")
func _net_request_tier() -> void:
	if Network.is_simulation_authority() and Network.sender_controls(player_id):
		unlock_next_monster_tier()

## Envoie jusqu'à `count` fois ce monstre dans la ligne adverse (s'arrête dès que l'or
## ou le stock manque). Renvoie le nombre d'envois réussis — 0 hors hôte, où l'envoi
## est demandé à l'hôte (or et stock reviennent par _net_apply).
func send_monsters(monster_id: StringName, count: int = 1) -> int:
	if not Network.is_simulation_authority():
		_net_request_send.rpc_id(1, monster_id, count)
		return 0
	var sent := 0
	for i in count:
		if not consume_monster_send(monster_id):
			break
		_spawn_in_target_line(monster_id)
		sent += 1
		EventBus.monster_sent.emit(player_id, monster_id)
	return sent

@rpc("any_peer", "reliable")
func _net_request_send(monster_id: StringName, count: int) -> void:
	if Network.is_simulation_authority() and Network.sender_controls(player_id):
		send_monsters(monster_id, count)

## Toujours vers la ligne de l'équipe ADVERSE (une ligne par équipe, Phase 22).
## Sans ligne adverse (solo, coop) : dans sa propre ligne, pour tester.
func _spawn_in_target_line(monster_id: StringName) -> void:
	var my_team := GameManager.team_of(player_id).team_id
	var target: Node = null
	var opponent := GameManager.opponent_team_of(player_id)
	if opponent:
		target = get_tree().get_first_node_in_group("line_%d" % opponent.team_id)
	if target == null:
		target = get_tree().get_first_node_in_group("line_%d" % my_team)
	if target:
		target.receive_monster(monster_id, monster_tier, my_team, player_id)

## Paie un envoi : or, +income, stock −1, stats. false si impossible.
## L'income suit le coût de BASE du monstre (palier de déblocage), pas le coût majoré
## des paliers supérieurs : sinon l'income s'emballait en fin de partie (MONSTERS.md §6).
func consume_monster_send(id: StringName) -> bool:
	if not can_send_monster(id):
		return false
	var cost := MonsterRoster.get_cost(id, monster_tier)
	spend_gold(cost)
	add_income(MonsterRoster.get_cost(id, MonsterRoster.get_unlock_tier(id)))
	monster_stock[id] -= 1
	stats.record_unit_sent()
	return true

## Or gagné (kills, income) — applique le bonus Gold Rush de l'équipe.
## Les fractions sont conservées dans _gold_remainder pour ne rien perdre à l'arrondi.
func add_gold(amount: int) -> void:
	var boosted := amount * get_gold_multiplier() * debug_gold_multiplier + _gold_remainder
	var whole := floori(boosted)
	_gold_remainder = boosted - whole
	gold += whole
	stats.record_gold(whole)
	EventBus.gold_changed.emit(player_id, gold)

## 1 + bonus Gold Rush de l'équipe : cumul des copies, plafonné (SPELLBOOK.md).
func get_gold_multiplier() -> float:
	var team := GameManager.team_of(player_id)
	if team == null:
		return 1.0
	var best := team.get_best_team_passive(&"assist_gold_rush")
	if best == null:
		return 1.0
	var bonus := team.get_stacked_passive_value(&"assist_gold_rush", "gold_bonus_percent")
	return 1.0 + minf(bonus, SpellLibrary.get_value(best, "gold_bonus_cap"))

func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	EventBus.gold_changed.emit(player_id, gold)
	return true

func add_xp(amount: float) -> void:
	hero_xp += amount * debug_xp_multiplier
	var required := xp_required_for_level(hero_level)
	while hero_xp >= required:
		hero_xp -= required
		hero_level += 1
		EventBus.hero_leveled_up.emit(player_id, hero_level)
		required = xp_required_for_level(hero_level)
	EventBus.hero_xp_changed.emit(player_id, hero_xp, required, hero_level)

func xp_required_for_level(level: int) -> float:
	return BASE_XP * pow(level, XP_LEVEL_EXPONENT)

func reset() -> void:
	gold = 0
	income_level = 0
	_gold_remainder = 0.0
	monster_tier = 1
	refill_monster_stock()
	hero_level = 1
	hero_xp = 0.0
	stats = MatchStats.new()
	spell_book.reset()
	_net_last = {}  # 1er état de la partie suivante envoyé à coup sûr
	_net_accum = 0.0

func add_income(cost: int) -> void:
	income_level += cost / 10
	EventBus.income_changed.emit(player_id, get_effective_income_per_tick())

func get_income_per_tick() -> int:
	return PASSIVE_INCOME_BASE + income_level

## Income affiché au joueur, bonus Gold Rush inclus.
func get_effective_income_per_tick() -> int:
	return roundi(get_income_per_tick() * get_gold_multiplier())

# Un coéquipier qui équipe/rank up Gold Rush change notre income affiché.
func _on_spells_changed(changed_pid: int) -> void:
	var team := GameManager.team_of(player_id)
	if team and changed_pid in team.player_ids:
		EventBus.income_changed.emit(player_id, get_effective_income_per_tick())

func _on_passive_income() -> void:
	if Network.is_simulation_authority():  # en ligne : l'or vient de l'hôte
		add_gold(get_income_per_tick() + _interest())

## Intérêts (Ruée vers l'Or, rang 5, toute l'équipe) : part de l'or possédé, plafonnée.
func _interest() -> int:
	var team := GameManager.team_of(player_id)
	if team == null or not team.has_team_evolution(&"assist_gold_rush", &"gold_interest"):
		return 0
	return mini(floori(gold * SpellEvolutions.def_param(&"gold_interest", "rate")),
		int(SpellEvolutions.def_param(&"gold_interest", "cap")))

# --- Réseau : état du joueur (hôte → autres PC) ---

## Ne sont synchronisés que les joueurs de la partie.
func _in_match() -> bool:
	for t in GameManager.config.teams:
		if player_id in t:
			return true
	return false

## Chez l'hôte : envoie l'état s'il a changé depuis le dernier envoi. Copies des
## dictionnaires (comparaison avec l'envoi précédent) ; recharges du stock arrondies
## (pas d'envoi à chaque image pour elles).
func _net_push_state() -> void:
	if not _in_match():
		return
	var state := _net_state()
	if state == _net_last:
		return
	_net_last = state
	_net_apply.rpc(state, false)

## Hôte : état complet pour un joueur qui revient en cours de partie (B3c).
func send_full_state_to(peer_id: int) -> void:
	if _in_match():
		_net_apply.rpc_id(peer_id, _net_state(), true)

func _net_state() -> Dictionary:
	var progress := {}
	for id in _stock_progress:
		progress[id] = snappedf(_stock_progress[id], 0.25)
	return {
		"gold": gold, "income": income_level, "level": hero_level,
		"xp": snappedf(hero_xp, 0.01), "tier": monster_tier,
		"stock": monster_stock.duplicate(), "progress": progress,
		"spells": spell_book.net_export(),
		"stats": stats.to_dict(),
	}

## Hors hôte : copie l'état de l'hôte et émet les signaux de ce qui a changé (HUD,
## SpellBar, écran de level up, UI des améliorations…). full = état complet envoyé à
## un joueur qui revient : niveaux repris tels quels, sans rouvrir de choix de sort.
@rpc("authority", "reliable")
func _net_apply(state: Dictionary, full: bool) -> void:
	if gold != state["gold"]:
		gold = state["gold"]
		EventBus.gold_changed.emit(player_id, gold)
	var income_changed: bool = full or income_level != state["income"]
	income_level = state["income"]
	var old_level := hero_level
	var old_xp := hero_xp
	hero_level = state["level"]
	hero_xp = state["xp"]
	# Un signal par niveau gagné : chacun ouvre son choix de sort chez le propriétaire
	if not full:
		for lvl in range(old_level + 1, hero_level + 1):
			EventBus.hero_leveled_up.emit(player_id, lvl)
	if hero_level != old_level or not is_equal_approx(hero_xp, old_xp):
		EventBus.hero_xp_changed.emit(player_id, hero_xp, xp_required_for_level(hero_level), hero_level)
	if full or monster_tier != state["tier"]:
		monster_tier = state["tier"]
		EventBus.monster_tier_changed.emit(player_id, monster_tier)
	# Clés remises en StringName (les ids du roster sont des StringName)
	monster_stock = {}
	for id in state["stock"]:
		monster_stock[StringName(id)] = state["stock"][id]
	_stock_progress = {}
	for id in state["progress"]:
		_stock_progress[StringName(id)] = state["progress"][id]
	stats.from_dict(state["stats"])
	spell_book.net_import(state["spells"])
	if income_changed:
		EventBus.income_changed.emit(player_id, get_effective_income_per_tick())
