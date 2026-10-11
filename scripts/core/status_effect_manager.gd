class_name StatusEffectManager
extends Node

var active_statuses: Array[StatusEffect] = []
## Résistance au contrôle (trait Élites) : réduit la VALEUR des slows et la DURÉE
## des stuns reçus. 0 = aucune, 0.5 = moitié.
var cc_resistance: float = 0.0

func apply_status(id: StringName, duration: float, value: float, source_player_id: int = -1, stacks: bool = false) -> void:
	if cc_resistance > 0.0:
		if id == &"slow":
			value *= 1.0 - cc_resistance
		elif id == &"stun":
			duration *= 1.0 - cc_resistance
	if stacks:
		active_statuses.append(StatusEffect.new(id, duration, value, source_player_id, true))
		return
	# Non cumulable : le plus fort gagne. Un statut plus faible n'écrase jamais
	# un plus fort (ex. Frappes Givrantes 30% sur un Slow Field 40%).
	var existing := _find(id)
	if existing:
		if value > existing.value:
			existing.value = value
			existing.remaining = duration
		elif is_equal_approx(value, existing.value):
			existing.remaining = maxf(existing.remaining, duration)
	else:
		active_statuses.append(StatusEffect.new(id, duration, value, source_player_id, false))

func has_status(id: StringName) -> bool:
	for s in active_statuses:
		if s.id == id:
			return true
	return false

func get_status_value(id: StringName) -> float:
	var s := _find(id)
	return s.value if s else 0.0

## Joueur qui a appliqué le statut (-1 si inconnu ou absent). Ex. : le Taunt attire
## vers le héros qui l'a lancé quand plusieurs héros partagent la ligne.
func get_status_source(id: StringName) -> int:
	var s := _find(id)
	return s.source_player_id if s else -1

func get_total_status_value(id: StringName) -> float:
	var total := 0.0
	for s in active_statuses:
		if s.id == id:
			total += s.value
	return total

func remove_status(id: StringName) -> void:
	active_statuses = active_statuses.filter(func(s: StatusEffect) -> bool: return s.id != id)

func consume_status_value(id: StringName, amount: float) -> float:
	var absorbed := 0.0
	var to_remove: Array[StatusEffect] = []
	for s in active_statuses:
		if s.id != id:
			continue
		var take := minf(s.value, amount - absorbed)
		s.value -= take
		absorbed += take
		if s.value <= 0.0:
			to_remove.append(s)
		if absorbed >= amount:
			break
	for s in to_remove:
		active_statuses.erase(s)
	return absorbed

## Réseau (B3b) : statuts actifs {id: valeur} (cumulables : valeur totale), envoyés
## par l'hôte aux autres PC.
func export_values() -> Dictionary:
	var values := {}
	for s in active_statuses:
		values[s.id] = values.get(s.id, 0.0) + s.value
	return values

## Hors hôte : remplace les statuts par ceux de l'hôte (qui gère leur durée).
func import_values(values: Dictionary) -> void:
	active_statuses.clear()
	for id in values:
		active_statuses.append(StatusEffect.new(StringName(id), INF, values[id]))

func _find(id: StringName) -> StatusEffect:
	for s in active_statuses:
		if s.id == id and not s.stacks:
			return s
	return null

func _process(delta: float) -> void:
	var expired: Array[StatusEffect] = []
	for s in active_statuses:
		s.remaining -= delta
		if s.remaining <= 0.0:
			expired.append(s)
	for s in expired:
		active_statuses.erase(s)
