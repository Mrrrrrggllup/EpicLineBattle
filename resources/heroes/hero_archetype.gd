class_name HeroArchetype
extends Resource

@export var id: StringName
@export var name: String
## Accroche de la carte de sélection (docs/STATS.md § Présentation)
@export var description: String
## Forces / faiblesses affichées sur la carte (le bonus de famille est ajouté en code)
@export var strengths: PackedStringArray = []
@export var weaknesses: PackedStringArray = []
@export var icon: Texture2D

@export_group("Stats de base (niveau 1)")
@export var base_health: float = 50.0
@export var base_armor: float = 0.0
@export var base_attack_damage: float = 5.0
@export var base_attack_speed: float = 1.0
@export var base_move_speed: float = 90.0
@export var base_attack_range: float = 120.0

@export_group("Passif d'archétype")
## Balayage (Tank) : part des dégâts d'auto-attaque infligée aux monstres proches de
## la cible (0 = pas de balayage), dans un rayon de cleave_radius autour d'elle.
@export var cleave_ratio: float = 0.0
@export var cleave_radius: float = 0.0

@export_group("Bonus de famille de spell")
@export var primary_spell_family: StringName = &""
@export var primary_family_bonus: float = 1.0

@export_group("Sprites")
@export var sprite_idle: Texture2D
@export var sprite_run: Texture2D
@export var sprite_attack: Texture2D
@export var sprite_hurt: Texture2D
@export var sprite_death: Texture2D
@export var sprite_frame_width: int = 96
@export var sprite_frame_height: int = 96
@export var sprite_scale: float = 1.0
## Planche unique (HAS Creature Pack : une ligne par animation, frames carrées de
## sprite_sheet_frame px). Si renseignée, elle remplace les 5 textures ci-dessus.
@export var sprite_sheet: Texture2D
@export var sprite_sheet_frame: int = 16

@export_group("Scaling par niveau")
@export var health_per_level: float = 4.0
@export var armor_per_level: float = 0.005
@export var attack_damage_per_level: float = 0.5
@export var attack_speed_per_level: float = 0.02
@export var move_speed_per_level: float = 0.5
@export var attack_range_per_level: float = 1.0
