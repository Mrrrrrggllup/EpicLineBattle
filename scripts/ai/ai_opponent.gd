extends Node

## Ordinateur du mode Survie : il envoie des monstres dans la ligne du joueur ET choisit
## les améliorations de ces vagues (docs/MONSTERS.md §7). Ses achats d'améliorations
## vont dans la TeamState de l'équipe sans joueur (GameManager.wave_upgrade_source).

signal state_changed

# 20 → 50 avec la hausse des coûts d'envoi (Grunt 10 → 25) : ~2 monstres par tick
const AI_INCOME_BASE: int = 50
## Délai minimum (secondes de partie) avant chaque achat : pas de rush.
const WAVE_UPGRADE_MIN_TIME: Dictionary = {2: 240.0, 3: 540.0}
const MONSTER_TIER_MIN_TIME: Dictionary = {2: 300.0, 3: 600.0}
## Part du revenu mise de côté quand un achat est débloqué (le reste part en monstres).
const SAVING_RATIO: float = 0.6

var gold: int = 0
var savings: int = 0
var income_level: int = 0
var monster_tier: int = 1
var _elapsed: float = 0.0
var _target_lane: Node = null
var _team: TeamState = null
var _income_timer: Timer = null

func init(target_lane: Node) -> void:
	_target_lane = target_lane
	_team = GameManager.wave_upgrade_source(target_lane.team_id)
	_income_timer = Timer.new()
	_income_timer.wait_time = PlayerState.PASSIVE_INCOME_INTERVAL
	_income_timer.autostart = true
	_income_timer.timeout.connect(_on_income_tick)
	add_child(_income_timer)

func _process(delta: float) -> void:
	_elapsed += delta

func get_income_per_tick() -> int:
	return AI_INCOME_BASE + income_level

func get_wave_description() -> String:
	return WaveUpgrades.describe(_team.wave_tier, _team.wave_choices) if _team else "T1"

func _on_income_tick() -> void:
	var income := get_income_per_tick()
	var goal := _next_purchase_cost()
	if goal > 0:
		var saved := roundi(income * SAVING_RATIO)
		savings += saved
		income -= saved
	gold += income
	_try_purchase()
	_spend_all()
	state_changed.emit()

# --- Achats : améliorations de vagues puis paliers de monstres ---

## Coût du prochain achat débloqué par le temps (0 si aucun).
func _next_purchase_cost() -> int:
	var wave_tier := _team.get_next_upgrade_tier()
	if wave_tier > 0 and _elapsed >= WAVE_UPGRADE_MIN_TIME.get(wave_tier, INF):
		return WaveUpgrades.get_cost(wave_tier)
	var next_monster := monster_tier + 1
	if next_monster <= MonsterRoster.MAX_TIER and _elapsed >= MONSTER_TIER_MIN_TIME.get(next_monster, INF):
		return MonsterRoster.TIER_UNLOCK_COSTS.get(next_monster, 0)
	return 0

func _try_purchase() -> void:
	var wave_tier := _team.get_next_upgrade_tier()
	if wave_tier > 0 and _elapsed >= WAVE_UPGRADE_MIN_TIME.get(wave_tier, INF):
		var cost := WaveUpgrades.get_cost(wave_tier)
		if savings >= cost:
			savings -= cost
			var option: StringName = WaveUpgrades.get_options(wave_tier).pick_random()
			_team.wave_tier = wave_tier
			_team.wave_choices.append(option)
			_team.broadcast(&"wave_upgrade_purchased", [_team.team_id, wave_tier, option])
		return
	var next_monster := monster_tier + 1
	if next_monster <= MonsterRoster.MAX_TIER and _elapsed >= MONSTER_TIER_MIN_TIME.get(next_monster, INF):
		var cost: int = MonsterRoster.TIER_UNLOCK_COSTS.get(next_monster, 0)
		if savings >= cost:
			savings -= cost
			monster_tier = next_monster
			gold += savings  # le reste de l'épargne repart en monstres
			savings = 0

# --- Envois : monstres débloqués au hasard (pas de limite de stock pour l'IA) ---

func _spend_all() -> void:
	if not is_instance_valid(_target_lane):
		return
	var unlocked: Array[StringName] = []
	for id in MonsterRoster.IDS:
		if MonsterRoster.get_unlock_tier(id) <= monster_tier:
			unlocked.append(id)
	while true:
		var affordable: Array[StringName] = []
		for id in unlocked:
			if MonsterRoster.get_cost(id, monster_tier) <= gold:
				affordable.append(id)
		if affordable.is_empty():
			break
		var monster_id: StringName = affordable.pick_random()
		gold -= MonsterRoster.get_cost(monster_id, monster_tier)
		# Income : coût de base, comme pour les joueurs (MONSTERS.md §6)
		income_level += MonsterRoster.get_cost(monster_id, MonsterRoster.get_unlock_tier(monster_id)) / 10
		_target_lane.receive_monster(monster_id, monster_tier)
