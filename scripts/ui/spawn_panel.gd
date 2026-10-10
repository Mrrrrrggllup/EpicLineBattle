extends CanvasLayer

## Envoi de monstres du roster (MonsterRoster) vers la lane adverse.
## L'UI de cartes historique est masquée : l'envoi passe par la roue radiale
## (lane.gd), qui appelle get_wheel_pages() / send_monster().

var player_id: int = 0

var spawn_point: Node2D  # set by lane.gd

@onready var melee_spawn_button: Button = $CardsContainer/MeleeCard/SpawnButton
@onready var melee_max_button: Button = $CardsContainer/MeleeCard/MaxButton
@onready var ranged_spawn_button: Button = $CardsContainer/RangedCard/SpawnButton
@onready var ranged_max_button: Button = $CardsContainer/RangedCard/MaxButton

func _ready() -> void:
	visible = false
	# Panneau historique (masqué) : rebranché sur le roster, Grunt / Archer
	melee_spawn_button.pressed.connect(send_monster.bind(&"grunt", 1))
	melee_max_button.pressed.connect(send_monster.bind(&"grunt", MonsterRoster.get_max_stock(&"grunt")))
	ranged_spawn_button.pressed.connect(send_monster.bind(&"archer", 1))
	ranged_max_button.pressed.connect(send_monster.bind(&"archer", MonsterRoster.get_max_stock(&"archer")))

## Une page = un Array de RadialWheelEntry. Ajouter des monstres = ajouter des pages.
func get_wheel_pages() -> Array:
	var pages: Array = []
	for page_ids in MonsterRoster.get_pages():
		var page: Array = []
		for id in page_ids:
			var e := RadialWheelEntry.new()
			e.monster_id = id
			e.label = MonsterRoster.get_display_name(id)
			e.color = MonsterRoster.get_data(id).get("color", Color.GRAY)
			e.player_id = player_id
			page.append(e)
		pages.append(page)
	return pages

## Envoie jusqu'à `count` fois ce monstre (s'arrête dès que l'or ou le stock manque).
## Renvoie le nombre d'envois réussis.
func send_monster(monster_id: StringName, count: int = 1) -> int:
	var ps := GameManager.player(player_id)
	var sent := 0
	for i in count:
		if not ps.consume_monster_send(monster_id):
			break
		_spawn_in_target_lane(monster_id, ps.monster_tier)
		sent += 1
	return sent

func _spawn_in_target_lane(monster_id: StringName, tier: int) -> void:
	var sender_team_id := GameManager.team_of(player_id).team_id
	var opponent_lane = get_tree().get_first_node_in_group("lane_" + str(1 - player_id))
	if opponent_lane:
		opponent_lane.receive_monster(monster_id, tier, sender_team_id)
	else:
		# Solo : pas de lane adverse → apparaît dans sa propre lane (test)
		get_parent().receive_monster(monster_id, tier, sender_team_id)
