class_name MatchStats
extends RefCounted

## Statistiques d'un joueur pour le tableau de fin de partie (GameOverScreen).
## Comptées chez l'hôte ; en ligne, envoyées aux autres PC avec l'état du joueur.

var damage_dealt: float = 0.0
var damage_taken: float = 0.0
var healing_done: float = 0.0   # soins réellement rendus (sur soi et les alliés)
var kills: int = 0              # monstres achevés (vagues + envoyés)
var deaths: int = 0             # morts du héros
var gold_earned: int = 0        # or total gagné (kills, income)
var units_sent: int = 0
var base_damage: int = 0        # PV de base retirés à l'adversaire par ses envois
var start_ticks: int = 0

func _init() -> void:
	start_ticks = Time.get_ticks_msec()

func record_kill() -> void:
	kills += 1

func record_death() -> void:
	deaths += 1

func record_damage(amount: float) -> void:
	damage_dealt += amount

func record_damage_taken(amount: float) -> void:
	damage_taken += amount

func record_healing(amount: float) -> void:
	healing_done += amount

func record_gold(amount: int) -> void:
	gold_earned += amount

func record_unit_sent() -> void:
	units_sent += 1

func record_base_damage(amount: int) -> void:
	base_damage += amount

## Réseau : valeurs arrondies (les dégâts changent en continu pendant les combats).
func to_dict() -> Dictionary:
	return {
		"dealt": roundi(damage_dealt), "taken": roundi(damage_taken),
		"heal": roundi(healing_done), "kills": kills, "deaths": deaths,
		"gold": gold_earned, "sent": units_sent, "base": base_damage,
	}

func from_dict(d: Dictionary) -> void:
	damage_dealt = d["dealt"]
	damage_taken = d["taken"]
	healing_done = d["heal"]
	kills = d["kills"]
	deaths = d["deaths"]
	gold_earned = d["gold"]
	units_sent = d["sent"]
	base_damage = d["base"]

func get_duration_seconds() -> float:
	return (Time.get_ticks_msec() - start_ticks) / 1000.0

func format_duration() -> String:
	var s := int(get_duration_seconds())
	return "%dm %02ds" % [s / 60, s % 60]
