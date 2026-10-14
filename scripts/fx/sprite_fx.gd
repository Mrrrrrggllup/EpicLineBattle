class_name SpriteFx
extends RefCounted

## Effets visuels animés (planches de sprites, docs/ASSETS.md § Effets) :
## - Super Pixel Effects Gigapack (Will Tice / unTied Games, attribution) — 15 images/s ;
## - VFX Free Pack (CodeManu, domaine public) — 30 images/s.
## Seules les planches retenues sont copiées, sous des noms courts, dans
## assets/third_party/super_pixel_effects/ et assets/third_party/codemanu_vfx/.
## Les pixels des effets sont plus fins que nos sprites (×3) : variantes « small »
## affichées ×2 par défaut. Ces fonctions dessinent en LOCAL ; pour un effet vu par tous
## les PC, passer par NetFx.sprite / NetFx.sprite_on.

const ROOT: String = "res://assets/third_party/"
const DEFAULT_SCALE: float = 2.0
const Z_INDEX: int = 10  # au-dessus des unités et du décor

## id -> [planche, taille d'une image, nombre d'images, images/s]
const LIBRARY: Dictionary = {
	&"impact_hit": ["super_pixel_effects/impact_hit.png", Vector2i(48, 48), 7, 15.0],
	&"impact_slash": ["super_pixel_effects/impact_slash.png", Vector2i(70, 25), 7, 15.0],
	&"impact_frost": ["super_pixel_effects/impact_frost.png", Vector2i(48, 48), 10, 15.0],
	&"explosion": ["super_pixel_effects/explosion.png", Vector2i(48, 48), 9, 15.0],
	&"explosion_big": ["super_pixel_effects/explosion_big.png", Vector2i(96, 96), 15, 15.0],
	&"explosion_shell": ["super_pixel_effects/explosion_shell.png", Vector2i(32, 32), 11, 15.0],
	&"fire_a": ["super_pixel_effects/fire_a.png", Vector2i(40, 64), 5, 15.0],
	&"fire_b": ["super_pixel_effects/fire_b.png", Vector2i(40, 64), 5, 15.0],
	&"lightning_burst": ["super_pixel_effects/lightning_burst.png", Vector2i(32, 32), 9, 15.0],
	&"lightning_strike": ["super_pixel_effects/lightning_strike.png", Vector2i(64, 64), 7, 15.0],
	&"heal": ["super_pixel_effects/heal.png", Vector2i(64, 64), 16, 15.0],
	&"defense_up": ["super_pixel_effects/defense_up.png", Vector2i(64, 64), 18, 15.0],
	&"attack_up": ["super_pixel_effects/attack_up.png", Vector2i(64, 64), 18, 15.0],
	&"haste": ["super_pixel_effects/haste.png", Vector2i(64, 64), 29, 15.0],
	&"absorb": ["super_pixel_effects/absorb.png", Vector2i(64, 64), 31, 15.0],
	&"stun_stars": ["super_pixel_effects/stun_stars.png", Vector2i(48, 48), 24, 15.0],
	&"frost_sparkle": ["super_pixel_effects/frost_sparkle.png", Vector2i(32, 32), 14, 15.0],
	&"coins": ["super_pixel_effects/coins.png", Vector2i(64, 64), 31, 15.0],
	&"hearts": ["super_pixel_effects/hearts.png", Vector2i(64, 64), 23, 15.0],
	&"light_burst": ["super_pixel_effects/light_burst.png", Vector2i(128, 72), 9, 15.0],
	&"warp": ["super_pixel_effects/warp.png", Vector2i(48, 48), 10, 15.0],
	&"alert": ["super_pixel_effects/alert.png", Vector2i(40, 40), 14, 15.0],
	&"smoke": ["super_pixel_effects/smoke.png", Vector2i(32, 32), 10, 15.0],
	&"skull_smoke": ["super_pixel_effects/skull_smoke.png", Vector2i(32, 32), 12, 15.0],
	&"shield_electric": ["codemanu_vfx/shield_electric.png", Vector2i(265, 265), 30, 30.0],
	&"fireball_core": ["codemanu_vfx/fireball_core.png", Vector2i(173, 193), 30, 30.0],
}

static var _frames_cache: Dictionary = {}

## Animation d'un effet (planche en grille, de gauche à droite puis de haut en bas).
## crop_top < 1 : ne garde que le haut de chaque image (ex. pointes des flammes).
static func frames(id: StringName, looping: bool, crop_top: float = 1.0) -> SpriteFrames:
	var key := "%s|%s|%s" % [id, looping, crop_top]
	if _frames_cache.has(key):
		return _frames_cache[key]
	var data: Array = LIBRARY[id]
	var tex: Texture2D = load(ROOT + data[0])
	var size: Vector2i = data[1]
	var columns := maxi(tex.get_width() / size.x, 1)
	var sf := SpriteFrames.new()
	sf.set_animation_loop(&"default", looping)
	sf.set_animation_speed(&"default", data[3])
	for i in int(data[2]):
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2((i % columns) * size.x, (i / columns) * size.y, size.x,
			roundf(size.y * crop_top))
		sf.add_frame(&"default", atlas)
	_frames_cache[key] = sf
	return sf

static func _make(id: StringName, looping: bool, scale: float, crop_top: float = 1.0) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = frames(id, looping, crop_top)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2.ONE * scale
	s.z_index = Z_INDEX
	return s

## Effet joué une fois à une position monde, puis supprimé.
static func play(parent: Node, id: StringName, pos: Vector2, scale: float = DEFAULT_SCALE,
		rotation: float = 0.0) -> AnimatedSprite2D:
	if parent == null or not LIBRARY.has(id):
		return null
	var s := _make(id, false, scale)
	s.rotation = rotation
	parent.add_child(s)
	s.global_position = pos
	s.animation_finished.connect(s.queue_free)
	s.play()
	return s

## Effet joué une fois, attaché à un nœud (suit un héros qui bouge), puis supprimé.
static func play_on(node: Node, id: StringName, offset: Vector2 = Vector2.ZERO,
		scale: float = DEFAULT_SCALE) -> AnimatedSprite2D:
	if node == null or not LIBRARY.has(id):
		return null
	var s := _make(id, false, scale)
	s.position = offset
	node.add_child(s)
	s.animation_finished.connect(s.queue_free)
	s.play()
	return s

## Effet en boucle (statut, zone) : c'est à l'appelant de le supprimer / cacher.
static func make_loop(id: StringName, scale: float = DEFAULT_SCALE, crop_top: float = 1.0) -> AnimatedSprite2D:
	var s := _make(id, true, scale, crop_top)
	s.play()
	return s
