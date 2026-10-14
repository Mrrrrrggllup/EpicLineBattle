class_name Wall
extends StaticBody2D

## Muraille (ulti Fortify) : mur droit DEVANT la base (côté portail), sur toute la
## hauteur de la ligne, qui BLOQUE physiquement les monstres (layer "wall", ajoutée au
## collision_mask des BaseUnit). Le héros (collision_mask 0) passe à travers. Durée
## limitée, pas de PV (évolution possible : murs attaquables). Construit en code.
## Visuel : briques de pierre Kenney Tiny Town (même style que le décor), créneaux aux
## deux bouts, poussière à l'apparition, jauge de durée le long du mur.
## Les monstres déjà passés entre le mur et la base ne sont pas repoussés.

const COLLISION_LAYER_WALL: int = 16  # layer 5 "wall"
const THICKNESS: float = 30.0
const TOWN_TEX: Texture2D = preload("res://assets/third_party/kenney_tiny_town/Tilemap/tilemap_packed.png")
const BRICK_TILE := Vector2i(6, 10)   # pan de mur en briques
const END_TILE := Vector2i(6, 8)      # petit bloc crénelé (bouts du mur)
const TILE_SCALE: float = 3.0
const TILE_PX: float = 16.0 * TILE_SCALE

## Distance devant la base (vers le portail) — `wall_radius` du sort
var radius: float = 200.0
var duration: float = 10.0

var _time_left: float
var _top: float = -225.0
var _bottom: float = 225.0

func _ready() -> void:
	_time_left = duration
	collision_layer = COLLISION_LAYER_WALL
	collision_mask = 0
	# Hauteur de la ligne (TeamLine.get_rect), en coordonnées locales
	var line := get_parent()
	if line and line.has_method("get_rect"):
		var rect: Rect2 = line.get_rect()
		_top = rect.position.y - global_position.y
		_bottom = rect.end.y - global_position.y
	var x := -radius
	var shape := RectangleShape2D.new()
	shape.size = Vector2(THICKNESS, (_bottom - _top) + 60.0)  # déborde : aucun passage
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(x, (_top + _bottom) * 0.5)
	add_child(cs)
	# Pans de briques empilés, créneaux en haut et en bas
	var count := ceili((_bottom - _top) / TILE_PX)
	for i in count:
		var tile := END_TILE if i == 0 or i == count - 1 else BRICK_TILE
		var atlas := AtlasTexture.new()
		atlas.atlas = TOWN_TEX
		atlas.region = Rect2(tile.x * 16, tile.y * 16, 16, 16)
		var block := Sprite2D.new()
		block.texture = atlas
		block.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		block.scale = Vector2.ONE * TILE_SCALE
		block.position = Vector2(x, _top + TILE_PX * (i + 0.5))
		add_child(block)
		if i % 2 == 0:
			SpriteFx.play(self, &"smoke", global_position + block.position, 1.8)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)

func _process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		set_process(false)
		collision_layer = 0
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 0.25)
		t.tween_callback(queue_free)
		return
	queue_redraw()

func _draw() -> void:
	var x := -radius
	# Ombre portée côté base
	draw_rect(Rect2(x + TILE_PX * 0.5, _top + 6.0, 8.0, _bottom - _top - 6.0), Color(0.0, 0.0, 0.0, 0.22))
	# Durée restante : jauge dorée qui descend, côté portail
	var ratio := clampf(_time_left / duration, 0.0, 1.0) if duration > 0.0 else 0.0
	var h := (_bottom - _top) * ratio
	draw_rect(Rect2(x - TILE_PX * 0.5 - 7.0, _bottom - h, 4.0, h), Color(0.95, 0.8, 0.4, 0.85))
