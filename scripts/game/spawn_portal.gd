extends Node2D

## Portail d'apparition des monstres, au point de spawn d'une ligne (TeamLine). Purement
## visuel : vortex animé (shader pixellisé) qui s'illumine à chaque monstre qui sort.
## pulse() est appelé par TeamLine._build_unit, donc chez tous les PC en ligne.

const PORTAL_SHADER: Shader = preload("res://shaders/spawn_portal.gdshader")
const SIZE := Vector2(60.0, 96.0)  # 20×32 pixels "art" ×3

var _rect: ColorRect
var _material: ShaderMaterial
var _pulse_tween: Tween

func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = PORTAL_SHADER
	_rect = ColorRect.new()
	_rect.size = SIZE
	_rect.position = -SIZE * 0.5 + Vector2(0.0, -10.0)
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)

## Un monstre sort : éclat bref du vortex.
func pulse() -> void:
	if _pulse_tween:
		_pulse_tween.kill()
	_material.set_shader_parameter("pulse", 1.0)
	_pulse_tween = create_tween()
	_pulse_tween.tween_method(func(v: float) -> void: _material.set_shader_parameter("pulse", v),
		1.0, 0.0, 0.35)
