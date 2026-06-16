extends Resource
class_name SpellData

@export var id: StringName
@export var name: String
@export var description: String
@export var family: StringName
@export var icon: Texture2D
@export var base_values: Dictionary = {}
@export var level: int = 1
@export var is_passive: bool = false
@export var is_ulti: bool = false
@export var modifiers: Array[SpellModifier] = []
