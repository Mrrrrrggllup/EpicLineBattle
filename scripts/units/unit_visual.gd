extends AnimatedSprite2D

## Sprite d'un monstre envoyé. Deux formats :
## - planche HAS (has_sheet = true, posé par MonsterRoster.apply_visual AVANT le _ready) :
##   idle / marche / attaque / blessure / mort, frames de 16 px ;
## - ancien format : bande de marche seule (creature-sheet, frames de 24 px).

const FRAME_SIZE: int = 24
const ANIM_FPS: float = 8.0
const HAS_FPS: Dictionary = {&"idle": 8.0, &"walk": 10.0, &"attack": 12.0, &"hurt": 14.0, &"death": 8.0}
const HURT_LOCK: float = 0.25

@export var sprite_sheet: Texture2D
var has_sheet: bool = false

var _is_attacking: bool = false
var _is_dying: bool = false
var _hurt_timer: float = 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sprite_sheet == null:
		return
	if has_sheet:
		sprite_frames = SheetFrames.build(sprite_sheet, 16, SheetFrames.HAS_ROWS, HAS_FPS, [&"idle", &"walk"])
		animation_finished.connect(_on_animation_finished)
		play(&"idle")
		return
	var frame_count: int = sprite_sheet.get_width() / FRAME_SIZE
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(&"walk")
	frames.set_animation_loop(&"walk", true)
	frames.set_animation_speed(&"walk", ANIM_FPS)
	for i in frame_count:
		var atlas := AtlasTexture.new()
		atlas.atlas = sprite_sheet
		atlas.region = Rect2(i * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
		frames.add_frame(&"walk", atlas)
	sprite_frames = frames
	play(&"walk")

## Hauteur du sprite à l'écran (pour placer la barre de vie au-dessus).
func get_display_height() -> float:
	return (16.0 if has_sheet else float(FRAME_SIZE)) * scale.y

## Attaque : flash sur l'unité (le modulate du sprite porte la teinte de statut, cf.
## BaseUnit._update_status_visuals) + animation d'attaque si la planche en a une.
func flash_attack() -> void:
	var unit := get_parent() as CanvasItem
	if unit:
		unit.modulate = Color(2.0, 1.4, 0.2, 1.0)
		unit.create_tween().tween_property(unit, "modulate", Color.WHITE, 0.18)
	if _has_anim(&"attack") and not _is_dying:
		_is_attacking = true
		play(&"attack")

func play_hurt() -> void:
	if _has_anim(&"hurt") and not _is_dying and not _is_attacking:
		play(&"hurt")
		_hurt_timer = HURT_LOCK

## Joue la mort ; renvoie sa durée (0 si la planche n'en a pas).
func play_death() -> float:
	if not _has_anim(&"death") or _is_dying:
		return 0.0
	_is_dying = true
	play(&"death")
	return sprite_frames.get_frame_count(&"death") / sprite_frames.get_animation_speed(&"death")

func _has_anim(anim_name: StringName) -> bool:
	return sprite_frames != null and sprite_frames.has_animation(anim_name)

func _on_animation_finished() -> void:
	if animation == &"attack":
		_is_attacking = false

func _process(delta: float) -> void:
	var parent := get_parent()
	if not is_instance_valid(parent):
		return
	var vel: Vector2 = parent.velocity
	if vel.x < -5.0:
		flip_h = true
	elif vel.x > 5.0:
		flip_h = false
	if not has_sheet or _is_dying or _is_attacking:
		return
	_hurt_timer -= delta
	if _hurt_timer > 0.0:
		return
	play(&"walk" if vel.length() > 10.0 else &"idle")
