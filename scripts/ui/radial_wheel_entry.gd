class_name RadialWheelEntry
extends RefCounted

## Une entrée de la roue d'envoi. Le coût et le stock sont lus EN DIRECT depuis
## PlayerState au dessin (ils changent pendant que la roue est ouverte).
var monster_id: StringName
var label: String
var color: Color
var icon: Texture2D = null  # icône 32 px de la créature (MonsterRoster.get_icon)
var player_id: int = 0

func get_cost() -> int:
	return MonsterRoster.get_cost(monster_id, GameManager.player(player_id).monster_tier)

func get_stock() -> int:
	return GameManager.player(player_id).monster_stock.get(monster_id, 0)

func is_unlocked() -> bool:
	return GameManager.player(player_id).is_monster_unlocked(monster_id)

func can_send() -> bool:
	return GameManager.player(player_id).can_send_monster(monster_id)
