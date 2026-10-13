extends Node2D

## Décor d'une ligne (purement visuel) : tuiles Kenney « Tiny Town » (16 px, ×3 comme
## les créatures HAS). Herbe partout, chemin de terre du portail au château, pavés autour
## du château, quelques buissons / fleurs / champignons sur l'herbe, et une rangée d'arbres
## le long des bords haut et bas pour encadrer la ligne. Tirage déterministe (graine =
## équipe) : identique sur tous les PC.
##
## À renseigner AVANT add_child : rect (rectangle de la ligne), team_id, spawn_x, base_x.

const TILESET_TEX: Texture2D = preload("res://assets/third_party/kenney_tiny_town/Tilemap/tilemap_packed.png")
const TILE: int = 16
const SCALE: float = 3.0
const CELL: float = TILE * SCALE  # 48 px à l'écran

# Coordonnées dans la planche (colonne, ligne)
const GRASS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 0)]
const GRASS_FLOWERS: Vector2i = Vector2i(2, 0)
# Chemin de terre bordé d'herbe (9 morceaux) : [haut, milieu, bas] × [gauche, centre, droite]
const PATH_TL := Vector2i(0, 1)
const PATH_T := Vector2i(1, 1)
const PATH_TR := Vector2i(2, 1)
const PATH_L := Vector2i(0, 2)
const PATH_C := Vector2i(1, 2)
const PATH_R := Vector2i(2, 2)
const PATH_BL := Vector2i(0, 3)
const PATH_B := Vector2i(1, 3)
const PATH_BR := Vector2i(2, 3)
const COBBLE := Vector2i(7, 3)
const SMALL_PROPS: Array[Vector2i] = [Vector2i(5, 0), Vector2i(5, 1), Vector2i(5, 2), Vector2i(3, 2), Vector2i(4, 2)]
# Grands arbres sur 2 tuiles (haut, bas)
const TALL_TREES: Array = [[Vector2i(3, 0), Vector2i(3, 1)], [Vector2i(4, 0), Vector2i(4, 1)]]
const PATH_HALF_HEIGHT: int = 1   # chemin = 3 tuiles de haut (ligne du milieu ± 1)
const PROP_CHANCE: float = 0.06
const OUTSIDE_MARGIN: int = 4     # tuiles d'herbe dessinées autour de la ligne

var rect: Rect2 = Rect2(0, 0, 1600, 450)
var team_id: int = 0
var spawn_x: float = 80.0
var base_x: float = 1520.0

var _tileset: TileSet
var _ground: TileMapLayer
var _props: TileMapLayer
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 7919 + team_id * 104729
	_tileset = _make_tileset()
	_ground = _make_layer()
	_props = _make_layer()
	_paint()

func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	var source := TileSetAtlasSource.new()
	source.texture = TILESET_TEX
	source.texture_region_size = Vector2i(TILE, TILE)
	var columns := TILESET_TEX.get_width() / TILE
	var rows := TILESET_TEX.get_height() / TILE
	for y in rows:
		for x in columns:
			source.create_tile(Vector2i(x, y))
	ts.add_source(source, 0)
	return ts

func _make_layer() -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.tile_set = _tileset
	layer.scale = Vector2.ONE * SCALE
	layer.position = rect.position  # case (0, 0) = coin haut-gauche de la ligne
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(layer)
	return layer

func _paint() -> void:
	var cols := ceili(rect.size.x / CELL)
	var rows := ceili(rect.size.y / CELL)
	var mid := int(rect.size.y * 0.5 / CELL)  # rangée du milieu de la ligne (chemin)
	var path_start := int(spawn_x / CELL)
	var path_end := int(base_x / CELL)
	# Herbe (ligne + marge autour, visible en dézoomant)
	for y in range(-OUTSIDE_MARGIN, rows + OUTSIDE_MARGIN):
		for x in range(-OUTSIDE_MARGIN, cols + OUTSIDE_MARGIN):
			var tile: Vector2i = GRASS[_rng.randi() % GRASS.size()]
			if _rng.randf() < 0.05:
				tile = GRASS_FLOWERS
			_ground.set_cell(Vector2i(x, y), 0, tile)
	# Chemin du portail au château
	for x in range(path_start, path_end + 1):
		for dy in range(-PATH_HALF_HEIGHT, PATH_HALF_HEIGHT + 1):
			_ground.set_cell(Vector2i(x, mid + dy), 0, _path_tile(x, dy, path_start, path_end))
	# Pavés autour du château
	for x in range(path_end - 1, path_end + 3):
		for dy in range(-2, 3):
			_ground.set_cell(Vector2i(x, mid + dy), 0, COBBLE)
	# Petits éléments sur l'herbe (hors chemin et hors abords du portail / du château)
	for y in rows:
		for x in cols:
			if absi(y - mid) <= PATH_HALF_HEIGHT + 1 or x <= path_start + 1 or x >= path_end - 2:
				continue
			if _rng.randf() < PROP_CHANCE:
				_props.set_cell(Vector2i(x, y), 0, SMALL_PROPS[_rng.randi() % SMALL_PROPS.size()])
	# Rangées d'arbres juste au-dessus et juste en dessous de la ligne
	for x in range(-OUTSIDE_MARGIN, cols + OUTSIDE_MARGIN):
		var top: Array = TALL_TREES[_rng.randi() % TALL_TREES.size()]
		_props.set_cell(Vector2i(x, -2), 0, top[0])
		_props.set_cell(Vector2i(x, -1), 0, top[1])
		var bottom: Array = TALL_TREES[_rng.randi() % TALL_TREES.size()]
		_props.set_cell(Vector2i(x, rows), 0, bottom[0])
		_props.set_cell(Vector2i(x, rows + 1), 0, bottom[1])

## Morceau du chemin : bords d'herbe en haut / bas, extrémités arrondies au début / à la fin.
func _path_tile(x: int, dy: int, start: int, end: int) -> Vector2i:
	var left := x == start
	var right := x == end
	if dy < 0:
		return PATH_TL if left else (PATH_TR if right else PATH_T)
	if dy > 0:
		return PATH_BL if left else (PATH_BR if right else PATH_B)
	return PATH_L if left else (PATH_R if right else PATH_C)
