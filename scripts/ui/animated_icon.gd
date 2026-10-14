class_name AnimatedIcon
extends TextureRect

## Icône d'interface animée : fait défiler les images d'une animation de SpriteFrames
## (planches HAS des héros et monstres) dans un TextureRect, pixels nets.

var frames: SpriteFrames
var animation: StringName = &"idle"
var fps: float = 7.0
var _time: float = 0.0

static func from_sheet(sheet_path: String, size: float, frame_px: int = 16) -> AnimatedIcon:
	var icon := AnimatedIcon.new()
	if ResourceLoader.exists(sheet_path):
		icon.frames = SheetFrames.build(load(sheet_path), frame_px, SheetFrames.HAS_ROWS, {}, [])
	icon.custom_minimum_size = Vector2(size, size)
	return icon

func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_update()

func _update() -> void:
	if frames == null or not frames.has_animation(animation):
		return
	var count := frames.get_frame_count(animation)
	if count > 0:
		texture = frames.get_frame_texture(animation, int(_time * fps) % count)
