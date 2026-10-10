# Spellbook — Source de vérité

⚠️ Ce fichier est désormais la SOURCE DE VÉRITÉ pour tous les spells.
Toute modification de valeur se fait ICI, puis on demande une
resynchronisation des .tres correspondants. Ne jamais éditer un .tres
directement pour une valeur listée ici.

(Création initiale : valeurs extraites du code existant le 2026-06-19.)

---

## DPS

### dps_fireball — Fireball
- **Type :** Actif — slot 1 (câblé)
- **Description :** `Projectile infligeant {value} dégâts.`
- **cast_range :** `0.0` (projectile, portée illimitée)
- **base_values :**
  - `damage` : 25.0
  - `speed` : 400.0
  - `cooldown` : 2.0
- **Notes (implémenté) :** `hero.gd._cast_fireball()` instancie `fireball.tscn` à la position
  du héros, dans la direction `visual.rotation`. `fireball.gd` lit `damage` et `speed` via
  `SpellLibrary.get_value()` dans `_ready()`. Le projectile avance en ligne droite, se détruit
  hors écran ou au premier contact ennemi/unité (`take_damage(_damage, caster_player_id)`).
  Le cooldown est géré par `_spell_timers[0]` dans `hero.gd`.

---

### dps_chain_lightning — Chain Lightning
- **Type :** Actif (câblé Phase 13.2)
- **Description :** `Frappe un ennemi pour {value} dégâts et rebondit sur les ennemis proches.`
- **cast_range :** `200.0`
- **base_values :**
  - `damage` : 20.0
  - `cooldown` : 2.5
  - `chain_count` : 2.0
  - `chain_range` : 150.0
  - `damage_falloff` : 0.65
- **Scaling :** seul `damage` scale avec le rang. `chain_count`, `chain_range`, `damage_falloff` fixes.
- **Notes (implémenté Phase 13.2) :** Trouve l'ennemi le plus proche dans `cast_range`. Construit
  une liste de cibles (rebonds successifs : ennemi le plus proche dans `chain_range`, sans répétition).
  Dégâts : `damage * falloff^i` (i=0 pour la cible initiale, pas de falloff). Visuel : segments
  bleu électrique (`draw_line`, 3px) qui s'estompent en 0.3s via Tween.

---

### dps_fire_pit — Puit de Feu
- **Type :** Actif, zone posée (câblé Phase 13.3)
- **Description :** `Zone de feu infligeant {value} dégâts/s pendant 4s.`
- **cast_range :** `300.0`
- **base_values :**
  - `damage_per_tick` : 8.0
  - `radius` : 70.0
  - `duration` : 4.0
  - `cooldown` : 10.0
- **Scaling :** seul `damage_per_tick` scale avec le rang. `radius`, `duration`, `cast_range` fixes.
- **Notes (implémenté Phase 13.3) :** Zone posée via smartcast. `tick_interval = 1.0s`.
  Cible `enemies + player_units`. Visuel : cercle rouge-orangé pulsant `Color(1.0, 0.4, 0.1, 0.35)`.
  `take_damage(damage_per_tick, player_id)` à chaque tick (déclenche le tracking de stats via enemy.gd).

---

### dps_execute — Execute
- **Type :** Actif (câblé Phase 13.4)
- **Description :** `Inflige {value} dégâts. Triple si la cible a moins de 15% de PV.`
- **cast_range :** `120.0`
- **base_values :**
  - `damage` : 15.0
  - `execute_multiplier` : 3.0
  - `execute_threshold` : 0.15
  - `cooldown` : 6.0
- **Scaling :** seul `damage` scale avec le rang. `execute_multiplier` et `execute_threshold` fixes
  (lus via `spell.base_values[key]` directement, pas `SpellLibrary.get_value()`).
- **Notes (implémenté Phase 13.4) :** Effet instantané sur l'ennemi le plus proche dans `cast_range`.
  Pas de projectile. Flash rouge intense sur la cible (`Color(2.0, 0.1, 0.1)` → WHITE en 0.2s).

---

## Tank

### tank_iron_skin — Iron Skin
- **Type :** Passif (câblé)
- **Description :** `Réduit les dégâts reçus de {value}%.`
- **cast_range :** `0.0` (passif, pas de cast)
- **base_values :**
  - `damage_reduction` : 0.10
- **Notes (implémenté) :** `hero._apply_passive_bonuses()` ajoute la valeur à `hero.armor`
  (`armor += SpellLibrary.get_value(spell, "damage_reduction")`). `hero.take_damage()` applique
  ensuite `amount = maxf(amount * (1.0 - armor), 0.0)`. L'armor totale cumule la valeur de base
  de l'archétype (ex. 20% Tank) + ce bonus passif. Resetté à chaque `_recalculate_base_stats()`.

---

### tank_stun_field — Champ de Stun
- **Type :** Actif, zone posée (câblé Phase 14.3)
- **Description :** `Zone qui paralyse les ennemis pendant {value}s.`
- **cast_range :** `250.0`
- **base_values :**
  - `stun_duration` : 1.5
  - `radius` : 100.0
  - `cooldown` : 14.0
- **Scaling :** `stun_duration` scale avec le rang. `radius` et `cast_range` fixes.
- **Notes (implémenté Phase 14.3) :** Zone posée via smartcast (même système que Slow Field/Fire Pit).
  Zone PERSISTENT durée 0.1s, tick_interval 0.05s — quasi-instantanée, un seul tick garanti.
  Applique `"stun"` via `status_manager` pour `stun_duration` secondes.
  Visuel : cercle violet `Color(0.6, 0.2, 1.0, 0.4)`.

---

### tank_charge — Charge
- **Type :** Actif (câblé Phase 14.2)
- **Description :** `Fonce en avant sur {value}px, repousse les ennemis touchés.`
- **cast_range :** `0.0` (directionnel, pas de cible à vérifier)
- **base_values :**
  - `charge_distance` : 200.0
  - `knockback_force` : 350.0
  - `damage` : 10.0
  - `radius` : 80.0
  - `cooldown` : 7.0
- **Scaling :** `damage` et `knockback_force` scalent avec le rang. `charge_distance` et `radius` fixes.
- **Notes (implémenté Phase 14.2) :** Le héros se déplace dans la direction de `visual.rotation`.
  Invulnérabilité temporaire (`armor = 1.0`) pendant 0.15s via Tween. À l'impact : dégâts + knockback
  (`apply_knockback(charge_dir, kbf)`) sur tous dans `radius`. Trail de sillage : 3 copies semi-transparentes
  du Visual qui fadent en 0.2s.

---

### tank_taunt — Taunt
- **Type :** Actif (câblé Phase 14.1)
- **Description :** `Force les ennemis dans un rayon de {value}px à attaquer le héros et réduit leurs dégâts de 30% pendant 4s.`
- **cast_range :** `0.0` (zone centrée sur le héros)
- **base_values :**
  - `radius` : 250.0
  - `duration` : 4.0
  - `attack_debuff` : 0.30
  - `cooldown` : 8.0
- **Scaling :** `radius` et `duration` fixes. `attack_debuff` scale avec le rang.
- **Notes (implémenté Phase 14.1) :** Applique statut `"taunt"` (durée, valeur 1.0) et `"attack_debuff"`
  (durée, valeur debuff) sur tous les ennemis dans `radius`. `"taunt"` override le movement en
  BaseUnit._physics_process (force ciblage du héros). `"attack_debuff"` réduit les dégâts dans
  _on_attack_timer_timeout. Flash doré sur le héros au cast.

---

## Heal

### heal_flash_heal — Flash Heal
- **Type :** Actif (câblé Phase 15.1)
- **Description :** `Soigne immédiatement le héros de {value} PV.`
- **cast_range :** `0.0` (instantané sur soi)
- **base_values :**
  - `heal_amount` : 25.0
  - `cooldown` : 5.0
- **Scaling :** `heal_amount` scale avec le rang.
- **Notes (implémenté Phase 15.1) :** Soin = `get_value(heal_amount, -1, self) + max_health * 0.05`,
  clampé à `max_health`. Flash vert `Color(0.3, 1.0, 0.3)` → WHITE en 0.3s sur `$Visual`.

---

### heal_sanctuary — Sanctuary
- **Type :** Actif, zone posée (câblé Phase 15.2)
- **Description :** `Zone qui soigne le héros de {value} PV/s pendant 5s.`
- **cast_range :** `250.0`
- **base_values :**
  - `heal_per_tick` : 8.0
  - `radius` : 90.0
  - `duration` : 5.0
  - `cooldown` : 14.0
- **Scaling :** `heal_per_tick` scale avec le rang. `radius`, `duration`, `cast_range` fixes.
- **Notes (implémenté Phase 15.2) :** Zone posée via smartcast. `tick_interval = 1.0s`.
  Cible `[&"hero"]` + filtre `player_id` dans le Callable (soigne uniquement le héros allié).
  Soin clampé à `max_health`. Visuel : cercle vert pulsant `Color(0.2, 0.9, 0.3, 0.3)`.

---

### heal_life_drain — Vol de Vie
- **Type :** Actif (câblé Phase 15.3)
- **Description :** `Draine {value} PV répartis sur tous les ennemis proches.`
- **cast_range :** `0.0` (zone centrée sur le héros, guard interne)
- **base_values :**
  - `total_damage` : 30.0
  - `radius` : 150.0
  - `cooldown` : 8.0
- **Scaling :** `total_damage` scale avec le rang. `radius` fixe.
- **Notes (implémenté Phase 15.3) :** `damage_per_enemy = total_damage / nb_enemies` (min 1).
  Soin héros = `total_damage + max_health * 0.05`, clampé à `max_health`.
  Si aucun ennemi dans radius → cooldown non consommé. Flash violet sur ennemis, vert sur héros.
  Lignes violettes `Line2D` des ennemis vers le héros, fade en 0.4s.

---

### heal_retribution_shield — Bouclier de Rétribution
- **Type :** Actif (câblé Phase 15.4)
- **Description :** `Absorbe jusqu'à {value} dégâts, puis explose en AoE.`
- **cast_range :** `0.0` (instantané sur soi)
- **base_values :**
  - `shield_amount` : 40.0
  - `explosion_radius` : 120.0
  - `cooldown` : 12.0
- **Scaling :** `shield_amount` scale avec le rang. `explosion_radius` fixe.
- **Notes (implémenté Phase 15.4) :** Applique `"shield"` via status_manager (4s max).
  `_shield_accumulated` track les dégâts absorbés. Explosion sur bouclier épuisé ou timer 4s :
  AoE `_shield_accumulated` dégâts dans `explosion_radius`. Re-caster pendant qu'actif → explosion
  immédiate puis nouveau bouclier. `_retribution_radius` stocké au cast (pas au rang actuel).

---

## Assist

Famille des **passifs d'équipe** : un sort Assist passif profite à tous les
héros de l'équipe, pas seulement à celui qui l'a équipé. Voir la section
« Passifs d'équipe — cumul » plus bas. (Exception : Slow Field reste un actif.)

### assist_frost_strikes — Frappes Givrantes
- **Type :** Passif d'équipe
- **Description :** `Toutes les 5 auto-attaques, une onde de givre ralentit la cible et les ennemis proches de {value}%.`
- **cast_range :** `0.0` (passif, pas de cast)
- **base_values :**
  - `slow_percent` : 0.30 — **clé cumulée** (règle de cumul d'équipe)
  - `slow_duration` : 2.0
  - `radius` : 70.0
  - `hits_required` : 5 — **fixe** (ne scale pas avec le rang)
  - `slow_cap` : 0.60 — **fixe**, plafond du slow cumulé
- **Notes :**
  - Chaque héros de l'équipe compte ses propres auto-attaques **réussies**. À la
    N-ième, onde de givre centrée sur la cible (cible incluse), puis le compteur
    repart à 0.
  - `slow_percent` = valeur cumulée de l'équipe, plafonnée à `slow_cap`.
    `slow_duration` et `radius` = ceux de la meilleure copie de l'équipe.
  - Le slow **ne s'additionne jamais** sur un même ennemi : si plusieurs ondes
    (ou un Slow Field) le touchent, c'est le slow le plus fort qui s'applique
    (règle générale des statuts non cumulables).

---

### assist_slow_field — Slow Field
- **Type :** Actif, zone posée (câblé Phase 12)
- **Description :** `Crée une zone qui ralentit les ennemis de {value}%.`
- **cast_range :** `300.0`
- **base_values :**
  - `slow_percent` : 0.40
  - `radius` : 120.0
  - `duration` : 6.0
  - `cooldown` : 12.0
- **Notes (implémenté) :** `hero.gd._cast_slow_field()` utilise `ZoneFactory.spawn_persistent_zone()`
  (tick toutes les 0.5s, slow durée 0.6s > tick interval pour éviter le clignotement).
  Zone posée via smartcast (Phase 13.1). Visuel : cercle bleu pulsant.
  Le slow applique `status_manager.apply_status(&"slow", 0.6, slow_percent, player_id)` sur
  chaque corps dans la zone (groupe `enemies` ou `player_units`).

---

### assist_gold_rush — Gold Rush
- **Type :** Passif d'équipe
- **Description :** `Augmente l'or gagné par l'équipe de {value}%.`
- **cast_range :** `0.0` (passif, pas de cast)
- **base_values :**
  - `gold_bonus_percent` : 0.20 — **clé cumulée** (règle de cumul d'équipe)
- **Notes :**
  - S'applique à tout l'or **gagné** par chaque joueur de l'équipe (income passif
    + kills), pas aux dépenses.
  - Les fractions d'or sont conservées d'un gain à l'autre (pas de perte d'arrondi).
  - Le HUD affiche l'income passif bonus inclus.

---

## Fortify

### fortify_base_shield — Base Shield
- **Type :** Passif
- **Description :** `Réduit les dégâts subis par la base de {value}%.`
- **cast_range :** `0.0` (passif, pas de cast)
- **base_values :**
  - `base_damage_reduction` : 0.05
- **Notes :** Non implémenté.

---

### fortify_reinforced_walls — Reinforced Walls
- **Type :** Passif
- **Description :** `Augmente les PV max de la base de {value}.`
- **cast_range :** `0.0` (passif, pas de cast)
- **base_values :**
  - `base_max_health_bonus` : 5.0
- **Notes :** Non implémenté.

---

## Ultis (pool commun)

### ulti_meteor_strike — Meteor Strike
- **Type :** Ulti actif, zone posée
- **Description :** `Fait s'abattre un météore qui infuge {value} dégâts dans une zone.`
- **cast_range :** `400.0`
- **base_values :**
  - `damage` : 100.0
  - `radius` : 200.0
  - `cooldown` : 30.0
- **Notes :** Non implémenté.

---

### ulti_mass_heal — Mass Heal
- **Type :** Ulti actif
- **Description :** `Soigne immédiatement le héros et la base de {value} PV.`
- **cast_range :** `0.0` (global)
- **base_values :**
  - `heal_amount` : 50.0
  - `cooldown` : 45.0
- **Notes :** Non implémenté.

---

## Passifs d'équipe — cumul

Quand plusieurs joueurs d'une même équipe ont le **même** passif d'équipe, sa
**clé cumulée** s'additionne avec décroissance : les copies sont triées de la plus
forte à la plus faible, et chaque copie supplémentaire vaut **moitié moins** que
la précédente.

```
total = 1re × 100% + 2e × 50% + 3e × 25% + 4e × 12.5%
```

Exemple Gold Rush à 0.20 : 1 copie → +20%, 2 → +30%, 3 → +35%, 4 → +37.5%.
Le total ne dépasse jamais 2× la meilleure copie.

- Constante : `TeamState.TEAM_STACK_DECAY = 0.5`.
- Les autres clés (non cumulées) prennent la valeur de la meilleure copie (rang le plus haut).
- Les passifs d'équipe utilisent la **valeur pure** du spell (pas de bonus de famille
  d'archétype) — ils ne dépendent pas du héros qui les porte.
- Des passifs d'équipe **différents** se cumulent normalement entre eux.

## Valeurs fixes

Certaines clés de `base_values` ne scalent pas avec le rang : elles sont lues
directement (`spell.base_values[key]`) au lieu de `SpellLibrary.get_value()`.
Elles sont marquées **fixe** dans les fiches (ex. `execute_threshold`,
`hits_required`, `slow_cap`).

## Scaling — rappel

Formule dans `SpellLibrary.get_value()` (`scripts/autoload/spell_library.gd`) :

```gdscript
const SCALING_PER_LEVEL: float = 0.15

func get_value(spell: SpellData, key: String, at_level: int = -1) -> float:
    var level: int = spell.level if at_level < 0 else at_level
    return spell.base_values[key] * (1 + SCALING_PER_LEVEL * (level - 1))
```

**Exemples rang 1 → rang 2 → rang 3 :**
- Fireball damage : 25.0 → 28.75 → 32.5
- Iron Skin DR : 0.10 → 0.115 → 0.13

**Affichage `{value}` dans descriptions (`format_description`) :**
- Valeur < 1.0 → affichée en % entier (`roundi(value * 100)`) — ex. 0.10 → "10"
- Valeur ≥ 1.0 → affichée à 1 décimale — ex. 25.0 → "25.0"
- Seule la **première clé** de `base_values` est utilisée pour `{value}`.

## Options de cast

### cast_range
`spell.cast_range: float` (défaut `0.0`).
- `0.0` = pas de limite (projectiles, zones centrées sur le héros, passifs).
- `> 0.0` = portée maximale en pixels.

**Règle dans `_try_cast_slot`** : si `cast_range > 0` et que le sort n'est **pas** une zone posée
(`_zone_spell_ids`), on cherche un ennemi/unité dans `cast_range` via `_find_nearest_in_range()`.
Si aucune cible : annulation sans consommer le cooldown.

Les sorts de zone posée (`_zone_spell_ids : [assist_slow_field, dps_fire_pit, tank_stun_field, heal_sanctuary]`) ignorent ce check
— leur position est confirmée par le système smartcast (Phase 13.1).

### Smartcast (Phase 13.1)
Géré par l'autoload `GameSettings` (`scripts/autoload/game_settings.gd`).
- `GameSettings.smartcast: bool` (défaut `true`), persiste dans `user://settings.cfg`.
- **Souris + smartcast ON** : zone posée immédiatement sous la souris (clampée à `cast_range`).
- **Souris + smartcast OFF** : première pression → indicateur visuel suit la souris → deuxième
  pression sur le même slot → confirme. Echap ou autre slot → annule sans cooldown.
- **Manette** : toujours sans smartcast, indépendamment du réglage. Première pression → indicateur
  centré sur le héros → stick droit déplace l'indicateur (clampé à `cast_range`) → même bouton
  pour confirmer. `p2_modifier` (R2) pour annuler.
