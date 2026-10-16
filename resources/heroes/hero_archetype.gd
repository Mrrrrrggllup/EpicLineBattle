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
## Vol de vie (Bruiser) : part des dégâts d'auto-attaque rendue en PV (0 = aucun).
@export var lifesteal: float = 0.0
## Aura (Moine) : vitesse d'attaque en plus pour les héros alliés dans sa portée
## d'attaque, lui compris (0 = pas d'aura).
@export var aura_attack_speed: float = 0.0

@export_group("Attaque à distance")
## Projectile des héros à distance : couleur et rayon (px)
@export var projectile_color: Color = Color(1.0, 0.9, 0.5)
@export var projectile_radius: float = 3.5

@export_group("Bonus de famille de spell")
## Famille de spell (&"DPS", &"Tank"…) → multiplicateur ; absente = ×1.0 (STATS.md).
@export var family_bonuses: Dictionary = {}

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

## Multiplicateur de l'archétype pour une famille de spell (1.0 = pas de bonus).
func get_family_bonus(family: StringName) -> float:
	return float(family_bonuses.get(family, 1.0))

## Gains de stats à chaque niveau, pour l'interface : « PV +4 · Attaque +0.9 · … ».
func level_gains_text() -> String:
	var parts := PackedStringArray()
	if health_per_level > 0.0:
		parts.append("PV +%s" % _num(health_per_level))
	if attack_damage_per_level > 0.0:
		parts.append("Attaque +%s" % _num(attack_damage_per_level))
	if attack_speed_per_level > 0.0:
		parts.append("Vit. d'attaque +%s" % _num(attack_speed_per_level))
	if armor_per_level > 0.0:
		parts.append("Armure +%s %%" % _num(armor_per_level * 100.0))
	if move_speed_per_level > 0.0:
		parts.append("Déplacement +%s" % _num(move_speed_per_level))
	if attack_range_per_level > 0.0:
		parts.append("Portée +%s" % _num(attack_range_per_level))
	return "  ·  ".join(parts)

static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.01))
