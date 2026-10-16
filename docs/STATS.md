# Stats héros — Source de vérité

⚠️ Ce fichier est désormais la SOURCE DE VÉRITÉ pour les stats des archétypes de héros.
Toute modification de valeur se fait ICI, puis on demande une resynchronisation des
.tres correspondants dans `resources/heroes/`. Ne jamais éditer un .tres directement
pour une valeur listée ici.

(Création initiale : valeurs extraites du code existant le 2026-06-19. Phase 9 déjà faite.)

---

## Stats de base (niveau 1)

| Stat              | Tank  | Bruiser | Distance | Moine  |
|-------------------|------:|--------:|---------:|-------:|
| PV max            | 80    | 50      | 35       | 40     |
| Armure            | 20 %  | 10 %    | 0 %      | 5 %    |
| Dégâts ATK        | 5.0   | 6.0     | 8.0      | 5.0    |
| Vitesse d'attaque | 0.8/s | 1.0/s   | 1.3/s    | 1.0/s  |
| Vitesse déplac.   | 90    | 105     | 115      | 110    |
| Portée ATK        | 60 px | 60 px   | 150 px   | 150 px |

Moine (2026-10-16) : 4e archétype, **soutien à distance** — boules magiques violettes,
peu de dégâts, renforce les sorts d'équipe et les tours (§ Bonus d'archétype) et
accélère les attaques autour de lui (§ Passifs d'archétype). Sprite : moine HAS
(`castle/monk`, celui de Frère Reuf). Valeurs de départ, à équilibrer en test.

---

## Présentation (écran de sélection du héros)

Textes de la carte de chaque héros : `description` (accroche), `strengths` (forces, en vert)
et `weaknesses` (faiblesses, en rouge). La ligne « Sorts <famille> renforcés (+X %) » est
ajoutée automatiquement aux forces depuis le bonus de famille (§ Bonus d'archétype). Les
stats chiffrées ne sont visibles que dans l'infobulle « ? » de la carte.

| Archétype | Accroche | Forces | Faiblesses |
|-----------|----------|--------|------------|
| Tank | Tient la ligne face aux vagues. | Très résistant · Balayage : frappe aussi les monstres autour de sa cible | Peu de dégâts · Lent |
| Bruiser | Combattant polyvalent, taillé pour le duel. | Bon équilibre attaque / résistance · Ses dégâts progressent vite | Corps à corps · Ni très solide, ni très puissant |
| Distance | Gros dégâts depuis l'arrière. | Meilleurs dégâts et grande portée · Le plus rapide | Très fragile · Doit garder ses distances |
| Moine | Soutien : renforce son équipe et ses tours. | Accélère les attaques des héros proches · Attaque à distance | Peu de dégâts · Fragile |

---

## Passifs d'archétype

Chaque archétype peut avoir un passif propre, inné (pas un spell, pas de slot).
Champs dans `HeroArchetype` (groupe "Passif d'archétype").

| Archétype | Passif | Valeurs |
|-----------|--------|---------|
| Tank | **Balayage** : chaque auto-attaque touche aussi les monstres proches de la cible, à `cleave_ratio` des dégâts | `cleave_ratio` 0.5, `cleave_radius` 50 px |
| Bruiser | **Vol de vie** (2026-10-16) : chaque auto-attaque rend `lifesteal` des dégâts infligés en PV (s'ajoute au statut de Frénésie) | `lifesteal` 0.10 |
| Distance | — | |
| Moine | **Aura de célérité** : les héros alliés dans sa portée d'attaque (lui compris) gagnent `aura_attack_speed` de vitesse d'attaque. Pas de cumul entre deux Moines (le plus fort) ; s'additionne aux buffs de statut (Cri de Guerre…) | `aura_attack_speed` 0.10, rayon = portée d'attaque (150 px) |

Rééquilibrage 2026-10 (retour de test) : le Tank (3.2 DPS) mettait ~19 s à tuer la
vague 1 et perdait plus de PV que le Bruiser malgré sa résistance → ATK 4 → **5** +
Balayage. Identités : Tank = tient la ligne face aux groupes, Bruiser = duel (focus),
Distance = gros DPS fragile.

Le Balayage ne déclenche ni vol de vie ni Frappes Givrantes (seulement le coup principal),
et ne touche que la lane du héros (`get_lane_hostiles()`).

---

## Scaling par niveau (+X par niveau gagné)

| Stat               | Tank  | Bruiser | Distance | Moine |
|--------------------|------:|--------:|---------:|------:|
| PV max             | +8.0  | +4.0    | +3.0     | +3.5  |
| Armure             | +1 %  | +0.5 %  | +0.5 %   | +0.5 % |
| Dégâts ATK         | +0.5  | +0.9    | +1.0     | +0.6  |
| Vitesse d'attaque  | +0.02 | +0.03   | +0.04    | +0.02 |
| Vitesse déplac.    | —     | —       | —        | —     |
| Portée ATK         | —     | —       | —        | —     |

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

| Archétype | Familles      | Multiplicateur |
|-----------|---------------|---------------|
| Tank      | Tank          | ×1.1          |
| Bruiser   | Tank **et** DPS | ×1.05 chacune |
| Distance  | DPS           | ×1.1          |
| Moine     | Assist **et** Fortify | ×1.15 chacune |

Moine : le bonus Assist s'applique aussi aux **passifs d'équipe** (chaque copie est
multipliée par le bonus de celui qui l'a équipée, avant le cumul et les plafonds) et aux
**ultis d'équipe** (Cri de Guerre, Appel de la Horde, Ruée vers l'Or : bonus du lanceur).
Valeurs à surveiller en test (fort en 2v2+, faible seul).

Rééquilibrage 2026-10-16 (retour de test) : bonus du Distance trop fort (×1.2), celui du
Bruiser trop faible (×1.1 DPS seul) → ×1.1 / ×1.05 + ×1.05 / ×1.1, et vol de vie pour le
Bruiser (§ Passifs d'archétype).

Champ dans `HeroArchetype` :
- `family_bonuses: Dictionary` — famille (`&"DPS"`, `&"Tank"`…) → multiplicateur ; une
  famille absente = ×1.0. Lu par `HeroArchetype.get_family_bonus(family)`.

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
