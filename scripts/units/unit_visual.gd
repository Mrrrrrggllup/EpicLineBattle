extends AnimatedSprite2D

const FRAME_SIZE: int = 24
const ANIM_FPS: float = 8.0

@export var sprite_sheet: Texture2D

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sprite_sheet == null:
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

## Flash d'attaque sur l'UNITÉ (le modulate du sprite porte la teinte de statut,
## cf. BaseUnit._update_status_visuals).
func flash_attack() -> void:
	var unit := get_parent() as CanvasItem
	if unit == null:
		return
	unit.modulate = Color(2.0, 1.4, 0.2, 1.0)
	var tween := unit.create_tween()
	tween.tween_property(unit, "modulate", Color.WHITE, 0.18)

func _process(_delta: float) -> void:
	var parent := get_parent()
	if not is_instance_valid(parent):
		return
	var vel: Vector2 = parent.velocity
	if vel.x < -5.0:
		flip_h = true
	elif vel.x > 5.0:
		flip_h = false
