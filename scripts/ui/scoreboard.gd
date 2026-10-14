class_name Scoreboard
extends GridContainer

## Tableau des scores de TOUS les joueurs, groupés par équipe (stats MatchStats,
## envoyées par l'hôte en ligne). Utilisé par l'écran de fin et en cours de partie
## (Alt / L3 maintenu, PlayerView).

const COLUMNS: Array[String] = ["Joueur", "Héros", "Niv", "Kills", "Morts", "Dégâts",
	"Subis", "Soins", "Or", "Envois", "Base"]
## Couleurs lisibles sur le parchemin (MenuTheme) : écran de fin et tableau Alt / L3
const HEADER_COLOR := MenuTheme.TEXT_MUTED
const WIN_COLOR := MenuTheme.ACCENT_GOOD
const LOSS_COLOR := MenuTheme.ACCENT_BAD
const TEAM_COLOR := Color(0.2, 0.3, 0.55)
const ME_COLOR := MenuTheme.ACCENT_GOLD
const PLAYER_COLOR := MenuTheme.TEXT_COLOR
const FONT_SIZE: int = 14

func _ready() -> void:
	columns = COLUMNS.size()
	add_theme_constant_override("h_separation", 18)
	add_theme_constant_override("v_separation", 6)

## winning_team_id : -1 en cours de partie (lignes d'équipe sans résultat).
func refresh(winning_team_id: int = -1) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for col in COLUMNS:
		_cell(col, HEADER_COLOR)
	var teams: Array = GameManager.config.teams
	var several_teams := _active_team_count() > 1
	for t in teams.size():
		var pids: Array = teams[t]
		if pids.is_empty():
			continue
		if several_teams:
			if winning_team_id < 0:
				_team_row("Équipe %d" % (t + 1), TEAM_COLOR)
			else:
				var won := t == winning_team_id
				_team_row("Équipe %d — %s" % [t + 1, "Victoire" if won else "Défaite"],
					WIN_COLOR if won else LOSS_COLOR)
		for pid in pids:
			_player_row(pid)

## Solo / coop / survie : une seule équipe joue, pas de ligne d'équipe.
func _active_team_count() -> int:
	var active := 0
	for team in GameManager.config.teams:
		if not team.is_empty():
			active += 1
	return active

func _team_row(text: String, color: Color) -> void:
	_cell(text, color)
	for i in COLUMNS.size() - 1:
		_cell("", color)

func _player_row(pid: int) -> void:
	var ps := GameManager.player(pid)
	var s := ps.stats
	var player_name: String = Network.player_names.get(pid, "J%d" % (pid + 1))
	if pid in Network.abandoned_players:
		player_name += " (parti)"
	var hero := get_tree().get_first_node_in_group("hero_%d" % pid)
	var hero_name: String = hero.archetype.name if hero and hero.archetype else "—"
	var color := ME_COLOR if GameManager.is_local_player(pid) else PLAYER_COLOR
	var values: Array = [player_name, hero_name, ps.hero_level, s.kills, s.deaths,
		roundi(s.damage_dealt), roundi(s.damage_taken), roundi(s.healing_done),
		s.gold_earned, s.units_sent, s.base_damage]
	for v in values:
		_cell(str(v), color)

func _cell(text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", FONT_SIZE)
	l.add_theme_color_override("font_color", color)
	add_child(l)
