# Progress

## Phase 1 — Fondations (terminée et testée)
Objectif : scène de jeu avec une ligne verticale, un héros contrôlable au
clavier, et un système de spawn de vagues d'ennemis basiques qui avancent
vers la base.

### Fait
- Projet configuré : viewport 1280x720, input map (`move_left/right/up/down`
  sur WASD + flèches), collision layers nommées (`hero`, `enemy`).
- Autoloads `EventBus` et `GameManager` (état global + signaux).
- Scène `main.tscn` : fond, ligne (lane) verticale, point de spawn, base.
- Héros (`hero.tscn`) : CharacterBody2D déplaçable au clavier, clampé à l'écran.
- Ennemi (`enemy.tscn`) : avance vers le bas vers la base.
- Base (`base.tscn`) : détecte les ennemis arrivés, perd des PV (20 max),
  déclenche `base_destroyed` à 0.
- WaveSpawner : spawn des vagues croissantes (taille + vitesse) en boucle.
- HUD : affiche la vague courante et la vie de la base.

### Validé en jeu (F5)
- Héros déplaçable (ZQSD/flèches via physical_keycode, OK en AZERTY).
- Ennemis spawnent et avancent vers la base.
- La base perd des PV à l'arrivée des ennemis.

### Combat héros/ennemi basique (ajouté avant Phase 2)
- Le héros attaque automatiquement au contact (`AttackArea` + `AttackTimer`
  dans `hero.tscn`, `attack_damage`/`attack_cooldown` dans `hero.gd`).
- Les ennemis dans la zone de contact perdent des PV en continu et sont
  détruits quand `health <= 0` (`enemy.gd::take_damage`).
- À tester en jeu : marcher sur un ennemi doit le tuer en quelques coups.

### Notes pour la suite (cf. docs/ARCHITECTURE.md "Notes pour les phases futures")
- Phase 1/2 restent en 1v1, une seule ligne/base.
- Dès 2v2+, prévoir plusieurs lignes/bases et faire évoluer `GameManager`
  vers un état par joueur (`PlayerState`) plutôt qu'un singleton unique.

## Phase 2 — Combat & économie (terminée)

### 2.1 Combat héros/ennemi avancé (fait)
- `hero.gd` : attaque automatique de l'ennemi le plus proche dans
  `AttackArea` (rayon `attack_range = 120`), au lieu de tous les ennemis au
  contact.
- `hero.gd` : HP (`max_health = 50`). À 0 PV, le héros se cache, devient
  inactif (`is_dead`), puis respawn après `respawn_time = 5s` à sa position
  de départ avec ses PV au max.
- `enemy.gd` : attaque de contact sur le héros (`attack_damage = 2`,
  `attack_cooldown = 1s`) via sa propre `AttackArea` (rayon 20, layer `hero`).
- À tester en jeu :
  - Le héros attaque l'ennemi le plus proche (pas tous ceux au contact) dès
    qu'un ennemi entre dans son rayon de 120px.
  - Rester au contact de plusieurs ennemis fait baisser les PV du héros ;
    à 0 PV il disparaît puis réapparaît ~5s plus tard à sa position initiale,
    PV au max.

### 2.2 Barres de vie + ajustements (fait)
- Nouveau composant réutilisable `scenes/ui/health_bar.tscn` /
  `scripts/ui/health_bar.gd` (barre fond noir + remplissage vert,
  `set_ratio(health / max_health)`).
- Barre de vie ajoutée au-dessus du héros et de chaque ennemi, mise à jour
  à chaque `take_damage()` (et au respawn pour le héros).
- `Lane` élargie de 240px à 360px (x: 460-820) pour laisser de la place au
  héros pour manœuvrer.
- `hero.gd::attack_damage` réduit de 5.0 à 3.0 (le héros tapait trop fort).
- `enemy.gd::attack_damage` augmenté de 2.0 à 5.0 (pour pouvoir tester la
  mort/respawn du héros plus rapidement).
- À tester en jeu :
  - Les barres de vie du héros et des ennemis baissent correctement et se
    remplissent à nouveau pour le héros après respawn.
  - La lane est visiblement plus large, le héros a de la place pour
    contourner les ennemis.

### 2.3 Système d'or (fait)
- `EventBus.gold_changed(new_gold)` + `GameManager.gold` / `add_gold()`.
- Mort d'un ennemi → `GameManager.add_gold(gold_reward)` (5 par défaut,
  exporté sur `enemy.gd`, modifiable par type d'ennemi plus tard).
- Income passif : `GameManager.PASSIVE_INCOME_AMOUNT` (1) toutes les
  `PASSIVE_INCOME_INTERVAL` (5s) — constantes dédiées pour l'équilibrage.
- HUD : nouveau `GoldLabel` affichant l'or courant.
- À tester en jeu :
  - L'or augmente de 1 toutes les 5s même sans rien faire.
  - Tuer un ennemi ajoute 5 d'or immédiatement.

### 2.4 Aggro ennemis (fait)
- `enemy.gd` : nouvelle `AggroArea` (Area2D, rayon `aggro_range = 150`,
  détecte la layer `hero`).
- `base.tscn` : la `Base` est maintenant dans le groupe `base`, récupérée une
  fois par `enemy.gd::_ready()` (`base_node`).
- À chaque frame :
  - si le héros est présent dans `AggroArea` et vivant (`not is_dead`),
    l'ennemi se dirige droit vers lui (`direction_to`) ;
  - sinon, l'ennemi se dirige vers la `Base` (`direction_to base_node`), pas
    juste "vers le bas" — ça lui permet de revenir sur la base même s'il a
    été attiré hors de la lane par le héros.
- `base.gd` inchangé : un ennemi qui atteint la base se détruit et retire
  1 PV à la base, toujours pas d'attaque à distance des mobs sur la base.
- À tester en jeu :
  - Quand le héros s'approche d'un ennemi (à moins de ~150px), l'ennemi
    dévie de sa trajectoire pour venir vers le héros au lieu de continuer
    tout droit.
  - Si le héros attire un ennemi hors de la lane puis s'éloigne, l'ennemi ne
    sort plus de l'écran : il reprend une trajectoire vers la base (la barre
    jaune) et finit par la toucher.
  - Si le héros meurt (respawn en cours), les ennemis proches ne le ciblent
    plus et continuent vers la base.
  - Un ennemi qui n'a jamais été aggro continue d'atteindre la base et lui
    retire 1 PV comme avant.

### Contact avec la base (vérifié, comportement conservé)
- `base.gd` n'a pas changé depuis Phase 1 : un ennemi qui entre dans la zone
  de la base (groupe `enemies`) se détruit (`queue_free()`) et appelle
  `GameManager.damage_base(1)`.
- Pas d'attaque à distance des mobs sur la base : la base ne perd des PV que
  par contact direct d'un ennemi.

### Phase 2 — bilan
Les 5 systèmes prévus sont implémentés : combat avancé héros/ennemi, barres
de vie, économie (or + income passif), aggro ennemis, contact base inchangé.
À valider en jeu (F5) sur une partie complète (plusieurs vagues) pour
confirmer que tout fonctionne ensemble sans régression.

## Phase 3 — Progression du héros & spells (en cours)

### 3.1 XP et niveaux du héros (fait)
- `enemy.gd` : nouvelle constante exportée `xp_reward` (10 par défaut), au
  même titre que `gold_reward`.
- `GameManager` : `hero_level` (1 au départ) / `hero_xp` (0.0 au départ),
  constantes `BASE_XP` (20.0) et `XP_LEVEL_EXPONENT` (1.5).
- `GameManager.add_xp(amount)` : ajoute l'XP, puis fait monter `hero_level`
  en boucle tant que `hero_xp >= xp_required_for_level(hero_level)`
  (`xp_required = BASE_XP * level^1.5`), en retirant l'XP consommée à
  chaque palier.
- `EventBus.hero_leveled_up(new_level)` émis à chaque niveau franchi.
- `EventBus.hero_xp_changed(current_xp, xp_required, level)` émis après
  l'ajout d'XP, pour mettre à jour l'UI.
- HUD : nouveau `HeroLevelLabel` ("Hero - Lvl N") + barre d'XP
  (`XPBarBackground`/`XPBarFill`) sous les autres infos, remplie
  proportionnellement à `current_xp / xp_required`.
- Pas de bonus de stats automatique au level up — réservé au système de
  spells (étapes suivantes).
- À tester en jeu :
  - Tuer des ennemis remplit la barre d'XP du HUD.
  - Quand la barre atteint son maximum, elle se vide (en gardant le surplus
    d'XP) et le label "Hero - Lvl N" passe au niveau suivant.
  - Le niveau requis pour passer au niveau suivant augmente progressivement
    (formule `BASE_XP * level^1.5`).

### 3.2 Structure de données des spells (fait)
- `resources/spells/spell_data.gd` (`SpellData`, Resource) : `id`, `name`,
  `description` (placeholder `{value}`), `family`, `icon` (nullable),
  `base_values` (Dictionary), `level`, `is_passive`, `is_ulti`, `modifiers`
  (vide pour l'instant).
- `resources/spells/spell_modifier.gd` (`SpellModifier`, Resource) :
  squelette uniquement (`id`, `description`, `overrides`), non implémenté.
- Nouvel autoload `SpellLibrary` (`scripts/autoload/spell_library.gd`,
  enregistré dans `project.godot`) : charge tous les `.tres` de
  `resources/spells/` au démarrage, expose `get_spells_by_family(family)`,
  `get_ultis()` et `get_value(spell, key)` (scaling centralisé : `base_values[key]
  * (1 + 0.15 * (level - 1))`).
- 12 spells placeholder créés (2 par famille DPS/Tank/Heal/Assist/Fortify +
  2 ultis dans le pool commun) — voir `docs/ARCHITECTURE.md` "Spells" pour
  la liste complète.
- Ajouter un futur spell = créer un `.tres` dans `resources/spells/`, aucun
  code à modifier.
- À tester en jeu :
  - Le jeu se lance toujours sans erreur (F5) — `SpellLibrary` doit charger
    les 12 `.tres` au démarrage sans warning/erreur dans la console.
  - (Pas encore d'effet visible en jeu, c'est une étape purement architecture
    — les spells seront utilisables à partir de l'étape 3.5.)

### 3.3 Draft des familles en début de partie (fait)
- Nouvel autoload `SpellBook` (`scripts/autoload/spell_book.gd`, enregistré
  dans `project.godot`) : `chosen_families` (3 familles choisies),
  `active_spells` (4 slots, vides pour l'instant), `ulti_spell` (slot dédié,
  vide pour l'instant) — sera complété à l'étape 4.
- Nouvel écran `scenes/ui/draft_screen.tscn` /
  `scripts/ui/draft_screen.gd` : 5 cartes (boutons toggle)
  DPS/Tank/Heal/Assist/Fortify. Le joueur en sélectionne exactement 3, le
  bouton "Confirmer" devient actif et émet `families_confirmed(families)`.
- `scripts/main/main.gd` (nouveau script sur `Main`) : met le jeu en pause
  dès le lancement (`get_tree().paused = true`), affiche `DraftScreen`
  (qui reste interactif grâce à `process_mode = WHEN_PAUSED`), puis au
  signal `families_confirmed` : `SpellBook.set_chosen_families()`, retire
  l'écran de draft et dépause la partie.
- À tester en jeu :
  - Au lancement (F5), le jeu est figé (rien ne bouge, timers en pause) et
    l'écran de draft "Choisis 3 familles de spells" s'affiche avec 5
    cartes.
  - Cliquer sur une carte la met en surbrillance (état "pressed") ; un 4e
    clic sur une carte non sélectionnée n'a aucun effet tant que 3 sont
    déjà choisies.
  - Le bouton "Confirmer" reste désactivé jusqu'à ce qu'exactement 3
    familles soient sélectionnées.
  - Cliquer sur "Confirmer" ferme l'écran de draft et relance le jeu
    normalement (héros déplaçable, ennemis qui avancent).
  - Note : le label "Wave 1" peut déjà s'afficher pendant le draft (le
    compteur de vague est incrémenté dès `_ready()` du WaveSpawner, même si
    le spawn effectif attend la fin de la pause) — comportement existant,
    pas un bug introduit par cette étape.

### 3.3b Rappel visuel des familles choisies (fait)
- `EventBus.families_chosen(families)` émis par
  `SpellBook.set_chosen_families()`.
- HUD : nouveau `FamiliesContainer` (3 "chips" carrés en haut à droite),
  chacun coloré selon la famille (`FAMILY_COLORS` dans `hud.gd`, placeholder
  en attendant des icônes/`SpellData.icon`) et affichant son nom.
- À tester en jeu :
  - Après confirmation du draft, 3 carrés colorés apparaissent en haut à
    droite du HUD, un par famille choisie, avec le nom de la famille.

### 3.4 Choix de spell au level up (fait)
- `SpellLibrary.get_value()` / `format_description()` : nouveau paramètre
  optionnel `at_level` pour prévisualiser la valeur/description à un rang
  donné (utilisé pour afficher "Rang N -> N+1" avant validation).
- `SpellBook` complété :
  - `is_ulti_level(level)` : vrai tous les 10 niveaux (`ULTI_LEVEL_INTERVAL`).
  - `get_level_up_choices(level)` : 3 propositions
    - niveau ulti → 3 ultis aléatoires du pool commun ;
    - sinon, s'il reste un slot actif libre → 3 spells aléatoires parmi les
      familles choisies non encore équipés ;
    - sinon → les 4 spells actifs équipés (pour un rank up).
  - `apply_choice(level, spell)` : remplit un slot libre (copie via
    `duplicate()`) ou incrémente le `level` du spell actif/ulti correspondant.
- Nouvel écran `scenes/ui/level_up_screen.tscn` /
  `scripts/ui/level_up_screen.gd` : jusqu'à 4 cartes-boutons, titre adapté
  ("Niveau N !" / "Ultime débloqué !"), affiche pour chaque carte soit un
  nouveau spell (nom + description au rang 1), soit un rank up ("Nom (Rang
  N -> N+1)" + description prévisualisée au rang N+1).
- `scripts/main/main.gd` : écoute `EventBus.hero_leveled_up`, met les
  niveaux gagnés en file (`pending_levels`, gère les multi level-up d'un
  coup), affiche `LevelUpScreen` un niveau à la fois en pause, applique le
  choix via `SpellBook.apply_choice()` puis enchaîne ou dépause.
- À tester en jeu :
  - Tuer des ennemis jusqu'au niveau 2 : le jeu se met en pause et
    "Niveau 2 !" s'affiche avec 3 cartes de nouveaux spells (familles
    choisies au draft uniquement).
  - Choisir une carte ferme l'écran et dépause le jeu ; répéter jusqu'au
    niveau 5 : les 4 slots actifs sont alors remplis.
  - Au niveau 5+, l'écran propose les 4 spells actifs équipés avec
    "Rang 1 -> 2" et la description mise à jour ; choisir l'un d'eux
    l'incrémente bien (vérifiable en re-déclenchant un level up : "Rang
    2 -> 3" pour ce spell).
  - Au niveau 10, l'écran affiche "Ultime débloqué !" avec 3 ultis aléatoires
    au lieu des spells de famille.
  - Si un gain d'XP fait sauter plusieurs niveaux d'un coup, les écrans de
    level up s'enchaînent un par un (pas de chevauchement, pas de dépause
    prématurée).

## Phase 4 — Bâtiment de spawn d'unités (en cours)

### 4.1 Les deux types d'unités envoyables (fait)
- Nouveau script partagé `scripts/units/unit.gd` (`CharacterBody2D`) :
  stats exportées `max_health`, `speed`, `attack_damage`, `attack_range`,
  `cost`, `direction` (`1` = vers le bas, `-1` = vers le haut pour le futur
  multi-lane). Avance verticalement à `speed * direction`, se détruit en
  sortant de l'écran. Groupe `player_units`.
- `scenes/units/unit_melee.tscn` : carré vert (`ColorRect` 24x24),
  `health=30`, `speed=60`, `attack_damage=5`, `attack_range=20`, `cost=10`.
- `scenes/units/unit_ranged.tscn` : triangle cyan (`Polygon2D` 24x24),
  `health=15`, `speed=80`, `attack_damage=8`, `attack_range=150`, `cost=20`.
- Pas encore d'interaction avec les ennemis (`enemies`) ni de panel pour les
  spawner — prévu à l'étape 4.2.
- À tester en jeu (éditeur) :
  - Les deux scènes s'ouvrent sans erreur dans Godot, le carré et le
    triangle sont visibles et de la bonne couleur/taille.
  - (Pas encore de spawn en jeu, ce sera possible à partir de l'étape 4.2.)

### 4.2 Panel de spawn (fait)
- `GameManager.spend_gold(amount) -> bool` : débite `gold` si suffisant
  (sinon retourne `false` sans rien faire), émet `gold_changed`.
- `SpawnPoint` ajouté au groupe `spawn_point` (même point que les ennemis).
- Nouveau `scenes/ui/spawn_panel.tscn` / `scripts/ui/spawn_panel.gd`,
  instancié dans `main.tscn` : panel ancré en bas à gauche (marge 16px)
  avec une carte par type d'unité (Mêlée 10g / Distance 20g) :
  - visuel (carré vert / triangle cyan), nom, coût ;
  - bouton "Spawn" : `spend_gold(cost)` puis instancie l'unité à
    `SpawnPoint` ;
  - `SpinBox` (min 0, max recalculé en `floor(gold / cost)` à chaque
    `gold_changed` — Godot clamp automatiquement une saisie trop haute) ;
  - bouton "Max" : met le `SpinBox` au max affordable et spawn tout d'un
    coup.
  - Boutons "Spawn"/"Max" grisés si l'or est insuffisant pour 1 unité.
- À tester en jeu :
  - Le panel apparaît en bas à gauche avec les 2 cartes.
  - Cliquer sur "Spawn Mêlée" fait apparaître un carré vert en haut de la
    lane qui descend, et l'or diminue de 10.
  - Cliquer sur "Spawn Distance" fait apparaître un triangle cyan, l'or
    diminue de 20.
  - Taper un nombre dans le `SpinBox` supérieur à `gold / cost` est
    automatiquement ramené au max.
  - "Max" spawn d'un coup `floor(gold / cost)` unités et met l'or à 0 (ou au
    reste).
  - Les boutons se grisent quand l'or est insuffisant, et se réactivent tout
    seuls quand l'income passif fait remonter l'or.

### 4.2b Unités envoyées = vrais mobs + anti-stacking (fait, retours après test)
- `scripts/units/unit.gd` réécrit pour avoir `health`/`max_health` +
  `HealthBar` (`take_damage()`, `queue_free()` à 0 PV) et une layer physique
  `player_unit` (layer 3, `collision_layer = collision_mask = 4`) pour
  l'anti-stacking : les unités se bloquent entre elles via `move_and_slide`,
  et `SpawnPanel` ajoute un léger décalage aléatoire à la position de spawn.
- À tester en jeu :
  - Une unité Mêlée/Distance spawnée a maintenant une barre de vie au-dessus
    d'elle.
  - Cliquer "Max" plusieurs fois fait apparaître plusieurs unités visiblement
    distinctes (pas empilées), qui se séparent légèrement en avançant.

### 4.2c Pivot : les unités envoyées attaquent le héros + la base, pas les ennemis (fait)
- Retour après test : pendant cette phase, les `player_units` doivent se
  comporter comme de vrais ennemis vis-à-vis du joueur (cibler le héros et la
  base), et ignorer complètement les `enemies` de vague (pas de combat
  unité ↔ ennemi).
- `scripts/units/unit.gd` réécrit pour être calqué sur `enemy.gd` :
  - Nouvel export `aggro_range` + nouveau noeud `AggroArea`
    (`collision_mask = 1`, ne détecte que la layer `hero`).
  - À chaque frame : cible le `hero` s'il est dans `AggroArea`, sinon se
    dirige vers la `Base` (groupe `base`), sinon avance tout droit
    (`Vector2.DOWN * direction * speed`).
  - `AttackArea` (rayon `attack_range`, `collision_mask = 1`) +
    `AttackTimer` : infuge `attack_damage` au héros s'il est dedans.
- `scenes/units/unit_melee.tscn` / `unit_ranged.tscn` : `AttackArea`/
  `AggroArea` passent en `collision_mask = 1` (au lieu de 2), nouvelle
  `AggroArea` (rayon 150 pour les deux types).
- `enemy.gd` / `enemy.tscn` reviennent à leur comportement d'origine : ne
  ciblent/attaquent que le `hero` (`collision_mask = 1`), ignorent les
  `player_units`.
- `scripts/base/base.gd` / `scenes/base/base.tscn` : la `Base` détecte
  maintenant aussi les `player_units` (`collision_mask = 6` = `enemy` +
  `player_unit`) ; une unité qui atteint la base est détruite et infuge
  1 dégât à la base, comme un ennemi.
- À tester en jeu :
  - Spawner une unité Mêlée ou Distance : elle se dirige vers le héros (ou la
    base s'il est hors de portée d'aggro) et l'attaque, sans jamais
    interagir avec les ennemis de vague qui peuvent la croiser.
  - Une unité qui atteint la base lui infuge 1 dégât et disparaît, comme un
    ennemi.
  - Les ennemis de vague continuent de ne cibler que le héros (et la base),
    en ignorant les `player_units`.

### 4.2d Le héros peut blesser les unités envoyées (fait)
- `scenes/hero/hero.tscn` : `AttackArea` passe de `collision_mask = 2` à
  `collision_mask = 6` (layers `enemy` + `player_unit`).
- `scripts/hero/hero.gd` : `_find_nearest_enemy()` cible maintenant le corps
  le plus proche appartenant au groupe `enemies` **ou** `player_units`,
  et appelle `take_damage()` sur lui — logique de priorité inchangée (plus
  proche, tous groupes confondus).

## Phase 3.5 — Spells fonctionnels (en cours)

### 3.5.1 Fireball (DPS actif, slot 1) — à valider en jeu
- Nouveau script `scripts/spells/fireball.gd` (`Area2D`) :
  - Reçoit une référence `spell_data: SpellData` au moment du spawn.
  - Dans `_ready()`, lit `speed` et `damage` via `SpellLibrary.get_value()`.
  - `_process()` : avance `Vector2.UP * _speed * delta`. Se détruit si
    `position.y < -50`.
  - `body_entered` (layer `enemy`, `collision_mask = 2`) : appelle
    `take_damage(_damage)` sur l'ennemi puis `queue_free()` sur lui-même.
- Nouvelle scène `scenes/spells/fireball.tscn` : `Area2D`, visuel `ColorRect`
  12x12 orange, `CircleShape2D` rayon 6.
- `project.godot` : action `spell_1` sur la touche `1` (physical_keycode 49).
- `scripts/hero/hero.gd` : `_unhandled_input` détecte `spell_1` → appelle
  `_cast_spell_1()` — vérifie que `SpellBook.active_spells[0]` est non null,
  id == `dps_fireball` et non passif, puis instancie le projectile à la
  position du héros et l'ajoute comme enfant de `Main`.
- `resources/spells/dps_fireball.tres` : description mise à jour, valeurs
  déjà correctes (`damage: 25.0`, `speed: 400.0`).
- À tester :
  - Draft DPS → level up → choisir Fireball → appuyer sur `1` → projectile
    orange monte et tue le premier ennemi touché.
  - Au rang 2 : dégâts = 25 * 1.15 = 28.75.
  - Si Fireball non équipé : appuyer sur `1` ne fait rien.

### 3.5.2 Iron Skin (Tank passif) — à valider en jeu
- `scripts/hero/hero.gd` : ajout de `damage_reduction: float = 0.0`.
  `take_damage(amount)` applique `amount *= (1.0 - damage_reduction)` avant
  de déduire les PV.
- Nouveau signal `EventBus.spells_changed()` : émis par `SpellBook.apply_choice()`
  à chaque équipement ou rank up d'un spell.
- Nouveau autoload `PassiveHandler` (`scripts/spells/passive_handler.gd`) :
  - Écoute `EventBus.spells_changed`.
  - À chaque changement, remet `hero.damage_reduction = 0.0` puis re-applique
    tous les passifs actifs (`SpellBook.active_spells`) via un `match spell.id`.
  - Cas actuellement géré : `tank_iron_skin` → `hero.damage_reduction =
    SpellLibrary.get_value(spell, "damage_reduction")`.
  - Structure extensible : ajouter un spell passif = ajouter un `match` case.
- `resources/spells/tank_iron_skin.tres` : valeurs déjà correctes
  (`damage_reduction: 0.10`, `is_passive: true`), description mise à jour.
- À tester :
  - Draft Tank → level up → choisir Iron Skin → `hero.damage_reduction` vaut
    `0.10` (vérifiable dans l'inspecteur remote ou via print).
  - Au rang 2 : `damage_reduction` = `0.10 * 1.15` ≈ `0.115`.
  - Le héros survit visiblement plus longtemps face aux ennemis.

## Phase 5 — Refonte UI/UX (terminée)

### 5.1 SpellBar + globe de vie héros (fait)
- Globe HP 64x64 avec shader circulaire (`shaders/hp_globe.gdshader`) : le
  fill rouge suit la forme du cercle et se vide par le haut via uniform
  `fill_ratio`.
- 5 slots 64x64 : KeyLabel (touche), SpellLabel (nom court), LevelLabel
  ("★ N" en bas, caché si vide), CooldownOverlay, PassiveIcon "P",
  RankUpButton "+" (plein écran, caché par défaut).
- Barre XP 8px sous l'ensemble.
- Cooldowns par slot indépendants (`_spell_timers: Array[Timer]` créés
  programmatiquement dans `hero.gd`).
- Touches 1-4 → cast slot 0-3 ; dispatch générique via `_try_cast_slot(i)`.
- Actions `spell_2/3/4` ajoutées dans `project.godot`.

### 5.2 HUD reorganisé (fait)
- Haut-gauche : "Wave N" + "Prochaine vague : Xs" (countdown via signal
  `wave_countdown` émis par WaveSpawner en `_process`, throttlé à la seconde).
- Haut-centre : "Base : N / N" (ancré sur 0.5 horizontal).
- Haut-droite : "Or : N" + "Héros · Lvl N" (alignés à droite) + 3 chips
  famille en dessous.
- Barre XP retirée du HUD (elle est dans la SpellBar).

### 5.3 Level-up non-pausant + boutons "+" (fait)
- LevelUpScreen : `process_mode` INHERIT (non-pausant), bouton "[ Masquer ]"
  qui cache les cartes ET le fond grisé.
- Quand tous les slots actifs sont remplis : main.gd route vers
  `spell_bar.show_rank_up_buttons(level)` au lieu du LevelUpScreen.
- Clic sur "+" d'un slot → `SpellBook.apply_choice()` direct depuis SpellBar,
  signal `spell_ranked_up` émis, main.gd continue la queue.

### 5.4 Chiffres de dégâts + flash (fait)
- Signal `EventBus.damage_dealt(world_pos, amount)` émis par `take_damage()`
  dans `enemy.gd`, `unit.gd` et `hero.gd` (après réduction passives).
- Flash rouge : `modulate = Color(1.5, 0.5, 0.5)` → retour Color.WHITE en
  0.15s (Tween). Sur le root node pour ennemis/unités, sur `$Visual` pour
  le héros.
- `scenes/fx/damage_number.tscn` + `scripts/fx/damage_number.gd` : Node2D
  spawné par `main.gd` à la position du hit (+jitter aléatoire), Label rouge
  "−N", monte de 40px et fade sur 0.7s via Tween.

### 5.5 Écran Game Over (fait)
- `scenes/ui/game_over_screen.tscn` / `scripts/ui/game_over_screen.gd`
  (CanvasLayer, process_mode=WHEN_PAUSED) : s'affiche sur `base_destroyed`,
  met le jeu en pause, affiche "PARTIE TERMINÉE" + vagues survivées.
- Bouton "Recommencer" : `GameManager.reset()` + `SpellBook.reset()` +
  `reload_current_scene()`.

## Phase 6 — Landing Screen (en cours)

### 6.3 Popup Options (fait)
- `OptionsOverlay` (Control fullscreen, `mouse_filter=STOP`, visible=false) ajouté
  à `main_menu.tscn` : fond dim + `OptionsPanel` centré 400×460px.
- Contenu : titre "Options", slider musique (0-100, défaut 80), slider effets
  (0-100, défaut 100), section "Contrôles" statique (keybinds WASD/1234),
  bouton "Fermer".
- Persistance via `ConfigFile` (`user://settings.cfg`) : sauvegarde à la fermeture
  du popup, rechargement dans `_ready()`.
- Volume musique → `AudioServer.set_bus_volume_db(0, linear_to_db(ratio))` en
  temps réel. Volume effets sauvegardé, bus SFX à câbler quand l'audio existe.
- À tester : "Options" → popup s'affiche. Sliders → volume change. Fermer +
  rouvrir → valeurs conservées. Relancer → valeurs persistent.

### 6.2 Main Menu (fait)
- `scenes/main_menu/main_menu.tscn` + `scripts/main_menu/main_menu.gd`.
- Layout : fond #0D0D0D, titre "EPIC LINE BATTLE" (64px, #E8E8E8) + sous-titre
  "alpha v0.1" (18px, #666666), 5 boutons 280x52px espacés de 16px.
- Styles appliqués via GDScript `_ready()` (`StyleBoxFlat`) : normal #1A1A2E /
  hover #252545 / disabled #111111, bordure arrondie 6px.
- "Solo" → `SceneManager.goto("solo")`. Split Screen / Multijoueur → `disabled`.
  Options → stub (6.3). Quitter → `get_tree().quit()`.
- `project.godot` : scène de démarrage changée en `main_menu.tscn`.
- À tester : F5 → landing screen. "Solo" → main.tscn + draft screen. Boutons
  grisés non cliquables.

### 6.1 SceneManager (fait)
- Nouvel autoload `SceneManager` (`scripts/autoload/scene_manager.gd`,
  enregistré en tête de liste dans `project.godot`).
- `SCENES` dict centralisé : `main_menu`, `solo`, `splitscreen`.
- `goto(scene_name)` : `change_scene_to_file()`.
- `reload()` : `reload_current_scene()` — `game_over_screen.gd` utilise
  désormais `SceneManager.reload()` au lieu de l'appel direct.
- À tester : le singleton se charge sans erreur au lancement (F5).

## Phase 7 — Architecture Split Screen (en cours)

### 7.3 Double SubViewport + Lane scene (fait)

#### Structure
- `scenes/game/lane.tscn` : extrait de `main.tscn`, nœud racine `Node2D "Lane"`,
  script `scripts/game/lane.gd`. Contient tout le jeu : Background, LaneBg,
  SpawnPoint, Base, Hero, WaveSpawner, HUD, DraftScreen, LevelUpScreen,
  SpawnPanel, SpellBar, GameOverScreen.
- `scenes/main/main.tscn` : simplifié en `Node2D "Main"` + instance de
  `lane.tscn` (player_id 0 implicite). `main.gd` n'est plus utilisé.
- `scenes/splitscreen/splitscreen.tscn` : `HBoxContainer` fullscreen (anchors
  0,0→1,1) + 2 `SubViewportContainer` (`PROCESS_MODE_ALWAYS`, `stretch=true`,
  `FILL|EXPAND`) + 2 `SubViewport` (640×720, `UPDATE_ALWAYS`) + 2 instances
  `lane.tscn` (player_id 0 et 1).
- Bouton "Split Screen" du menu principal activé et connecté à
  `SceneManager.goto("splitscreen")`.

#### lane.gd — coordinateur
- `@export var player_id: int = 0` propagé à Hero, Base, WaveSpawner, HUD,
  SpawnPanel, SpellBar, GameOverScreen dans `_ready()`.
- Groupes per-joueur : `hero.add_to_group("hero_N")`,
  `base.add_to_group("base_N")`, `self.add_to_group("lane_N")`.
- `_reposition_for_viewport.call_deferred()` : positionne dynamiquement Hero,
  Base, SpawnPoint au centre du viewport (`get_viewport_rect().size`), et
  remplit Background/LaneBg sur tout le viewport. S'adapte à 1280×720 (solo)
  et 640×720 (SubViewport splitscreen).
- `DraftScreen.process_mode = PROCESS_MODE_ALWAYS` avant `get_tree().paused`
  → boutons de draft cliquables même arbre pausé.
- `SubViewportContainer.process_mode = PROCESS_MODE_ALWAYS` → les conteneurs
  forwarden les events souris même quand l'arbre est pausé.
- Expose `receive_unit(unit_scene)` : instancie l'unité dans la lane locale
  (bon SubViewport, bon `player_id`).

#### Scripts mis à jour
- `game_manager.gd` : crée **2** PlayerStates dans `_ready()` (player 1 inactif
  en solo, aucune UI n'écoute ses signaux).
- `spawn_panel.gd` : `spawn_point` injecté par `lane.gd` (plus de group
  lookup). `_spawn_unit()` cherche `lane_{1-player_id}` et appelle
  `receive_unit()` (splitscreen) ou spawn local (solo fallback). Passe
  `player_id` à l'unité instanciée.
- `enemy.gd` : `base_node = get_first_node_in_group("base_N")`.
- `unit.gd` : `@export var player_id`, `base_node` via `"base_N"`.
- `spell_bar.gd` : hero lookup via `"hero_N"`, retry lazy dans `_process`.
- `passive_handler.gd` : hero lookup via `"hero_N"`.
- `game_over_screen.gd` : `var player_id`, filtre `pid != player_id`,
  seul player 0 fait `get_tree().paused`.
- `wave_spawner.gd` : `_start_wave.call_deferred()` au lieu de `_start_wave()`
  direct → `player_id` correctement propagé par `lane.gd._ready()` avant le
  premier spawn.

#### Unités envoyées dans la lane adverse
- SpawnPanel envoie les unités dans la lane de l'adversaire (`1 - player_id`)
  via `lane.receive_unit()`. L'unité est ajoutée comme enfant de la Lane
  adverse, dans son SubViewport : physique correcte, `player_id` de
  l'adversaire, cible la base adverse et le héros adverse.

### 7.4 Input joueur 2 — manette (fait)

#### Actions project.godot
- `p2_move_left/right/up/down` → stick gauche manette device 0 (axes 0/1,
  deadzone 0.2).
- `p2_aim_left/right/up/down` → stick droit manette device 0 (axes 2/3,
  deadzone 0.2) : contrôle la rotation du héros joueur 2.
- `p2_spell_1/2/3/4` → boutons A/B/X/Y (indices 0/1/2/3, deadzone 0.5).

#### hero.gd
- Préfixe `"p2_"` calculé une fois par frame selon `player_id`.
- `_physics_process` : `Input.get_vector(prefix+"move_*")` → mouvement
  indépendant par joueur. Si `player_id == 1`, aim via `Input.get_vector(
  "p2_aim_*")` → `visual.rotation = aim.angle()` (figé si stick au repos).
  Sinon (player 0), aim à la souris comme avant.
- `_unhandled_input` : `event.is_action_pressed(prefix+"spell_N")` → spells
  indépendants par joueur.

#### Résultat
- Joueur 1 : ZQSD + souris + 1/2/3/4 (inchangé).
- Joueur 2 : stick gauche pour bouger, stick droit pour viser, A/B/X/Y pour les spells.
- En solo, `player_id = 0` partout → aucune régression.

### Mini-feature — Rotation héros + attaque frontale (fait, entre 7.1 et 7.2)
- `$Visual` (ColorRect 32×32) pivote pour faire face à la souris :
  `visual.rotation = direction_to(get_global_mouse_position()).angle()`.
  `pivot_offset = (16,16)` pour rotation centrée.
- `FrontIndicator` (ColorRect blanc, enfant de Visual, côté droit) : indicateur
  visuel du sens du regard.
- Attaque automatique limitée au demi-espace avant (`facing.dot(to_body) >= 0`).
- Spells (fireball) tirés dans `Vector2.from_angle(visual.rotation)` au lieu
  de la direction souris directe.

### 7.2 Refactor SpellBook → par joueur (fait)
- `SpellBook` n'est plus un autoload : `class_name SpellBook extends Node`, retiré
  de `project.godot`. Instancié par `PlayerState._ready()` comme enfant, avec
  `spell_book.player_id = player_id`.
- `PlayerState` expose `var spell_book: SpellBook`. `PlayerState.reset()` appelle
  aussi `spell_book.reset()` — `game_over_screen.gd` n'a plus à le faire
  séparément.
- EventBus : player_id ajouté à `spells_changed(player_id)`,
  `spell_equipped(player_id, slot_index, spell)` et
  `families_chosen(player_id, families)`.
- Callers mis à jour :
  - `main.gd` : passe `spell_book` ref à `level_up_screen` et `spell_bar` dans
    `_ready()`, toutes les méthodes SpellBook via `GameManager.player(id).spell_book`.
  - `spell_bar.gd` : reçoit `spell_book: SpellBook` depuis main, filtre player_id
    sur spells_changed/spell_equipped.
  - `level_up_screen.gd` : reçoit `spell_book: SpellBook` depuis main, l'utilise
    dans `show_choices()` et `_find_equipped()`.
  - `passive_handler.gd` : reçoit player_id depuis spells_changed, accède à
    `GameManager.player(player_id).spell_book.active_spells`.
  - `hero.gd` : accède à `GameManager.player(player_id).spell_book` inline.
    `SpellBook.ACTIVE_SLOT_COUNT` reste valide (constante de classe).
  - `hud.gd` : filtre player_id sur `families_chosen`.
- À tester : solo → draft, level up, rank up, spells actifs, game over + restart.
  Aucune régression.

### 7.1 Refactor GameManager → PlayerState (fait)
- Nouveau `scripts/core/player_state.gd` (`class_name PlayerState`, Node non-autoload) :
  reprend tout l'état per-joueur de l'ancien GameManager (gold, base_health,
  hero_level/xp, current_wave, is_game_over, income passif) et toutes les
  méthodes (add_gold, spend_gold, add_xp, damage_base, start_next_wave, reset).
  Émet les signaux EventBus avec `player_id` en premier paramètre.
- `GameManager` devient coordinateur léger : instancie 1 `PlayerState` (solo),
  expose `player(id) -> PlayerState` et `reset()` (délégue aux PlayerState).
  Plus aucun état de jeu direct.
- `EventBus` : 8 signaux mis à jour avec `player_id` en premier :
  gold_changed, base_health_changed, base_destroyed, hero_leveled_up,
  hero_xp_changed, hero_health_changed, wave_started, wave_countdown.
- Scripts world mis à jour (`@export var player_id: int = 0`) :
  enemy.gd, base.gd, wave_spawner.gd (propage player_id aux ennemis spawnés).
- Scripts UI mis à jour (`var player_id: int = 0`, filtrage `pid != player_id`) :
  hud.gd, spell_bar.gd, spawn_panel.gd, main.gd, game_over_screen.gd.
- En solo, player_id = 0 partout — comportement identique à avant.
- À tester : lancer en solo → tout fonctionne comme avant (or, XP, level up,
  base health, game over, restart). Aucune régression.

## Pistes futures
- **Phase 7.5 — Navigation manette complète** :
  - Draft familles jouable à la manette (naviguer + confirmer sans souris).
  - Level up screen navigable à la manette.
  - Spawn panel jouable à la manette (sélection unité + spawn/max).
  - Affichage icônes touches manette (A/B/X/Y) sur les slots SpellBar du joueur 2
    au lieu des labels "1/2/3/4".
  - Confinement de la souris joueur 1 dans sa moitié d'écran (splitscreen).
- Icône héro à gauche du globe HP dans la SpellBar, avec le niveau dessus.
- Tours (construction, ciblage, upgrades).
- Multi-lignes / `PlayerState` (cf. "Notes pour les phases futures" dans
  `docs/ARCHITECTURE.md`) — pour le passage en 2v2+.
