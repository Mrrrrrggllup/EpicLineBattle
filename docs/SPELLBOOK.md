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
  - `max_range` : 600.0 — **fixe** (distance parcourue max ; ajouté après le test n°1 :
    la boule de feu pouvait atteindre la ligne adverse)
  - `cooldown` : 2.0
- **Notes (implémenté) :** `hero.gd._cast_fireball()` fait apparaître la boule de feu via
  `TeamLine.spawn_unit` (répliquée en ligne), dans la direction `visual.rotation`. Elle
  avance en ligne droite et se détruit au premier contact ennemi/unité, après
  `max_range`, ou si elle sort de sa ligne.
- **% PV max (2026-10-16, retour de test : sorts mono-cible trop faibles en fin de partie) :**
  `target_max_health_ratio` : 0.05 — **fixe**. Dégâts à l'impact = `damage` (bonus famille)
  + `attack_damage * 0.3` + **5 % des PV max de la cible**. Ne touche que des monstres
  (aucun sort ne vise un héros : pas de combat entre héros).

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
- **Scaling :** `damage` scale avec le rang ; `chain_count` gagne +1 tous les deux rangs
  (`SpellLibrary.STEP_KEYS`) ; `chain_range`, `damage_falloff` fixes.
- **Rebonds par rang (2026-10-16, retour de test : ne scalait pas assez) :** +1 rebond tous
  les deux rangs → rebonds = `chain_count` + floor((rang - 1) / 2) : 2 au rang 1, 3 au rang 3,
  4 au rang 5… Visuel qui grossit avec le rang : trait de l'éclair 3 px + 0.5 px / rang
  (plafond 6 px), éclat d'impact +10 % / rang (plafond ×1.5).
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
  - `damage_per_tick` : 6.0 (8.0 avant le 2026-10-16)
  - `radius` : 70.0 — **fixe**
  - `duration` : 4.0 — **fixe**
  - `cooldown` : 10.0
- **Scaling :** seul `damage_per_tick` scale avec le rang. `radius`, `duration`, `cast_range` fixes.
  (Bug corrigé le 2026-10-16 : le rayon et la durée prenaient eux aussi +15 % / rang — au
  rang 5, ×2.6 de dégâts par cible sur ×2.6 de surface.)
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
- **% PV manquants (2026-10-16, retour de test : sorts mono-cible trop faibles en fin de
  partie) :** `missing_health_ratio` : 0.15 — **fixe**. Dégâts = (`damage` (bonus famille)
  + `attack_damage * 0.3` + **15 % des PV manquants** de la cible), ×`execute_multiplier`
  si la cible est sous `execute_threshold`.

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
- **Description :** `Zone qui soigne les héros alliés de {value} PV/s pendant 5s.`
- **cast_range :** `250.0`
- **base_values :**
  - `heal_per_tick` : 8.0
  - `radius` : 90.0
  - `duration` : 5.0
  - `cooldown` : 14.0
- **Scaling :** `heal_per_tick` scale avec le rang. `radius`, `duration`, `cast_range` fixes.
- **Notes (implémenté Phase 15.2) :** Zone posée via smartcast. `tick_interval = 1.0s`.
  Soigne **tous les héros de l'équipe** dans la zone (retour du test n°1 : avant, le
  lanceur seulement). Soin par tick = `heal_per_tick` (bonus famille du lanceur) +
  5 % des PV max **du héros soigné** (comme la Fontaine de Vie) ; soins crédités au
  lanceur dans les stats de fin. Visuel : cercle vert pulsant `Color(0.2, 0.9, 0.3, 0.3)`.

---

### heal_life_drain — Vol de Vie
- **Type :** Actif (câblé Phase 15.3)
- **Description :** `Draine les ennemis proches (6 max) : soigne de {value} PV par ennemi drainé.`
- **cast_range :** `0.0` (zone centrée sur le héros, guard interne)
- **base_values :**
  - `heal_per_target` : 7.0
  - `damage_per_target` : 6.0
  - `radius` : 150.0 — **fixe**
  - `max_targets` : 6 — **fixe**
  - `cooldown` : 10.0 — **fixe**
- **Logique (refonte 2026-10) :** le soin dépend du **nombre d'ennemis drainés** pour
  rester cohérent avec Flash Heal : faible contre 1 ennemi, supérieur à Flash Heal à
  partir de ~4 ennemis. Avant : soin fixe (20 + 5%) quel que soit le nombre de cibles →
  meilleur que Flash Heal même contre un seul ennemi, en faisant des dégâts en plus.
  - Cibles : les `max_targets` ennemis les plus proches dans `radius`.
  - Chaque cible prend `damage_per_target` (bonus famille).
  - Soin héros = `heal_per_target × nb_cibles + max_health * 0.05` (règle soin actif).
  - Exemple Bruiser (50 PV) : 1 cible → 9.5 ; 4 → 30.5 ; 6+ → 44.5 (Flash Heal : 27.5).
- **Notes :** si aucun ennemi dans radius → cooldown non consommé. Flash violet sur
  ennemis, vert sur héros. Lignes violettes `Line2D` des ennemis vers le héros, fade 0.4s.

---

### heal_retribution_shield — Bouclier de Rétribution
- **Type :** Actif (câblé Phase 15.4)
- **Description :** `Absorbe jusqu'à {value} dégâts, puis explose : les dégâts absorbés sont répartis entre les ennemis proches.`
- **cast_range :** `0.0` (instantané sur soi)
- **base_values :**
  - `shield_amount` : 25.0 (était 40 — rééquilibrage 2026-10 : tankait tout)
  - `explosion_radius` : 120.0
  - `cooldown` : 12.0 — **fixe**
- **Scaling :** `shield_amount` scale avec le rang. `explosion_radius` fixe.
- **Notes (implémenté Phase 15.4) :** Applique `"shield"` via status_manager (4s max).
  `_shield_accumulated` track les dégâts absorbés. Explosion sur bouclier épuisé ou timer 4s :
  `_shield_accumulated` dégâts **répartis** entre les ennemis dans `explosion_radius`
  (rééquilibrage 2026-10 : avant, chaque ennemi prenait la totalité → one-shot de zone).
  Re-caster pendant qu'actif → explosion immédiate puis nouveau bouclier.
  `_retribution_radius` stocké au cast (pas au rang actuel).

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
  - `gold_bonus_percent` : 0.10 — **clé cumulée** (règle de cumul d'équipe) ; 0.20 avant
    le test n°1 (trop fort : ~+48 % avec 2 copies de rang 5, income compris)
  - `gold_bonus_cap` : 0.25 — **fixe** : plafond du bonus cumulé de l'équipe
- **Notes :**
  - S'applique à tout l'or **gagné** par chaque joueur de l'équipe (income passif
    + kills), pas aux dépenses. Bonus d'équipe = min(cumul des copies, plafond de la
    meilleure copie).
  - Les fractions d'or sont conservées d'un gain à l'autre (pas de perte d'arrondi).
  - Le HUD affiche l'income passif bonus inclus.

---

## Fortify

Famille des **tours de défense** (refonte 2026-10 : remplace Base Shield et
Reinforced Walls, inutilisables en l'état).

Règles communes des tours :
- Posées par un sort, comme une zone (smartcast / indicateur, `cast_range`).
  Ne coûtent pas d'or.
- **1 tour par type** maximum : reposer remplace l'ancienne. (Évolution prévue : +1
  tour via une amélioration de spell débloquée en montant de rang.)
- **Placement** limité aux **2/3 de la lane côté base** (x ≥ `LANE_WIDTH / 3` ; avant le
  test n°1 : la moitié). La zone autorisée est affichée (voile vert) pendant le
  placement. Hors zone : fantôme de placement **rouge**, pose refusée, pas de cooldown
  (pas de recalage automatique au bord). En smartcast : bref cercle rouge + la zone
  autorisée s'affiche un instant, rien n'est posé.
- **Durée de vie** limitée + **PV** : les monstres (vague et envoyés) attaquent les
  tours à portée. Priorité de ciblage des monstres : héros > tour > base.
- Ne bloquent pas le passage. Valeurs : rang + bonus de famille, **pas** d'ATK du héros.
- Repère d'équilibrage : une tour ≈ 50% du DPS d'auto-attaque d'un héros
  (héros : ~3 à 10 DPS selon l'archétype).

### fortify_archer_tower — Tour d'Archer
- **Type :** Actif, tour (dégâts)
- **Description :** `Pose une tour qui tire sur l'ennemi le plus proche ({value} dégâts par tir).`
- **cast_range :** `250.0`
- **base_values :**
  - `damage` : 4.0
  - `attack_interval` : 1.0 — **fixe**
  - `range` : 220.0
  - `tower_health` : 60.0
  - `duration` : 40.0
  - `cooldown` : 18.0 — **fixe**

---

### fortify_frost_tower — Tour de Givre
- **Type :** Actif, tour (effet)
- **Description :** `Pose une tour qui ralentit de {value}% les ennemis autour d'elle à chaque impulsion.`
- **cast_range :** `250.0`
- **base_values :**
  - `slow_percent` : 0.30
  - `pulse_interval` : 2.0 — **fixe**
  - `slow_duration` : 2.2 (légèrement > `pulse_interval` → slow continu)
  - `range` : 140.0
  - `tower_health` : 50.0
  - `duration` : 40.0
  - `cooldown` : 18.0 — **fixe**
- **Notes :** statut `slow` (non cumulable : le plus fort gagne avec Slow Field / Frappes
  Givrantes).

---

### fortify_breach_tower — Tour de Brèche
- **Type :** Actif, tour (effet)
- **Description :** `Pose une tour : les ennemis dans sa zone subissent {value}% de dégâts en plus.`
- **cast_range :** `250.0`
- **base_values :**
  - `vulnerability` : 0.25
  - `range` : 130.0
  - `tower_health` : 50.0
  - `duration` : 35.0
  - `cooldown` : 20.0 — **fixe**
- **Notes :** nouveau statut `vulnerable` sur les monstres : `BaseUnit.take_damage()`
  multiplie les dégâts reçus par `(1 + valeur)` — toutes sources (héros, sorts, tours).
  Réappliqué toutes les 0.5s (durée 0.6s) tant que l'ennemi est dans la zone.

---

### fortify_master_builder — Maître Bâtisseur
- **Type :** Passif
- **Description :** `Vos tours ont {value}% de PV et de durée en plus, et la base gagne des PV max.`
- **cast_range :** `0.0` (passif)
- **base_values :**
  - `tower_bonus` : 0.30 (PV et durée des tours du joueur) — progresse avec le rang
  - `base_health_bonus` : 3.0 — **fixe** (PV max de la base ; les PV entiers se prêtent mal
    au +15%/rang : +1 PV tous les 2 rangs seulement. Le rang ne fait progresser que les tours.)
- **Notes :** `tower_bonus` = passif **personnel** (tours du joueur qui l'a équipé).
  `base_health_bonus` = la base est commune à l'équipe → cumul d'équipe (règle des 50%).
  Les PV max gagnés sont aussi ajoutés aux PV courants de la base.

---

## Évolutions (rang 5)

Décidé le 2026-10-16 (retours de test : sorts mono-cible frustrants en fin de partie,
passifs peu amusants). Quand un sort (actif ou passif, **pas les ultis**) atteint le
**rang 5**, un écran propose **2 évolutions** ; le choix est définitif et s'ajoute au sort
(il garde ses valeurs et son scaling). Données : `scripts/core/spell_evolutions.gd`
(`SpellEvolutions.DATA`, à tenir à jour avec ce tableau), choix enregistré dans
`SpellData.evolution` et synchronisé en ligne avec le grimoire.

- **Valeurs** (`mult` / `add`) : appliquées par `SpellLibrary.get_value()` après le rang
  (et avant le bonus de famille), y compris sur les clés fixes.
- **Effets** (`params`) : codés dans le sort. Les valeurs « dégâts » des effets suivent
  le rang et le bonus de famille comme les dégâts du sort (`SpellEvolutions.scaled`).
- **Passifs d'équipe** (Frappes Givrantes, Ruée vers l'Or) : l'évolution choisie par un
  joueur s'applique à **toute l'équipe** ; deux évolutions différentes (deux joueurs) se
  cumulent.

### DPS

| Sort | Évolution A | Évolution B |
|---|---|---|
| Boule de feu | **Éclatement** (`fireball_burst`) : à l'impact, éclats sur les **5** monstres les plus proches (≤ 120 px) pour **30 %** des dégâts | **Perforante** (`fireball_pierce`) : traverse jusqu'à **3** monstres |
| Exécution | **Moisson** (`execute_harvest`) : si elle tue, **50 %** des dégâts aux monstres à ≤ 100 px | **Enchaînement** (`execute_chain`) : si elle tue, recharge réduite à **0.5 s** |
| Chain Lightning | **Surcharge** (`chain_overload`) : `chain_count` **+2** | **Paralysie** (`chain_paralysis`) : chaque cible est étourdie **0.5 s** |
| Puits de Feu | **Brasier** (`firepit_blaze`) : `radius` **×1.4** | **Brûlure** (`firepit_burn`) : les monstres continuent de brûler **3 s** après être sortis (mêmes dégâts / s) |

### Tank

| Sort | Évolution A | Évolution B |
|---|---|---|
| Champ de Stun | **Onde de choc** (`stun_shock`) : **20** dégâts à l'impact (+30 % de l'attaque) | **Prison** (`stun_prison`) : la zone reste **3 s** et étourdit les monstres qui y entrent (une fois chacun) |
| Charge | **Fracas** (`charge_crash`) : étourdit les monstres touchés **0.75 s** | **Élan** (`charge_momentum`) : une 2e charge est possible dans les **3 s** (la recharge part après) |
| Taunt | **Riposte** (`taunt_riposte`) : pendant la provocation, **30 %** des dégâts subis renvoyés au monstre le plus proche | **Rempart** (`taunt_rampart`) : pendant la provocation, **−30 %** de dégâts subis |
| Peau de fer *(passif)* | **Épines** (`ironskin_thorns`) : **20 %** des dégâts subis renvoyés au monstre le plus proche (≤ 90 px) | **Dos au mur** (`ironskin_last_stand`) : sous **30 %** de PV, la réduction de dégâts compte double |

### Heal

| Sort | Évolution A | Évolution B |
|---|---|---|
| Soin rapide | **Rémanence** (`flash_lingering`) : + **50 %** du soin rendu en plus sur **4 s** | **Partage** (`flash_share`) : soigne aussi les héros alliés à ≤ 200 px de **50 %** |
| Sanctuaire | **Consécration** (`sanctuary_consecration`) : les monstres dans la zone subissent **+20 %** de dégâts | **Bénédiction** (`sanctuary_blessing`) : les héros alliés dans la zone gagnent **+20 %** de vitesse d'attaque |
| Vol de Vie | **Sangsue** (`drain_leech`) : `max_targets` **+4** (10 cibles) | **Surplus** (`drain_surplus`) : le soin au-delà des PV max devient un bouclier (**6 s**) |
| Bouclier de Rétribution | **Cuirasse** (`retribution_armor`) : `shield_amount` **×1.5** | **Nova** (`retribution_nova`) : l'explosion étourdit aussi **1 s** |

### Assist

| Sort | Évolution A | Évolution B |
|---|---|---|
| Frappes Givrantes *(passif d'équipe)* | **Gel** (`frost_freeze`) : l'onde étourdit **0.5 s** les monstres déjà ralentis | **Rythme** (`frost_rhythm`) : `hits_required` **−2** (toutes les 3 attaques) |
| Ruée vers l'Or *(passif d'équipe)* | **Prime** (`gold_bounty`) : **+1 or** par monstre neutre tué par l'équipe | **Intérêts** (`gold_interest`) : toutes les 20 s, chaque joueur gagne **2 %** de son or (**20** max) |
| Slow Field | **Marécage** (`slow_swamp`) : les monstres dans la zone subissent **+15 %** de dégâts | **Glaciation** (`slow_glaciation`) : `radius` **×1.4**, `duration` **+3 s** |

### Fortify

| Sort | Évolution A | Évolution B |
|---|---|---|
| Tour d'archers | **Garnison** (`archer_garrison`) : **2** tours de ce type en même temps | **Salve** (`archer_volley`) : tire sur **3** cibles |
| Tour de givre | **Garnison** (`frost_tower_garrison`) : **2** tours de ce type en même temps | **Blizzard** (`frost_tower_blizzard`) : `slow_percent` **×1.5** et **5** dégâts par impulsion — ⚠️ **à surveiller** (peut être trop fort) |
| Tour de brèche | **Brèche béante** (`breach_gaping`) : `vulnerability` **+0.15** | **Pillage** (`breach_plunder`) : les monstres neutres tués dans sa zone rapportent **+50 %** d'or |
| Maître bâtisseur *(passif)* | **Réparations** (`builder_repairs`) : vos tours regagnent **2 %** de leurs PV max par seconde | **Architecte** (`builder_architect`) : recharge de vos tours **×0.7** |

Notes : « +X % de dégâts subis » (Marécage, Consécration, Brèche) = statut `vulnerable`,
non cumulable (le plus fort gagne). Les étourdissements sont réduits par la résistance
des Élites, comme les autres.

## Ultis (3 par famille)

Règles générales :
- **Niveau 10** : 1 carte par famille draftée, tirée au hasard parmi les ultis de
  cette famille (3 familles → 3 cartes). **Niveaux 20, 30…** : rank up de l'ulti équipé.
- **Touche** : `R` au clavier, `R1` à la manette (le zoom manette passe sur la croix
  directionnelle haut/bas).
- `family` du `.tres` = famille de l'ulti, `is_ulti = true`.
- Fortify : Muraille, Bastion, Mortier (Phase 20.B) — fiches ci-dessous.
- `cooldown` est **fixe** pour tous les spells (cf. « Valeurs fixes »).

### DPS

#### ulti_meteor_strike — Météore
- **Type :** Ulti actif, zone posée (télégraphiée)
- **Description :** `Un météore s'abat après un court délai et inflige {value} dégâts dans une zone.`
- **cast_range :** `400.0`
- **base_values :**
  - `damage` : 100.0
  - `radius` : 120.0
  - `impact_delay` : 1.0 — **fixe**
  - `cooldown` : 45.0 — **fixe**
- **Notes :** zone `TELEGRAPHED` (cercle + arc de progression visible pendant
  `impact_delay`), puis dégâts `damage + attack_damage * 0.3` à tous les ennemis dans la zone.

---

#### ulti_frenzy — Frénésie
- **Type :** Ulti actif, buff sur soi
- **Description :** `Vitesse d'attaque doublée pendant quelques secondes, et les auto-attaques rendent {value}% des dégâts en PV.`
- **cast_range :** `0.0`
- **base_values :**
  - `lifesteal` : 0.20 (20% des dégâts d'auto-attaque rendus en PV) — 1re clé pour `{value}`
  - `attack_speed_bonus` : 1.0 (+100% → ×2)
  - `duration` : 6.0
  - `cooldown` : 50.0 — **fixe**
- **Notes :** statuts génériques `attack_speed_buff` et `lifesteal` sur le héros (non
  cumulables : le plus fort gagne, réutilisés par Cri de Guerre).

---

#### ulti_burning_ray — Rayon Ardent
- **Type :** Ulti actif, canalisé
- **Description :** `Projette un rayon qui inflige {value} dégâts par seconde aux ennemis traversés.`
- **cast_range :** `0.0`
- **base_values :**
  - `damage_per_second` : 40.0
  - `duration` : 3.0
  - `length` : 400.0
  - `width` : 30.0
  - `cooldown` : 50.0 — **fixe**
- **Notes :** le héros est immobile pendant la canalisation mais peut tourner (souris /
  stick droit) ; le rayon suit la visée. Dégâts par tick de 0.25s :
  `(damage_per_second + attack_damage * 0.3) * 0.25`.

---

### Tank

#### ulti_earthquake — Séisme
- **Type :** Ulti actif, zone autour du héros
- **Description :** `Frappe le sol : {value} dégâts et étourdit les ennemis autour du héros.`
- **cast_range :** `0.0`
- **base_values :**
  - `damage` : 40.0
  - `stun_duration` : 2.0
  - `radius` : 180.0
  - `cooldown` : 50.0 — **fixe**

---

#### ulti_fortress — Forteresse
- **Type :** Ulti actif, buff sur soi + taunt global
- **Description :** `Le héros devient invulnérable pendant {value}s et attire tous les ennemis de sa ligne.`
- **cast_range :** `0.0`
- **base_values :**
  - `duration` : 4.0
  - `cooldown` : 60.0 — **fixe**
- **Notes :** invulnérabilité = statut `invulnerable` (dégâts ignorés dans
  `hero.take_damage()`, pas via `armor`). Taunt appliqué à **tous** les ennemis de la
  lane (`get_lane_hostiles()`), durée = `duration`. Les ennemis qui arrivent après
  le cast ne sont pas taunt.

---

#### ulti_colossus — Colosse
- **Type :** Ulti actif, transformation
- **Description :** `Le héros grandit : +{value}% PV max et ses auto-attaques repoussent les ennemis.`
- **cast_range :** `0.0`
- **base_values :**
  - `health_bonus` : 0.50
  - `knockback_force` : 250.0
  - `duration` : 8.0
  - `size_scale` : 1.5 — **fixe**
  - `cooldown` : 60.0 — **fixe**
- **Notes :** les PV gagnés à l'activation sont ajoutés aux PV courants ; à la fin,
  PV max restaurés et PV courants clampés. Sprite (`HeroVisual`) agrandi ×`size_scale`
  (la hitbox ne change pas). Effet coupé à la mort.

---

### Heal

#### ulti_mass_heal — Soin de Masse
- **Type :** Ulti actif, global équipe
- **Description :** `Soigne tous les héros de l'équipe de {value}% de leurs PV max.`
- **cast_range :** `0.0` (global)
- **base_values :**
  - `heal_percent` : 0.40
  - `cooldown` : 75.0 — **fixe**
- **Notes :** soigne les héros de **toutes les lanes** de l'équipe (pas la base).
  Progression par rang via `heal_percent` (0.40 → 0.46 → 0.52…).
  Évolution prévue : soin de la base comme **effet supplémentaire** (SpellModifier).

---

#### ulti_guardian_angel — Ange Gardien
- **Type :** Ulti actif, buff sur soi
- **Description :** `Pendant {value}s, le héros ne peut pas descendre sous 1 PV.`
- **cast_range :** `0.0`
- **base_values :**
  - `duration` : 6.0
  - `cooldown` : 70.0 — **fixe**
- **Notes :** statut `guardian_angel` ; `hero.take_damage()` clampe les PV à 1 minimum
  tant qu'il est actif (les dégâts sont quand même comptés dans les stats). Héros teinté doré.

---

#### ulti_fountain_of_life — Fontaine de Vie
- **Type :** Ulti actif, zone posée
- **Description :** `Crée une fontaine qui soigne les héros alliés de {value} PV par seconde et blesse les ennemis.`
- **cast_range :** `300.0`
- **base_values :**
  - `heal_per_tick` : 10.0
  - `damage_per_tick` : 10.0
  - `radius` : 130.0
  - `duration` : 8.0
  - `cooldown` : 60.0 — **fixe**
- **Notes :** tick 1s. Soin = `heal_per_tick + max_health * 0.05` (règle soin actif).

---

### Assist

#### ulti_war_cry — Cri de Guerre
- **Type :** Ulti actif, global équipe
- **Description :** `Tous les héros de l'équipe gagnent {value}% de dégâts d'auto-attaque et de vitesse d'attaque.`
- **cast_range :** `0.0` (global)
- **base_values :**
  - `damage_bonus` : 0.30
  - `attack_speed_bonus` : 0.30
  - `duration` : 8.0
  - `cooldown` : 60.0 — **fixe**
- **Notes :** touche les héros vivants de **toutes les lanes** de l'équipe. Statuts
  `damage_buff` (auto-attaques uniquement, pas les sorts) et `attack_speed_buff`
  (partagé avec Frénésie : non cumulables, le plus fort gagne). Valeurs pures
  (effet d'équipe, pas de bonus de famille).

---

#### ulti_horde_call — Appel de la Horde
- **Type :** Ulti actif, global (lanes adverses)
- **Description :** `Les monstres envoyés par ton équipe gagnent {value}% de vitesse et de dégâts, et un bouclier.`
- **cast_range :** `0.0` (global)
- **base_values :**
  - `speed_bonus` : 0.40
  - `damage_bonus` : 0.40
  - `shield_percent` : 0.25 (bouclier = 25% des PV max du monstre)
  - `duration` : 10.0
  - `cooldown` : 60.0 — **fixe**
- **Notes :** cible tous les monstres **envoyés par l'équipe du lanceur**
  (`unit.sender_team_id`) en jeu au moment du cast — en partie réelle ils sont dans
  les lanes adverses. Statuts `speed_buff`, `damage_buff`, `shield` sur l'unité ;
  aura rouge pendant la durée. Les monstres envoyés après le cast ne sont pas buffés.
  En solo, les unités "envoyées" apparaissent dans sa propre lane (fallback de test) :
  ce sont elles qui sont buffées. En survie le joueur n'envoie rien → sans effet.
  Valeurs pures.

---

#### ulti_gold_fever — Ruée vers l'Or
- **Type :** Ulti actif, global équipe
- **Description :** `Pendant {value}s, chaque kill de l'équipe rapporte le double d'or et d'XP.`
- **cast_range :** `0.0` (global)
- **base_values :**
  - `duration` : 15.0
  - `reward_multiplier` : 2.0 — **fixe**
  - `cooldown` : 60.0 — **fixe**
- **Notes :** `TeamState.boost_kill_rewards()` ; `enemy.gd._on_death()` multiplie
  `gold_reward` et `xp_reward`. Concerne les ennemis de vague (les unités envoyées ne
  donnent pas de récompense). Se combine avec Gold Rush (appliqué ensuite dans `add_gold`).
  Recast pendant l'effet : relance la durée, pas de cumul.

---

### Fortify

#### ulti_wall — Muraille
- **Type :** Ulti actif, structure
- **Description :** `Élève une muraille devant la base qui bloque les monstres pendant {value}s.`
- **cast_range :** `0.0` (toujours devant la base de sa lane)
- **base_values :**
  - `duration` : 10.0
  - `wall_radius` : 200.0 — **fixe** (distance du mur devant la base)
  - `cooldown` : 70.0 — **fixe**
- **Notes :** `Wall` (StaticBody2D, layer 5 `wall`) : mur **droit** à `wall_radius` px
  devant la base (côté portail), sur toute la hauteur de la ligne (2026-10-14 : avant, un
  arc autour de la base, peu lisible). Briques de pierre Kenney Tiny Town. Bloque
  physiquement tous les monstres (ajouté au `collision_mask` des `BaseUnit`) ; le
  héros passe à travers. Pas de PV pour l'instant (évolution : murs attaquables). Les
  monstres déjà passés entre le mur et la base ne sont pas repoussés.

---

#### ulti_bastion — Bastion
- **Type :** Ulti actif, buff des tours
- **Description :** `Surcharge vos tours pendant {value}s : 2× plus rapides, portée accrue, invulnérables et durée de vie restaurée.`
- **cast_range :** `0.0`
- **base_values :**
  - `duration` : 10.0
  - `range_bonus` : 0.5 (+50% portée)
  - `attack_speed_multiplier` : 2.0 — **fixe**
  - `cooldown` : 60.0 — **fixe**
- **Notes :** `Tower.overcharge()` sur toutes les tours du joueur (groupe `towers_N`, Mortier
  inclus) : tick ×2, portée ×1.5, invulnérable, durée de vie remise au max et figée
  pendant l'effet. Sans tour posée : pas de cast, pas de cooldown.

---

#### ulti_mortar — Mortier
- **Type :** Ulti actif, tour géante temporaire
- **Description :** `Pose une tour géante qui bombarde la zone : obus de {value} dégâts, impact après un court délai.`
- **cast_range :** `300.0` (placement limité aux 2/3 de la lane côté base, comme les tours)
- **base_values :**
  - `shell_damage` : 30.0
  - `shell_radius` : 70.0
  - `impact_delay` : 1.0 — **fixe**
  - `shot_interval` : 1.5 — **fixe**
  - `range` : 350.0
  - `tower_health` : 150.0
  - `duration` : 15.0
  - `cooldown` : 60.0 — **fixe**
- **Notes :** c'est une `Tower` (attaquable, compte pour Bastion et Maître Bâtisseur).
  Chaque tir vise un ennemi au hasard à portée : zone télégraphiée (comme le Météore) →
  les ennemis qui bougent peuvent esquiver. Valeurs de tour (rang + famille, pas d'ATK).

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
- Bonus d'archétype (2026-10-16, Moine) : chaque copie vaut sa valeur × le bonus de
  famille (Assist) du héros qui l'a équipée, **avant** le tri, le cumul et le plafond.
  Les ultis d'équipe (Cri de Guerre, Appel de la Horde, Ruée vers l'Or) prennent le
  bonus du lanceur (`get_value(…, self)`), sauf leurs clés fixes.
- Les autres clés (non cumulées) prennent la valeur de la meilleure copie (rang le plus haut).
- Les passifs d'équipe utilisent la **valeur pure** du spell (pas de bonus de famille
  d'archétype) — ils ne dépendent pas du héros qui les porte.
- Des passifs d'équipe **différents** se cumulent normalement entre eux.

## Valeurs fixes

Certaines clés de `base_values` ne scalent pas avec le rang (ni avec le bonus de
famille). Elles sont marquées **fixe** dans les fiches et listées dans
`SpellLibrary.FIXED_KEYS` : `get_value()` les renvoie telles quelles.

- **`cooldown` est toujours fixe** (décision 2026-10) : avant, le +15%/rang
  s'appliquait aussi au cooldown → monter un sort de rang **allongeait** son
  cooldown (et le bonus de famille ×1.2 aussi). Une baisse progressive du cooldown
  pourra être réintroduite plus tard, prudemment, ou via un effet supplémentaire.
- Autres clés fixes : `execute_threshold`, `execute_multiplier`, `hits_required`,
  `slow_cap`, `impact_delay`, `size_scale`, `reward_multiplier`.
- **Clés fixes propres à un sort** (2026-10-16) : `SpellLibrary.SPELL_FIXED_KEYS`, lu par
  `get_value()` (avant, seul le Grimoire les connaissait : affichées « fixes » mais
  scalées en jeu). Chain Lightning : `chain_range`, `damage_falloff` ;
  Puits de Feu : `radius`, `duration` ; Champ de Stun : `radius` ; Charge :
  `charge_distance`, `radius` ; Taunt : `radius`, `duration` ; Sanctuaire : `radius`,
  `duration` ; Vol de Vie : `radius` ; Bouclier de Rétribution : `explosion_radius` ;
  Fireball : `target_max_health_ratio` ; Execute : `missing_health_ratio`.
- **Clés à paliers** (`SpellLibrary.STEP_KEYS`) : +1 tous les N rangs, sans bonus de
  famille — `chain_count` (Chain Lightning) : +1 tous les 2 rangs.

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
