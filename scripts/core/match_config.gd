class_name MatchConfig
extends RefCounted

## Composition d'une partie (Phase 22) : qui joue dans quelle équipe, quels joueurs
## sont sur CE PC, et les options du mode. Construite par SceneManager, lue par
## GameManager (états) et Match (scène).
##
## Une ligne par équipe ayant au moins un joueur ; tous les héros d'une équipe
## défendent la même ligne. Les joueurs locaux 0 et 1 correspondent aux deux
## périphériques (0 = clavier/souris, 1 = manette) — à découpler pour le réseau.

var mode: String = "solo"
## teams[team_id] = ids des joueurs de l'équipe (vide = pas de ligne pour cette équipe)
var teams: Array = [[0], []]
## Joueurs contrôlés sur ce PC, dans l'ordre d'affichage (écran du haut d'abord)
var local_players: Array[int] = [0]
## Survie : une IA envoie des monstres dans la ligne de l'équipe 0
var ai_opponent: bool = false
## Roue d'envoi active (désactivée en survie : le joueur n'envoie rien)
var spawn_enabled: bool = true

static func preset(mode_name: String) -> MatchConfig:
	var c := MatchConfig.new()
	c.mode = mode_name
	match mode_name:
		"solo":
			c.teams = [[0], []]
			c.local_players = [0]
		"survival":
			c.teams = [[0], []]
			c.local_players = [0]
			c.ai_opponent = true
			c.spawn_enabled = false
		"splitscreen":  # 1v1 local : une ligne chacun
			c.teams = [[0], [1]]
			c.local_players = [0, 1]
		"coop":  # 2 joueurs locaux sur la MÊME ligne (test du 2v2 sur un seul PC)
			c.teams = [[0, 1], []]
			c.local_players = [0, 1]
	return c

func player_count() -> int:
	var n := 0
	for team in teams:
		n += (team as Array).size()
	return n

## Équipes qui ont une ligne (au moins un joueur).
func active_team_ids() -> Array[int]:
	var ids: Array[int] = []
	for t in teams.size():
		if not (teams[t] as Array).is_empty():
			ids.append(t)
	return ids
