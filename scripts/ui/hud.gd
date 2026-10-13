extends CanvasLayer

const FAMILY_COLORS: Dictionary = {
	&"DPS": Color(0.85, 0.2, 0.2),
	&"Tank": Color(0.2, 0.4, 0.85),
	&"Heal": Color(0.2, 0.75, 0.35),
	&"Assist": Color(0.85, 0.75, 0.2),
	&"Fortify": Color(0.5, 0.5, 0.55),
}

var player_id: int = 0
var _income_per_tick: int = 0
var _own_base_text: String = ""
var _enemy_base_text: String = ""

@onready var wave_label: Label = $WaveLabel
@onready var wave_timer_label: Label = $WaveTimerLabel
@onready var base_health_label: Label = $BaseHealthLabel
@onready var gold_label: Label = $GoldLabel
@onready var hero_level_label: Label = $HeroLevelLabel
@onready var family_chips: Array[ColorRect] = [
	$FamiliesContainer/Chip1,
	$FamiliesContainer/Chip2,
	$FamiliesContainer/Chip3,
]

func _ready() -> void:
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.base_health_changed.connect(_on_base_health_changed)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.income_changed.connect(_on_income_changed)
	EventBus.hero_leveled_up.connect(_on_hero_leveled_up)
	# Niveau aussi suivi par l'XP (reprise d'une partie en ligne : pas de level up rejoué)
	EventBus.hero_xp_changed.connect(func(pid: int, _xp: float, _req: float, level: int) -> void:
		_on_hero_leveled_up(pid, level))
	EventBus.families_chosen.connect(_on_families_chosen)
	EventBus.wave_countdown.connect(_on_wave_countdown)
	var ps := GameManager.player(player_id)
	var ts := GameManager.team_of(player_id)
	_income_per_tick = ps.get_effective_income_per_tick()
	_on_wave_started(ts.team_id, ts.current_wave)
	_on_base_health_changed(ts.team_id, ts.base_health, ts.base_max_health)
	var opp := GameManager.opponent_team_of(player_id)
	if opp and not opp.player_ids.is_empty():
		_on_base_health_changed(opp.team_id, opp.base_health, opp.base_max_health)
	_on_gold_changed(player_id, ps.gold)
	_on_hero_leveled_up(player_id, ps.hero_level)

## Vagues : par équipe (une ligne par équipe, Phase 22)
func _on_wave_started(tid: int, wave_number: int) -> void:
	if tid != GameManager.team_of(player_id).team_id:
		return
	wave_label.text = "Wave %d" % wave_number
	wave_timer_label.text = ""

func _on_wave_countdown(tid: int, seconds_left: float) -> void:
	if tid != GameManager.team_of(player_id).team_id:
		return
	if seconds_left > 0.0:
		wave_timer_label.text = "Prochaine vague : %ds" % [int(ceil(seconds_left))]
	else:
		wave_timer_label.text = ""

## Notre base + la base adverse (retour du test n°1 : savoir s'il faut pousser).
func _on_base_health_changed(tid: int, current_health: int, max_health: int) -> void:
	var mine := GameManager.team_of(player_id)
	var opp := GameManager.opponent_team_of(player_id)
	if tid == mine.team_id:
		_own_base_text = "Base : %d / %d" % [current_health, max_health]
	elif opp and tid == opp.team_id and not opp.player_ids.is_empty():
		_enemy_base_text = "Base adverse : %d / %d" % [current_health, max_health]
	else:
		return
	base_health_label.text = _own_base_text if _enemy_base_text == "" \
		else "%s   ·   %s" % [_own_base_text, _enemy_base_text]

func _on_income_changed(pid: int, income_per_tick: int) -> void:
	if pid != player_id:
		return
	_income_per_tick = income_per_tick
	_refresh_gold_label()

func _on_gold_changed(pid: int, _new_gold: int) -> void:
	# L'or d'un coéquipier change aussi l'or d'équipe affiché
	if pid not in GameManager.team_of(player_id).player_ids:
		return
	_refresh_gold_label()

## "Or : X (+Y/20s)", + "· Équipe : Z" si l'équipe compte plusieurs joueurs (cagnotte).
func _refresh_gold_label() -> void:
	var team := GameManager.team_of(player_id)
	var text := "Or : %d  (+%d/20s)" % [GameManager.player(player_id).gold, _income_per_tick]
	if team.player_ids.size() > 1:
		text += "  ·  Équipe : %d" % team.get_team_gold()
	gold_label.text = text

func _on_hero_leveled_up(pid: int, new_level: int) -> void:
	if pid != player_id:
		return
	hero_level_label.text = "Héros · Lvl %d" % new_level

func set_gold_visible(v: bool) -> void:
	gold_label.visible = v

func _on_families_chosen(pid: int, families: Array[StringName]) -> void:
	if pid != player_id:
		return
	for i in family_chips.size():
		var chip := family_chips[i]
		if i < families.size():
			var family := families[i]
			chip.color = FAMILY_COLORS.get(family, Color.WHITE)
			chip.get_node("Label").text = str(family)
			chip.visible = true
		else:
			chip.visible = false
