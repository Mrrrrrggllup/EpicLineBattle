class_name StatusIcons
extends Node2D

## Rangée d'icônes de statut au-dessus d'un héros ou d'un monstre (RPG Asset Pack 2,
## CottonCandyNapalm : icônes 16 px de la colonne de droite de la planche x1).
## L'étourdissement (étoiles animées), l'invulnérabilité et l'Ange Gardien (sphère)
## ont leur propre effet : pas d'icône.

const TEX: Texture2D = preload("res://assets/third_party/rpg_asset_pack_2/Assets 2(Scale x1)-No-BG.png")
## Grille des icônes dans la planche x1 : colonnes à ces x, lignes tous les 16 px
const COLUMN_X: Array[int] = [565, 584, 602, 620]
const FIRST_ROW_Y: int = 132
const ICON_SIZE := Vector2i(17, 16)
## statut -> (colonne, ligne)
const ICONS: Dictionary = {
	&"slow": Vector2i(1, 1),              # cristal de glace
	&"shield": Vector2i(3, 4),            # écusson bleu
	&"silence": Vector2i(2, 3),           # « … » (Saboteur : sort bloqué)
	&"taunt": Vector2i(1, 0),             # œil furieux (provoqué)
	&"attack_debuff": Vector2i(3, 1),     # tourbillon sombre (attaque affaiblie)
	&"vulnerable": Vector2i(2, 2),        # éclaboussure rouge (Tour de Brèche)
	&"damage_buff": Vector2i(2, 1),       # éclat orange
	&"attack_speed_buff": Vector2i(3, 2), # éclair jaune
	&"speed_buff": Vector2i(3, 2),
	&"lifesteal": Vector2i(0, 1),         # cœurs
}
const ORDER: Array[StringName] = [&"slow", &"silence", &"taunt", &"attack_debuff", &"vulnerable",
	&"shield", &"damage_buff", &"attack_speed_buff", &"speed_buff", &"lifesteal"]

var icon_scale: float = 1.5
var spacing: float = 2.0

static var _atlas_cache: Dictionary = {}
var _shown: Array[StringName] = []

static func _atlas(cell: Vector2i) -> AtlasTexture:
	if not _atlas_cache.has(cell):
		var a := AtlasTexture.new()
		a.atlas = TEX
		a.region = Rect2(COLUMN_X[cell.x], FIRST_ROW_Y + cell.y * 16, ICON_SIZE.x, ICON_SIZE.y)
		_atlas_cache[cell] = a
	return _atlas_cache[cell]

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = SpriteFx.Z_INDEX

## Affiche les statuts actifs parmi `active` (ordre fixe, une icône par apparence).
func set_statuses(active: Array[StringName]) -> void:
	var wanted: Array[StringName] = []
	var cells: Array[Vector2i] = []
	for id in ORDER:
		if id in active and ICONS[id] not in cells:
			wanted.append(id)
			cells.append(ICONS[id])
	if wanted == _shown:
		return
	_shown = wanted
	for child in get_children():
		child.queue_free()
	var step := ICON_SIZE.x * icon_scale + spacing
	var start := -step * (cells.size() - 1) * 0.5
	for i in cells.size():
		var s := Sprite2D.new()
		s.texture = _atlas(cells[i])
		s.scale = Vector2.ONE * icon_scale
		s.position = Vector2(start + i * step, 0.0)
		add_child(s)
