class_name TeamState
extends Node

const BASE_MAX_HEALTH: int = 30
## Couleur de chaque équipe (pseudo des héros, drapeau du Nexus) : équipe 1 bleue, 2 rouge.
const TEAM_COLORS: Array[Color] = [Color(0.35, 0.65, 1.0), Color(1.0, 0.4, 0.35)]

static func color_of(team_id: int) -> Color:
	return TEAM_COLORS[team_id % TEAM_COLORS.size()]
# Cumul des passifs d'équipe : chaque copie supplémentaire vaut ×0.5 de la précédente.
const TEAM_STACK_DECAY: float = 0.5

var team_id: int = 0
var player_ids: Array[int] = []
# Vagues neutres de la ligne de l'équipe (une ligne par équipe, Phase 22)
var current_wave: int = 0
var base_health: int = BASE_MAX_HEALTH
var base_max_health: int = BASE_MAX_HEALTH
var is_eliminated: bool = false
# Ruée vers l'Or : multiplicateur temporaire des récompenses de kill (or + XP)
var _kill_reward_multiplier: float = 1.0
var _kill_reward_timer: Timer

# Améliorations des vagues achetées par CETTE équipe (elles renforcent les vagues
# neutres qui arrivent chez l'équipe ADVERSE). Cf. docs/MONSTERS.md §3-4.
const VOTE_DURATION: float = 15.0
var wave_tier: int = 1
var wave_choices: Array[StringName] = []  # option choisie à chaque tier, dans l'ordre
# Vote en cours : {} si aucun, sinon {tier, option, cost, proposer, votes: {pid: bool}}
var _vote: Dictionary = {}
var _vote_timer: Timer

func _ready() -> void:
	base_health = BASE_MAX_HEALTH
	base_max_health = BASE_MAX_HEALTH
	_kill_reward_timer = Timer.new()
	_kill_reward_timer.one_shot = true
	_kill_reward_timer.timeout.connect(func() -> void: _kill_reward_multiplier = 1.0)
	add_child(_kill_reward_timer)
	_vote_timer = Timer.new()
	_vote_timer.one_shot = true
	_vote_timer.timeout.connect(_resolve_vote)  # délai écoulé : non-réponse = refus
	add_child(_vote_timer)
	EventBus.spells_changed.connect(_on_spells_changed)

# --- Réseau (B3b) : l'hôte fait foi sur l'état de l'équipe ---

## Émet un signal EventBus ici et, chez l'hôte en ligne, chez tous les autres PC —
## après leur avoir envoyé l'état à jour (leurs écouteurs relisent la TeamState).
func _emit(signal_name: StringName, args: Array) -> void:
	EventBus.callv(&"emit_signal", [signal_name] + args)
	if Network.should_broadcast():
		_net_apply.rpc(_net_state())
		_net_event.rpc(signal_name, args)

## Pour les systèmes de l'hôte qui annoncent un événement de l'équipe (ex. compte
## à rebours des vagues, WaveSpawner).
func broadcast(signal_name: StringName, args: Array) -> void:
	_emit(signal_name, args)

## Hôte : état complet pour un joueur qui revient en cours de partie (B3c), suivi des
## événements qui rafraîchissent son HUD et l'UI des améliorations.
func send_full_state_to(peer_id: int) -> void:
	_net_apply.rpc_id(peer_id, _net_state())
	_net_event.rpc_id(peer_id, &"wave_started", [team_id, current_wave])
	_net_event.rpc_id(peer_id, &"base_health_changed", [team_id, base_health, base_max_health])
	_net_event.rpc_id(peer_id, &"wave_upgrade_purchased",
		[team_id, wave_tier, wave_choices.back() if not wave_choices.is_empty() else &""])

func _net_state() -> Dictionary:
	return {
		"wave": current_wave, "hp": base_health, "max_hp": base_max_health,
		"eliminated": is_eliminated, "tier": wave_tier, "choices": Array(wave_choices),
		"vote": _vote,
	}

@rpc("authority", "reliable")
func _net_apply(state: Dictionary) -> void:
	current_wave = state["wave"]
	base_health = state["hp"]
	base_max_health = state["max_hp"]
	is_eliminated = state["eliminated"]
	wave_tier = state["tier"]
	wave_choices.clear()
	for c in state["choices"]:
		wave_choices.append(StringName(c))
	_vote = state["vote"]

@rpc("authority", "reliable")
func _net_event(signal_name: StringName, args: Array) -> void:
	EventBus.callv(&"emit_signal", [signal_name] + args)

func start_next_wave() -> int:
	current_wave += 1
	_emit(&"wave_started", [team_id, current_wave])
	return current_wave

# --- Cagnotte & améliorations des vagues ---

func get_team_gold() -> int:
	var total := 0
	for pid in player_ids:
		total += GameManager.player(pid).gold
	return total

func get_next_upgrade_tier() -> int:
	return wave_tier + 1 if wave_tier < WaveUpgrades.MAX_TIER else 0

func is_vote_active() -> bool:
	return not _vote.is_empty()

func get_vote() -> Dictionary:
	return _vote

## Seuil de validation : majorité stricte → 1/1, 2/2, 2/3, 3/4.
func votes_required() -> int:
	return floori(player_ids.size() / 2.0) + 1

## Un joueur propose l'amélioration du prochain tier avec l'option choisie.
## Équipe d'un seul joueur : achat immédiat. Renvoie un message d'erreur, ou "" si OK.
func propose_upgrade(proposer_id: int, option: StringName) -> String:
	var tier := get_next_upgrade_tier()
	if tier == 0:
		return "Vagues déjà au niveau maximum."
	if option not in WaveUpgrades.get_options(tier):
		return "Option invalide."
	if is_vote_active():
		return "Un vote est déjà en cours."
	var cost := WaveUpgrades.get_cost(tier, player_ids.size())
	if get_team_gold() < cost:
		return "Or d'équipe insuffisant (%d / %d)." % [get_team_gold(), cost]
	if not Network.is_simulation_authority():
		# En ligne, hors hôte : vérifié sur la copie miroir, le vote se fait chez l'hôte
		_net_request_upgrade.rpc_id(1, proposer_id, option)
		return ""
	_vote = {"tier": tier, "option": option, "cost": cost, "proposer": proposer_id,
		"votes": {proposer_id: true}}
	if player_ids.size() == 1:
		_resolve_vote()
		return ""
	_emit(&"wave_upgrade_vote_started", [team_id, proposer_id, tier, option, cost, VOTE_DURATION])
	_emit(&"wave_upgrade_vote_cast", [team_id, proposer_id, true])
	_vote_timer.start(VOTE_DURATION)
	return ""

@rpc("any_peer", "reliable")
func _net_request_upgrade(proposer_id: int, option: StringName) -> void:
	if Network.is_simulation_authority() and Network.sender_controls(proposer_id):
		propose_upgrade(proposer_id, option)

func cast_vote(player_id: int, accepted: bool) -> void:
	if not is_vote_active() or player_id not in player_ids:
		return
	if not Network.is_simulation_authority():
		_net_request_vote.rpc_id(1, player_id, accepted)
		return
	var votes: Dictionary = _vote["votes"]
	if votes.has(player_id):
		return
	votes[player_id] = accepted
	_emit(&"wave_upgrade_vote_cast", [team_id, player_id, accepted])
	if votes.size() >= player_ids.size():
		_resolve_vote()

@rpc("any_peer", "reliable")
func _net_request_vote(player_id: int, accepted: bool) -> void:
	if Network.is_simulation_authority() and Network.sender_controls(player_id):
		cast_vote(player_id, accepted)

func _resolve_vote() -> void:
	if not is_vote_active():
		return
	_vote_timer.stop()
	var vote := _vote
	_vote = {}
	var yes := 0
	for accepted in (vote["votes"] as Dictionary).values():
		if accepted:
			yes += 1
	var label := "%s (T%d)" % [WaveUpgrades.get_display_name(vote["option"]), vote["tier"]]
	if yes < votes_required():
		_emit(&"wave_upgrade_vote_resolved", [team_id, false, "Amélioration refusée : %s" % label])
		return
	# Or revérifié à la validation (les joueurs ont pu dépenser pendant le vote)
	if not _charge_team(vote["cost"]):
		_emit(&"wave_upgrade_vote_resolved", [team_id, false, "Amélioration refusée : or insuffisant"])
		return
	wave_tier = vote["tier"]
	wave_choices.append(vote["option"])
	_emit(&"wave_upgrade_purchased", [team_id, wave_tier, vote["option"]])
	_emit(&"wave_upgrade_vote_resolved", [team_id, true, "Amélioration validée : %s" % label])

## Répartition équitable plafonnée (MONSTERS.md §4) : des plus pauvres aux plus
## riches, chacun paie min(son or, reste / joueurs restants). Le dernier (le plus
## riche) paie le reste, ce qui absorbe les arrondis.
func _charge_team(cost: int) -> bool:
	if get_team_gold() < cost:
		return false
	var payers: Array[PlayerState] = []
	for pid in player_ids:
		payers.append(GameManager.player(pid))
	payers.sort_custom(func(a: PlayerState, b: PlayerState) -> bool: return a.gold < b.gold)
	var remaining := cost
	for i in payers.size():
		var ps := payers[i]
		var share := remaining if i == payers.size() - 1 else floori(float(remaining) / (payers.size() - i))
		var paid := mini(ps.gold, share)
		ps.spend_gold(paid)
		remaining -= paid
	return remaining <= 0

## Maître Bâtisseur : PV max de la base = base + bonus cumulé de l'équipe (règle
## des 50%). Les PV max gagnés sont aussi ajoutés aux PV courants.
func _on_spells_changed(pid: int) -> void:
	if pid not in player_ids or not Network.is_simulation_authority():
		return
	var bonus := roundi(get_stacked_passive_value(&"fortify_master_builder", "base_health_bonus"))
	var new_max := BASE_MAX_HEALTH + bonus
	if new_max == base_max_health:
		return
	var gained := maxi(new_max - base_max_health, 0)
	base_max_health = new_max
	base_health = clampi(base_health + gained, 0, base_max_health)
	_emit(&"base_health_changed", [team_id, base_health, base_max_health])

## Relancer pendant l'effet remplace multiplicateur et durée (pas de cumul).
func boost_kill_rewards(multiplier: float, duration: float) -> void:
	_kill_reward_multiplier = multiplier
	_kill_reward_timer.start(duration)

func get_kill_reward_multiplier() -> float:
	return _kill_reward_multiplier

func damage_base(amount: int = 1) -> void:
	if is_eliminated:
		return
	base_health = max(0, base_health - amount)
	_emit(&"base_health_changed", [team_id, base_health, base_max_health])
	if base_health <= 0:
		is_eliminated = true
		_emit(&"base_destroyed", [team_id])

func heal_base(amount: int) -> void:
	if is_eliminated:
		return
	base_health = mini(base_health + amount, base_max_health)
	_emit(&"base_health_changed", [team_id, base_health, base_max_health])

## Toutes les copies équipées d'un passif d'équipe, tous joueurs de l'équipe confondus.
func get_team_passive_copies(spell_id: StringName) -> Array[SpellData]:
	var copies: Array[SpellData] = []
	for pid in player_ids:
		for spell in GameManager.player(pid).spell_book.active_spells:
			if spell != null and spell.id == spell_id:
				copies.append(spell)
	return copies

## Un joueur de l'équipe a-t-il choisi cette évolution pour ce sort ? (passifs d'équipe :
## l'évolution d'un joueur s'applique à toute l'équipe, SPELLBOOK.md « Évolutions »)
func has_team_evolution(spell_id: StringName, evo_id: StringName) -> bool:
	for pid in player_ids:
		if GameManager.player(pid).spell_book.has_evolution(spell_id, evo_id):
			return true
	return false

## Héros d'un joueur (pour le bonus de famille de son archétype), null s'il n'existe pas.
func _hero_of(pid: int) -> Node:
	return get_tree().get_first_node_in_group("hero_" + str(pid)) if is_inside_tree() else null

## Copie de plus haut rang (null si personne dans l'équipe ne l'a équipé).
func get_best_team_passive(spell_id: StringName) -> SpellData:
	var best: SpellData = null
	for spell in get_team_passive_copies(spell_id):
		if best == null or spell.level > best.level:
			best = spell
	return best

## Valeur cumulée d'une clé : copies triées de la plus forte à la plus faible,
## pondérées 1, 0.5, 0.25… (cf. SPELLBOOK.md "Passifs d'équipe — cumul"). Chaque copie
## prend le bonus de famille de l'archétype de celui qui l'a équipée (Moine).
func get_stacked_passive_value(spell_id: StringName, key: String) -> float:
	var values: Array[float] = []
	for pid in player_ids:
		for spell in GameManager.player(pid).spell_book.active_spells:
			if spell != null and spell.id == spell_id:
				values.append(SpellLibrary.get_value(spell, key, -1, _hero_of(pid)))
	values.sort()
	values.reverse()
	var total := 0.0
	var weight := 1.0
	for v in values:
		total += v * weight
		weight *= TEAM_STACK_DECAY
	return total

func reset() -> void:
	current_wave = 0
	base_max_health = BASE_MAX_HEALTH
	base_health = BASE_MAX_HEALTH
	is_eliminated = false
	_kill_reward_multiplier = 1.0
	_kill_reward_timer.stop()
	wave_tier = 1
	wave_choices.clear()
	_vote = {}
	_vote_timer.stop()
	_emit(&"base_health_changed", [team_id, base_health, base_max_health])
