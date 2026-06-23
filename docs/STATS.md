# Stats héros — Source de vérité

⚠️ Ce fichier est désormais la SOURCE DE VÉRITÉ pour les stats des archétypes de héros.
Toute modification de valeur se fait ICI, puis on demande une resynchronisation des
.tres correspondants dans `resources/heroes/`. Ne jamais éditer un .tres directement
pour une valeur listée ici.

(Création initiale : valeurs extraites du code existant le 2026-06-19. Phase 9 déjà faite.)

---

## Stats de base (niveau 1)

| Stat              | Tank  | Bruiser | Distance |
|-------------------|------:|--------:|---------:|
| PV max            | 80    | 50      | 35       |
| Armure            | 20 %  | 10 %    | 0 %      |
| Dégâts ATK        | 4.0   | 6.0     | 8.0      |
| Vitesse d'attaque | 0.8/s | 1.0/s   | 1.3/s    |
| Vitesse déplac.   | 90    | 105     | 115      |
| Portée ATK        | 60 px | 60 px   | 150 px   |

---

## Scaling par niveau (+X par niveau gagné)

| Stat               | Tank  | Bruiser | Distance |
|--------------------|------:|--------:|---------:|
| PV max             | +8.0  | +4.0    | +3.0     |
| Armure             | +1 %  | +0.5 %  | +0.5 %   |
| Dégâts ATK         | +0.5  | +0.9    | +1.0     |
| Vitesse d'attaque  | +0.02 | +0.03   | +0.04    |
| Vitesse déplac.    | —     | —       | —        |
| Portée ATK         | —     | —       | —        |

---

## Valeurs dérivées — mécaniques importantes

### Armure → réduction de dégâts
L'armure est stockée en décimal (0.0–1.0). Dans `hero.take_damage()` :
```gdscript
amount = maxf(amount * (1.0 - armor), 0.0)
```
L'armor totale = valeur archétype + niveau + bonus passifs (Iron Skin, etc.).
Resetée à chaque `_recalculate_base_stats()` avant d'appliquer les passifs.

### Vitesse d'attaque → cooldown timer
```gdscript
attack_cooldown = 1.0 / maxf(attack_speed, 0.01)
```
| Vitesse d'attaque | Cooldown effectif |
|------------------:|------------------:|
| 0.8 atk/s (Tank)  | 1.25 s            |
| 1.0 atk/s (Bruiser) | 1.00 s          |
| 1.3 atk/s (Distance) | 0.77 s         |

### Santé proportionnelle au level up
```gdscript
var ratio := health / max_health
health = clamp(new_max_health * ratio, 1.0, new_max_health)
```
Un héros à 50 % de PV reste à 50 % après un level up — pas de soin gratuit, pas de perte de PV supplémentaire.

---

## Bonus d'archétype sur les spells

Chaque archétype a une famille de spell "principale" qui bénéficie d'un multiplicateur.
Ce bonus s'applique sur la valeur finale calculée par `SpellLibrary.get_value()` quand un
`hero` est passé en paramètre optionnel.

| Archétype | Famille principale | Multiplicateur |
|-----------|-------------------|---------------|
| Tank      | Tank              | ×1.2          |
| Bruiser   | DPS               | ×1.1          |
| Distance  | DPS               | ×1.2          |

Champs dans `HeroArchetype` :
- `primary_spell_family: StringName` — famille qui bénéficie du bonus (ex: `&"DPS"`, `&"Tank"`)
- `primary_family_bonus: float` — multiplicateur (défaut `1.0` = pas de bonus)

En plus du multiplicateur de famille, certains spells scalent sur les stats du héros
(appliqué dans les cast handlers de `hero.gd`, pas dans SpellLibrary) :

| Type de spell                  | Bonus stats héros           |
|--------------------------------|-----------------------------|
| DPS actifs à dégâts directs    | `+ attack_damage × 0.3`     |
| Heal actifs                    | `+ max_health × 0.05`       |
| Utilitaires / passifs / DoT    | Aucun (multiplicateur seul) |

**Règle d'implémentation** (voir aussi CLAUDE.md) :
- Spells à dégâts directs → `get_value(spell, "damage", -1, self) + attack_damage * 0.3`
- Spells de soin → `get_value(spell, "heal_amount", -1, self) + max_health * 0.05`
- Tout le reste → `get_value(spell, key, -1, self)` pour le bonus famille, sans stat bonus

Les descriptions affichées dans l'UI (`LevelUpScreen`, `SpellBar`) n'incluent PAS le bonus stats —
elles montrent la valeur "pure" du spell via `get_value` sans hero. Intentionnel.

---

## Stats ennemi (référence balance)

Ces valeurs sont dans `enemy.gd` (exports modifiables via WaveSpawner) :

| Stat              | Valeur par défaut |
|-------------------|------------------:|
| PV max            | 10.0              |
| Dégâts ATK        | 3.0               |
| Cooldown ATK      | 1.0 s             |
| Vitesse déplac.   | 80.0              |
| Portée ATK        | 20 px             |
| Rayon aggro       | 150 px            |
| Récompense or     | 5                 |
| Récompense XP     | 10.0              |
