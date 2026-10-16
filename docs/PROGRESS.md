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
- Signal `EventBus.damage_dealt(world_pos, amount, source_player_id)` émis par
  `take_damage()` dans `enemy.gd`, `unit.gd` et `hero.gd` (chacun passe son
  propre `player_id` comme `source_player_id`).
- Flash rouge : `modulate = Color(1.5, 0.5, 0.5)` → retour Color.WHITE en
  0.15s (Tween). Sur le root node pour ennemis/unités, sur `$Visual` pour
  le héros.
- `scenes/fx/damage_number.tscn` + `scripts/fx/damage_number.gd` : Node2D
  spawné par `lane.gd._on_damage_dealt` à la position du hit (+jitter aléatoire),
  Label rouge "−N", monte de 40px et fade sur 0.7s via Tween.
- Les deux lanes connectent `damage_dealt` et filtrent sur `source_player_id ==
  player_id` — chaque SubViewport n'affiche que ses propres chiffres.

### 5.5 Écran Game Over (fait, refactoré en Phase 8.3/8.4)
- Voir Phase 8.3 et 8.4 pour l'état actuel (VICTOIRE/DÉFAITE, stats, 2 boutons,
  délai 3s, effets visuels).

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
  ⚠️ Retiré en Phase 18.6 : le héros attaque désormais à 360°.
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

### 7.5a — Rank-up clavier & manette + labels SpellBar (fait)

#### Refactor visuel des "+"
- `RankUpButton` conservé comme Button mais stylé en doré via code dans
  `spell_bar.gd._ready()` (StyleBoxFlat `bg_color = (0.55, 0.4, 0.0, 0.9)`,
  `font_color = (1.0, 0.85, 0.1)`). Tween pulsant golden↔white en 0.5s en
  boucle dans `show_rank_up_buttons()`, tué dans `hide_rank_up_buttons()`.

#### Rank-up clavier — Ctrl + 1/2/3/4
- `lane.gd._unhandled_input` (joueur 0) : si `KEY_CTRL` tenu + touche 1/2/3/4
  pressée → `spell_bar.try_rank_up_slot(i)`.
- `hero.gd._unhandled_input` : guard `if KEY_CTRL pressed: return` pour ne pas
  caster de spell pendant le rank-up.
- `try_rank_up_slot(i)` dans `spell_bar.gd` : vérifie `_pending_rank_up_level > 0`,
  slot non null, applique le choix et émet `spell_ranked_up`.

#### Rank-up manette — RT + A/B/X/Y (joueur 2)
- `p2_modifier` ajouté dans `project.godot` → axis 5 (RT/R2), deadzone 0.5.
- `lane.gd._unhandled_input` (joueur 1) : si `p2_modifier` tenu + `p2_spell_N`
  pressé → `spell_bar.try_rank_up_slot(N-1)`.
- `hero.gd._unhandled_input` : guard `if p2_modifier OR p2_wheel_open pressed: return`.

#### Labels manette sur SpellBar
- `spell_bar.gd` : setter `player_id` appelle `_update_key_labels()` si le nœud
  est prêt. Labels = `["1","2","3","4","U"]` joueur 0, `["A","B","X","Y","R1"]`
  joueur 1.

### 7.5b — Roue radiale + navigation manette + confinement souris (fait)

#### Roue radiale d'unités
- `scripts/ui/radial_wheel_entry.gd` (`class_name RadialWheelEntry extends RefCounted`) :
  `label`, `unit_scene`, `cost`, `color`.
- `spawn_panel.gd` : `get_wheel_entries() -> Array` retourne les types d'unités
  disponibles ; `spawn_unit_from_entry(entry, count)` pour spawner depuis la roue.
- `scenes/ui/radial_wheel.tscn` : `CanvasLayer` + `WheelControl` (Control).
  `scripts/ui/radial_wheel.gd` : `open(entries)` → visible + `Engine.time_scale=0.4` ;
  `close()` → caché + time_scale reset 1.0. `_process` met à jour `_selected` via
  angle souris (joueur 0) ou stick droit (joueur 1). `get_selected() -> RadialWheelEntry`.
  `scripts/ui/radial_wheel_control.gd` : `_draw()` dessine N segments colorés avec
  `draw_colored_polygon` + `draw_arc` (segment sélectionné en blanc), label de l'unité
  et coût au centre.
- `lane.tscn` : `RadialWheel` ajouté comme enfant.
- `lane.gd` : `radial_wheel.player_id = player_id` + `process_mode = ALWAYS`.
  Lane elle-même en `PROCESS_MODE_PAUSABLE` pour que la pause reste effective en
  splitscreen (SubViewportContainer est ALWAYS — sans ça tout héritait ALWAYS).
  `_unhandled_input` joueur 0 : Tab → `open/close`, clic gauche → spawn 1,
  clic droit → spawn max. Joueur 1 : `p2_wheel_open` (LT, axis 4) → `open` ; relâcher
  LT → `close`. A → spawn 1, Y → spawn max **sans fermer la roue** (`auto_close=false`).
  Wheel et rank-up mutuellement exclusifs (`radial_wheel.visible`).
- `spawn_panel.gd` : UI masquée (`visible = false` dans `_ready`) ; logique conservée
  pour la roue (`get_wheel_entries`, `spawn_unit_from_entry`).
- `p2_wheel_open` ajouté dans `project.godot` → axis 4 (LT/L2), deadzone 0.5.
- `radial_wheel.gd` : `Engine.time_scale` retiré (incompatible multi-joueur).
- `wave_spawner.gd` : `time_between_waves` 4s → 15s (respiration entre les vagues).

#### Navigation manette dans DraftScreen (robuste)
- `draft_screen.gd` : `player_id` setter → `_setup_gamepad_nav()` (appel après
  `_ready()`, timing correct). Navigation entièrement manuelle : `_gamepad_idx` +
  `_gamepad_btns` (5 familles + Confirmer). `ui_left/right` → déplace l'index,
  highlight jaune sur le bouton courant. `ui_accept` ou `p2_spell_1` (A) → toggle
  famille / confirme. Immunisé contre le vol de focus Godot (pas de grab_focus).
- Draft en splitscreen : `lane.gd._on_families_confirmed` attend que les DEUX joueurs
  aient confirmé (`draft_screen = null` puis vérifie l'autre lane) avant de dépauser.

#### Navigation manette dans LevelUpScreen (robuste)
- `level_up_screen.gd` : même approche que draft — `_gamepad_idx` + `_gamepad_cards`.
  `show_choices()` initialise l'index et le highlight. `_unhandled_input` gère
  `ui_left/right` (navigation) et `ui_accept`/`p2_spell_1` (validation directe
  via `_on_card_pressed`). Focus Godot non utilisé : pas de perte de focus au clic.

#### Cooldown SpellBar
- `spell_bar.gd` setter `player_id` : remet `_hero = null` pour forcer la
  re-recherche dans `_process`. Corrige le bug splitscreen où la spell bar du joueur
  2 pointait sur le héros du joueur 1 (le lookup dans `_ready` s'exécutait avant que
  `lane.gd` ne propage `player_id`).

#### Confinement souris joueur 1
- `splitscreen.gd._input` : si `InputEventMouseMotion` et `pos.x > 640` →
  `Input.warp_mouse(Vector2(639, pos.y))`. En solo, aucun confinement.

## Phase 8 — Fin de partie & statistiques

### 8.0 TeamState micro-refactor (fait)
- Nouvelle classe `TeamState` (`scripts/core/team_state.gd`, Node, géré par
  GameManager) : santé de la base migrée depuis `PlayerState`.
  - `BASE_MAX_HEALTH = 20`, `base_health`, `is_eliminated`, `player_ids`.
  - `damage_base()` émet `EventBus.base_health_changed(team_id, ...)` et
    `base_destroyed(team_id)`.
  - `reset()` restaure la base et émet `base_health_changed`.
- `GameManager` remanié : instancie 2 `TeamState` + 2 `PlayerState`. Ajoute
  `team(id)`, `team_of(player_id)`, `get_winning_team()`. Écoute
  `base_destroyed` → émet `match_ended(winning_team_id)`.
- `PlayerState` : `base_health`, `is_game_over`, `damage_base()` supprimés.
- `EventBus` : `base_health_changed` et `base_destroyed` passent à `team_id`
  (au lieu de `player_id`). Nouveau signal `match_ended(winning_team_id)`.
- `base.gd` : `@export var team_id` (ex `player_id`), appelle
  `GameManager.team(team_id).damage_base(1)`.
- Groupes renommés : `base_N` → `base_team_N` dans `lane.gd`, `enemy.gd`,
  `unit.gd`.
- `hud.gd` et `game_over_screen.gd` : filtrent sur `team_id` via
  `GameManager.team_of(player_id).team_id`.
- `wave_spawner.gd` : `ps.is_game_over` → `GameManager.team_of(player_id).is_eliminated`.
- En 1v1 : `team_id == player_id` — comportement identique à avant.

### 8.1 MatchStats par joueur (fait)
- Nouvelle classe `MatchStats` (`scripts/core/match_stats.gd`, RefCounted) :
  `damage_dealt`, `damage_taken`, `kills`, `units_sent`, `start_ticks`.
  Méthodes : `record_damage/damage_taken/kill/unit_sent()`, `format_duration()`.
- `PlayerState` : `var stats: MatchStats`, instancié dans `_ready()` et
  recrée dans `reset()`.
- Branchements :
  - `enemy.gd` : `take_damage(amount, attacker_player_id=-1)` → `record_damage()`
    sur l'attaquant ; `record_kill()` à la mort via `_last_attacker_id`.
  - `hero.gd` : passe `player_id` à `target.take_damage()` (auto-attack) ;
    `record_damage_taken()` dans sa propre `take_damage()` ; set
    `fireball.caster_player_id = player_id` dans `_cast_fireball()`.
  - `fireball.gd` : `var caster_player_id: int = -1`, passé à
    `body.take_damage(_damage, caster_player_id)`.
  - `spawn_panel.gd` : `record_unit_sent()` par unité achetée avec succès.
  - `unit.gd` : signature `take_damage(amount, _attacker_player_id=-1)`
    (param ignoré, nécessaire pour compatibilité d'appel).

### 8.2 Vérification condition de victoire (fait)
- `lane.gd` : connecte `EventBus.match_ended` → `_on_match_ended(winning_team_id)`.
  En 8.2, simple print console. Remplacé en 8.3 par le shake d'écran.

### 8.3 Délai + effets visuels (fait)
- `lane.gd._on_match_ended(winning_team_id)` : shake de l'écran (Tween sur
  `position`, 7 offsets décroissants ~12px → 0 en 50ms chacun) + flash de la
  base locale uniquement si `winning_team_id != my_team_id` (perdant). Flash :
  `base.modulate = Color(3.0, 0.2, 0.2)` → fondu vers rouge sombre sur 1s.
  La vérification est faite ici (pas dans `base.gd`) pour éviter toute
  ambiguïté sur le `team_id` en splitscreen.
- `game_over_screen.gd` : écoute `match_ended` (plus `base_destroyed`) ; 3s
  de délai via `get_tree().create_timer(3.0)` avant d'afficher l'écran.

### 8.4 Écran de fin complet (fait)
- `game_over_screen.tscn` refaite : titre 52px VICTOIRE/DÉFAITE, `GridContainer`
  (2 colonnes) pour les stats, `HBoxContainer` avec 2 boutons "Rejouer" et
  "Menu principal".
- `game_over_screen.gd._show_result(winning_team_id)` :
  - Compare `winning_team_id` avec `GameManager.team_of(player_id).team_id`
    pour afficher VICTOIRE (vert) ou DÉFAITE (rouge).
  - Remplit les labels depuis `GameManager.player(player_id).stats` :
    dégâts infligés, dégâts subis, kills, unités envoyées, durée.
  - Pause uniquement sur `player_id == 0` (comme avant).
- Bouton "Rejouer" : `GameManager.reset()` + `SceneManager.reload()`.
- Bouton "Menu principal" : `GameManager.reset()` + `SceneManager.goto("main_menu")`.
- En splitscreen : chaque lane affiche son propre écran (VICTOIRE côté gagnant,
  DÉFAITE côté perdant).

## Phase 9 — Archétypes héros & stats dérivées (en cours)

### 9.1 HeroArchetype + HeroLibrary (fait)
- `resources/heroes/hero_archetype.gd` (`class_name HeroArchetype`, Resource) :
  stats de base (health, armor 0–1, attack_damage, attack_speed, move_speed, attack_range)
  + scaling par niveau pour chaque stat.
- `scripts/autoload/hero_library.gd` : charge tous les `.tres` de
  `resources/heroes/` au démarrage via DirAccess, expose `get_all()` et `get_by_id(id)`.
  Pattern identique à SpellLibrary.
- `HeroLibrary` ajouté aux autoloads dans `project.godot`.
- 3 archétypes créés :
  - Tank (`hero_tank`) : PV 80 (+8/niv), armor 20% (+1%/niv), ATK 4, portée 30.
  - Bruiser (`hero_bruiser`) : PV 50 (+4/niv), armor 10% (+0.5%/niv), ATK 6, portée 30.
  - Distance (`hero_ranged`) : PV 35 (+3/niv), armor 0%, ATK 8, portée 150 (+2/niv).
- À tester en jeu (F5) : le jeu se lance sans erreur. Pas encore d'effet visible —
  vérifier dans la console Godot qu'aucun warning/erreur n'apparaît.

### 9.2 Refactor hero.gd — stats dérivées de l'archétype (fait)
- `@export` retirés de `speed`, `max_health`, `attack_damage`, `attack_cooldown`,
  `attack_range` — remplacés par des `var` ordinaires mis à jour par
  `_recalculate_base_stats()`.
- `damage_reduction` remplacé par `armor: float` (même sémantique, nom unifié
  avec l'archétype).
- `var archetype: HeroArchetype` avec setter → appelle `_recalculate_base_stats()`
  dès que le nœud est prêt. Injecté par `lane.gd` (bruiser par défaut provisoire).
- `_recalculate_base_stats()` : reset base + niveau → appelle `_apply_passive_bonuses()`.
  Garde `health` proportionnel : `new_health = new_max * (old_health / old_max)`.
  Met à jour `attack_timer.wait_time` et le rayon du `CircleShape2D` de l'AttackArea.
- `_apply_passive_bonuses()` : logique passive intégrée dans hero.gd (iron_skin → armor +=).
  Toujours appelée EN FIN de recalcul — jamais avant le reset des stats de base.
- `hero_leveled_up` → `_recalculate_base_stats()` : stats et passifs recalculés à chaque
  niveau même sans changement de spell.
- `lane.gd` : `hero.spawn_position` corrigé après repositionnement deferred.
- À tester en jeu : PV du héros = 50 au démarrage (bruiser), barre de vie correcte.
  Level up → PV max augmentent (+4/niv), barre reste proportionnelle. Prendre des
  dégâts → armor 10% réduit bien les dégâts si Iron Skin équipé.

### 9.5 Stats display dans SpellBar (fait)
- `StatsLabel` (Label, 10px, gris clair) ajouté entre la Row de slots et la barre XP.
- Hauteur du `MainContainer` ajustée : `offset_top` -88 → -104 (16px supplémentaires).
- Format : `ATK X.X  |  DEF X%  |  SPD X`, mis à jour à chaque `hero_health_changed`
  (qui est émis après tout `_recalculate_base_stats()` — level up, archétype set, spell change).
- À tester : les stats affichées correspondent à l'archétype choisi. Iron Skin équipé →
  DEF augmente. Level up → ATK et SPD augmentent.

### 9.4 Hero Select Screen (fait)
- `scenes/ui/hero_select_screen.tscn` + `scripts/ui/hero_select_screen.gd` : CanvasLayer
  affiché avant le DraftScreen. Cartes créées dynamiquement depuis `HeroLibrary.get_all()` —
  ajouter un archétype = nouvelle carte automatique.
- Chaque carte : nom, description, tableau de stats (PV / Armure / ATK / Portée / Vitesse).
- Souris : clic "Choisir" → sélection (jaune), clic "Confirmer" → `hero_chosen(archetype)`.
- Manette (joueur 2) : D-pad gauche/droite navigue, A confirme immédiatement.
- `lane.tscn` : HeroSelectScreen ajouté avant DraftScreen.
- `lane.gd` : flow HeroSelect → Draft séquencé. `_on_hero_chosen` → `hero.archetype` injecté
  → `hero_select_screen.queue_free()` → `_setup_draft_screen()`. `_on_families_confirmed`
  vérifie `hero_select_screen` et `draft_screen` de l'autre lane avant de dépauser.
- À tester : F5 → écran "Choisissez votre héros" → choisir Tank/Bruiser/Distance → draft →
  vérifier que les stats du héros correspondent à l'archétype choisi.

### 9.3 PassiveHandler simplifié (fait, intégré avec 9.2)
- `passive_handler.gd` réduit à une seule responsabilité : écouter `spells_changed`
  et appeler `hero._recalculate_base_stats()`.
- La logique passive (iron_skin, etc.) vit désormais dans `hero._apply_passive_bonuses()`,
  appelée en fin de chaque recalcul. L'ordre reset → passifs est garanti de manière
  structurelle — accumulation impossible.
- À tester : Iron Skin équipé → armor = 10% (base bruiser) + DR passive. Rank up Iron
  Skin → armor remontée correctement (pas d'accumulation à chaque changement de spell).

## Phase 10 — Caméra suiveuse + zone de jeu agrandie + minimap

### 10.1 Zone de jeu logique découplée du viewport (fait)
- `lane.gd` : 4 constantes `LANE_WIDTH=600`, `LANE_HEIGHT=2400`,
  `LANE_MARGIN_TOP=100`, `LANE_MARGIN_BOTTOM=150`.
- `_reposition_for_viewport()` remplacé par `_setup_lane_layout()` :
  positionne `LaneBg` sur toute la hauteur monde, `SpawnPoint` à (300,100),
  `Base` à (300,2250), `Hero` spawn à (300,2100). Garde le `call_deferred`
  pour attendre que le viewport soit valide (nécessaire pour le zoom).
- `hero.gd` : `var lane_bounds: Vector2` injecté par `lane.gd`, remplace
  `get_viewport_rect().size` dans le clamp de position.
- À tester en solo : la lane est beaucoup plus longue que l'écran (la caméra
  suit verticalement). Déplacer le héros vers le haut → sort du viewport si
  la caméra n'est pas encore ajoutée.

### 10.2 Caméra suiveuse (fait)
- `hero.tscn` : `Camera2D` ajouté enfant de Hero (`position_smoothing = true`,
  `speed = 5.0`, limites provisoires 0,600,0,2400).
- `hero.gd` : `@onready var camera: Camera2D = $Camera2D` +
  `setup_camera_limits(width, height, vp_size)` — configure les limites et
  le zoom (`vp_size.x / LANE_WIDTH`).
- `lane.gd._setup_lane_layout()` appelle `$Hero.setup_camera_limits(LANE_WIDTH,
  LANE_HEIGHT, vp_size)` après positionnement.
- Zoom dynamique : solo ≈ 2.13× (1280/600), splitscreen ≈ 1.07× (640/600).
  La lane remplit le viewport en largeur dans les deux modes.
- En splitscreen : chaque Camera2D est dans son propre SubViewport — pas
  d'interférence entre les deux caméras.
- À tester : héros se déplace vers le haut → caméra suit (lissée). Arrêt
  aux limites de la zone (pas de zone vide visible). Splitscreen : les deux
  caméras suivent leur héros indépendamment.

### 10.3 Adaptation des ennemis (fait)
- `enemy.gd` : `speed` 80 → 180 px/s.
- Traversée (100 → 2250 = 2150 px) : 2150/180 ≈ 12s — dans la fenêtre 10-15s.
- Scaling des vagues (`+5 px/s par vague`) inchangé : vague 10 → 225 px/s ≈
  9.6s, toujours raisonnable.
- À tester : une vague spawn en haut, atteint la base en ~12s à vague 1.

### 10.4 Minimap (fait)
- `scenes/ui/minimap.tscn` / `scripts/ui/minimap.gd` (CanvasLayer layer=5) /
  `scripts/ui/minimap_draw.gd` (Control, _draw()).
- Ancrage bas-droit, 140×280 px, marge 16 px, fond noir semi-transparent,
  bordure grise.
- Rafraîchissement throttlé 10 FPS (0.1s timer dans `minimap.gd`).
- Éléments : héros (blanc 6×6), ennemis du joueur (rouge 4×4), base (jaune
  8×8), ligne spawn (bleu), rectangle zone caméra (blanc 15% alpha).
- `lane.tscn` : `Minimap` ajouté ; `lane.gd` injecte `player_id`.
- À tester : minimap visible en bas à droite. Héros et ennemis se déplacent
  sur la minimap. Ennemis hors-écran visibles. Splitscreen : chaque minimap
  montre ses propres ennemis.

### 10.5 Corrections et finitions Phase 10 (fait)

#### Ennemis et unités en cercle (BaseUnit)
- Nouveau `scripts/units/base_unit.gd` (`class_name BaseUnit`) : regroupe toute
  la logique partagée entre `enemy.gd` et `unit.gd` (`_ready`, `_physics_process`,
  `take_damage`, `_on_death` virtual, `_flash`, `_on_attack_timer_timeout`).
- `enemy.gd` et `unit.gd` étendent désormais `BaseUnit`. Les scènes `.tscn`
  sont inchangées — elles pointent toujours vers leurs scripts respectifs.
- **Formation en cercle** : chaque combattant calcule `_slot_angle` (angle
  doré, `instance_id % 100 × 2.39996`) dans `_ready()`. Quand `dist > attack_range`,
  il cible `hero_pos + Vector2.from_angle(_slot_angle) * attack_range * 0.85`.
  Quand `dist <= attack_range`, `velocity = ZERO`. Les groupes forment un cercle
  autour du héros au lieu de s'empiler dessus.

#### Minimap — unités du joueur + clamp rectangle caméra
- `unit.gd._ready()` : `add_to_group("lane_units_" + str(player_id))`.
- `minimap_draw.gd` : affiche le groupe `"lane_units_N"` en vert clair
  (`Color(0.2, 0.9, 0.5)`, 4×4 px), en plus des ennemis (rouge) et du héros (blanc).
- Rectangle de vue caméra clampé aux bornes de la minimap via
  `Rect2.intersection(Rect2(Vector2.ZERO, MINIMAP_SIZE))` avant le dessin.

#### Zoom caméra manette (joueur 2)
- `hero.gd._process()` : poll `JOY_BUTTON_LEFT_SHOULDER` (L1 = dézoom ÷1.1)
  et `JOY_BUTTON_RIGHT_SHOULDER` (R1 = zoom ×1.1) pour `player_id == 1`.
  Détection de front montant (`_l1_prev`/`_r1_prev`) → un incrément par pression,
  clampé 0.5–4.0. Le joueur 0 conserve la molette souris.

#### Roue radiale — priorité d'input
- `radial_wheel.gd` : `layer = 10` (au-dessus de toute l'UI, y compris la
  minimap à layer=5). `_input()` consomme tous les `InputEventMouseButton`
  quand la roue est visible → impossible de déclencher un choix de spell ou un
  rank-up en cliquant dans la roue.

### Corrections stats archétypes (fait)
- `move_speed_per_level` et `attack_range_per_level` : mis à `0.0` dans les 3
  archétypes (`hero_tank.tres`, `hero_bruiser.tres`, `hero_ranged.tres`).
  Vitesse de déplacement et portée d'attaque sont désormais fixes au niveau 1,
  sans scaling. Source de vérité : `docs/STATS.md` (colonne "—" dans la table
  de scaling).

## Phase 12 — Zones au sol génériques

### 12.1 + 12.2 Zone générique + visuels (fait)
- Nouveau `scenes/spells/zone.tscn` (Area2D bare, `collision_mask=7`) +
  `scripts/spells/zone.gd` (`class_name Zone`) : deux modes TELEGRAPHED et PERSISTENT.
- `CollisionShape2D` créé programmatiquement dans `_ready()` (radius dynamique).
- Mode TELEGRAPHED : timer `cast_time` → `_trigger()` une fois → flash 0.15s → free.
- Mode PERSISTENT : tick Timer (`tick_interval`, répétitif) + duration Timer (one_shot).
- `_trigger()` : `get_overlapping_bodies()` filtré par `target_groups`, appelle `on_tick(body)`.
- `on_tick: Callable` — toute logique de spell dans le Callable, Zone est générique.
- `_draw()` sur l'Area2D elle-même (CanvasItem) :
  - TELEGRAPHED : cercle rouge 25% + arc de progression rouge 90% ; flash 60% post-trigger.
  - PERSISTENT : cercle + arc dans `zone_color` avec alpha pulsant 0.5 Hz.
  - `queue_redraw()` chaque frame dans `_process()`.

### 12.3 ZoneFactory (fait)
- `scripts/spells/zone_factory.gd` (`class_name ZoneFactory extends RefCounted`) :
  méthodes `static func spawn_persistent_zone(...)` et `spawn_telegraphed_zone(...)`.
- `const ZONE_SCENE = preload("res://scenes/spells/zone.tscn")` accessible en static.
- Élimine le boilerplate de config à chaque spell : une ligne d'appel depuis hero.gd.

### 12.4 Slow Field (assist_slow_field) — câblage de validation (fait)
- `resources/spells/assist_slow_field.tres` créé : slow 40%, radius 120, duration 6s, cooldown 12s.
- Ajouté à SPELLBOOK.md (famille Assist, 3e spell de la famille).
- `hero.gd._cast_slow_field()` + case `&"assist_slow_field"` dans `_try_cast_slot()`.
- Zone bleue persistante au sol, tick 0.5s, slow durée 0.6s (légèrement > tick_interval
  pour éviter le clignotement). Cible `["enemies", "player_units"]`.
- À tester : équiper Slow Field (famille Assist) → caster → zone bleue pulsante visible
  6s. Ennemis dans la zone → teinte bleue + ralentissement (vitesse × 60%). Cooldown 12s.

## Phase 11 — Système de statuts temporaires

### 11.1 StatusEffect — structure de données (fait)
- Nouveau `scripts/core/status_effect.gd` (`class_name StatusEffect extends RefCounted`) :
  `id: StringName`, `duration`, `remaining`, `value`, `source_player_id=-1`, `stacks=false`.
- `_init` initialise `remaining = duration`. Pur conteneur, aucune logique de jeu.

### 11.2 StatusEffectManager — gestionnaire générique (fait)
- Nouveau `scripts/core/status_effect_manager.gd` (`class_name StatusEffectManager extends Node`) :
  `active_statuses: Array[StatusEffect]`.
- API : `apply_status` (refresh ou stack), `has_status`, `get_status_value`,
  `get_total_status_value`, `remove_status`, `consume_status_value` (absorption bouclier).
- `_process(delta)` : tick down + suppression des effets expirés.
- Aucun id spécifique connu du manager — générique pur.

### 11.3 Intégration BaseUnit (fait)
- `status_manager` créé dans `_ready()`, ajouté comme enfant de nœud.
- `_physics_process` : stun → velocity ZERO + return ; slow → `effective_speed = speed * (1 - slow_value)`.
- `take_damage` : shield absorbé en premier (`consume_status_value`), return si entièrement absorbé.

### 11.4 Intégration hero.gd (fait)
- Même pattern `status_manager` que BaseUnit.
- `_physics_process` : stun bloque mouvement, slow modifie vitesse.
- `_unhandled_input` : stun bloque le cast de spells (guard après `is_dead`).
  Le zoom molette/L1R1 n'est pas bloqué par le stun.
- `take_damage` : shield absorbé avant armor. Si `amount <= 0` après shield → return.

### 11.5 Indicateurs visuels (fait)
- `_update_status_visuals()` dans `_process()` des deux classes :
  - Shield → modulate doré `(1.0, 0.85, 0.2)`.
  - Slow → modulate bleu `(0.7, 0.8, 1.0)`.
  - Aucun statut → `Color.WHITE`.
  - Stun → label "💫" visible (créé dynamiquement dans `_ready()`).
- Coexiste avec `_flash()` : le flash l'emporte 0.15–0.2s puis le modulate de
  statut est restauré au tick suivant.
- À tester : aucune régression de gameplay visible. Appeler
  `hero.status_manager.apply_status(&"slow", 3.0, 0.5)` depuis la console
  Remote → héros ralenti + teinté bleu 3s.

## Réductions et refactorisations (en cours)

### Réduction taille de map (fait)
- `LANE_HEIGHT` réduit de 2400 → 1200 dans `lane.gd`, `minimap_draw.gd` et
  `hero.gd`. Positions résultantes : SpawnPoint (300,100), Base (300,1050),
  Hero spawn (300,900).

### LaneConstants — centralisation (fait)
- Nouveau `scripts/core/lane_constants.gd` (`class_name LaneConstants`) :
  constantes `LANE_WIDTH`, `LANE_HEIGHT`, `LANE_MARGIN_TOP`, `LANE_MARGIN_BOTTOM`.
- `lane.gd` : aliases `const LANE_X = LaneConstants.LANE_X`.
- `minimap_draw.gd` : remplace les constantes locales par `LaneConstants.X`.
- `hero.gd` : `lane_bounds` default → `Vector2(LaneConstants.LANE_WIDTH, LaneConstants.LANE_HEIGHT)`.
- Bénéfice : un seul endroit à éditer pour changer la taille de la carte.

### Spell dispatch par dictionnaire (fait)
- `hero.gd` : `_cast_handlers: Dictionary` et `_passive_handlers: Dictionary`
  initialisés dans `_ready()`. `_try_cast_slot()` utilise `_cast_handlers.has()` +
  `.call()` au lieu de `match spell.id`. `_apply_passive_bonuses()` idem.
- Ajouter un spell actif = une méthode `_cast_xxx` + une entrée dans `_cast_handlers`.
- Ajouter un spell passif = une méthode `_passive_xxx` + une entrée dans `_passive_handlers`.

### Regen HP sur la base (fait)
- `base.tscn` : `collision_mask` 6 → 7 (ajoute layer 1 = hero).
- `base.gd` : `body_entered` detect le héros allié (`"hero_{team_id}"`) →
  `body._on_base = true` ; `body_exited` → `body._on_base = false`.
- `hero.gd` : `var _on_base: bool = false`. Dans `_process(delta)` : si
  `_on_base` et non mort et `health < max_health` → regen 5% de `max_health`/s.
  `_die()` force `_on_base = false`. La regen s'affiche sur la barre de vie en temps réel.

### Fix clic souris dans la roue radiale (fait)
- Cause : `radial_wheel.gd._input()` consommait tous les `InputEventMouseButton`
  quand la roue était visible → `lane.gd._unhandled_input` ne recevait jamais l'event.
- Fix : `radial_wheel.gd` émet `mouse_spawn_pressed(is_max: bool)` sur clic
  gauche/droit avant de consommer l'event. `lane.gd` connecte ce signal dans
  `_ready()` (player 0 uniquement) → `_on_wheel_mouse_spawn(is_max)` → `_wheel_spawn(1)`
  ou `_wheel_spawn_max()`. La manette (joueur 2) n'était pas affectée.

## Phase 23 — Multi en ligne (bloc B)

Plan : B1 découpler joueurs / périphériques → B2 salon (héberger / rejoindre via IP du
VPN, pseudo, équipe) → B3 synchronisation (hôte autoritaire sur le monde, chaque PC
autoritaire sur déplacement / visée de son héros) → B4 vraie partie à 4.

### Retours du test réel n°1 (2026-10-13, 2v2 en ligne) — à traiter
Bilan : très positif, pas de bug technique majeur. Partie un peu courte (héros ~niv 15,
T3 atteint avant la fin) ; difficulté jugée bonne.

**Bugs**
- [x] *(fait, à valider)* Écran de fin caché par les panneaux ouverts (améliorations : layer 8, roue : 10 ;
      écran de fin : layer 1) → fermer tous les panneaux et passer l'écran de fin
      au-dessus.
- [x] *(fait, à valider : `max_range` 600 + mort hors ligne)* Boule de feu qui sort de la ligne (jusqu'à la ligne adverse) → portée max + mort
      hors de la ligne. Vérifier les autres sorts (les zones restent dans la portée du
      héros, l'éclair et le rayon visent déjà la ligne seulement).
- [x] *(fait, à valider)* Monstres éjectés hors de la carte quand beaucoup apparaissent d'un coup →
      bornes de la ligne pour les monstres (comme les héros) + apparition plus étalée.
- [x] *(fait, à valider)* Sanctuaire (Heal) : soigne seulement le lanceur → soigner tous les héros alliés
      dans la zone (changement de design : SPELLBOOK.md à mettre à jour).
- [x] *(fait, à valider : position 20 Hz lissée, PV / statuts / attaques « quand ça change »)* Ralentissements chez les clients sur les grosses vagues de fin de partie (pas chez
      l'hôte) → alléger la synchro des monstres : fréquence plus basse + interpolation,
      PV / statuts / attaques envoyés seulement quand ils changent.

**Lisibilité / UX**
- [x] *(fait, à valider)* Zone d'auto-attaque peu lisible : anneau de portée discret autour de SON héros,
      marqueur sur la cible en cours (focus), retour d'impact sur la cible (flash blanc
      + étincelle), projectile visible pour le héros Distance.
- [x] *(fait, à valider : HUD « Base adverse » + PV au-dessus de chaque base)* PV de la base adverse visibles (HUD + vue de la ligne adverse).
- [x] *(fait, à valider)* Limite de placement des tours : élargir aux 2/3 de la ligne côté base + afficher
      la zone autorisée pendant le placement.
- [x] *(fait, à valider : Échap / Start)* Menu Échap : Reprendre / Options / Quitter la partie (avec confirmation ; en
      ligne pas de pause ; l'hôte qui quitte termine la partie pour tous).
- [x] *(fait, à valider)* Tableau des scores en cours de partie : **Alt maintenu (clavier) / L3 (manette)**,
      en réutilisant celui de l'écran de fin (validé).
- [ ] Plus tard : **remappage des touches** par le joueur (dans les Options).
- [x] *(fait, à valider)* Solo → « Bac à sable » ; **didacticiel** guidé (docs/TUTORIAL.md) :
      proposé au premier lancement (page « Bienvenue ! » : Faire le didacticiel / Plus
      tard / Ne plus demander) et dans Solo → Didacticiel. Guide Frère Reuf (moine HAS),
      15 étapes (héros, familles, HUD bloc par bloc, déplacement, portée et cible, sorts,
      envoi de monstre, ligne adverse, revenu, héros adverse, améliorations, revanche,
      réapparition, ultime au niveau 10), puis partie libre contre un garde passif.
      Parcours complet vérifié par un joueur simulé (captures docs/previews/tutorial_*).
      Retours 1 : la caméra de la ligne adverse suit le monstre envoyé
      (`PlayerView.camera_focus`) + astuce zoom ; flèche de mise en valeur à l'extérieur
      du cadre, plus grosse, reste de l'écran assombri. Retours 2 : monstres envoyés 2,5×
      plus rapides sur la ligne adverse ; étape 8 bis « se soigner au château » (repère,
      toujours montrée). Retours 3 : sort lancé pendant la vague de l'étape 8 (bloquait
      avec les sorts à cible, ligne vide) ; plus d'erreur « process_frame » en quittant
      le didacticiel en cours (scénario arrêté net) ; flèche de cible au-dessus de la
      barre de vie (et du pseudo d'un héros). Retours 4 : explication portée / cible dès
      que la flèche apparaît (héros Distance) ; roue refermée après un envoi, monstre envoyé
      immobile tant que le joueur ne regarde pas la ligne adverse ; améliorations de
      vagues grisées à l'étape 13 (bouton T2 mis en valeur) ; héros adverse : bulle dès
      sa mort. Retours 5 : 2 premiers envois limités au Grunt (mis en valeur dans la
      roue) — un Archer bloquait la suite ; roue refermée sans envoi → on redemande de
      l'ouvrir ; mise en valeur du panneau retirée s'il se ferme avant « continuer ».
- [x] *(fait, à valider, 2026-10-16)* **Retours de la grosse session de test** (les
      correctifs de ralentissement de fin de partie ont marché) :
      - **Bug** : rayons / durées « fixes » au SPELLBOOK mais scalés en jeu (Puits de Feu,
        Champ de Stun, Charge, Taunt, Sanctuaire, Vol de Vie, Bouclier de Rétribution) →
        `SpellLibrary.SPELL_FIXED_KEYS` lu par `get_value()`. Puits de Feu : 8 → 6 dégâts/s.
      - **Bug** : en multi, l'archer avait la portée des héros corps à corps — la forme de
        la zone d'attaque de `hero.tscn` était partagée par tous les héros (copie par héros).
      - Bonus d'archétype (STATS.md) : Tank ×1.1 Tank, Distance ×1.1 DPS, Bruiser ×1.05 Tank
        + ×1.05 DPS + **vol de vie 10 %** sur ses auto-attaques (`family_bonuses`, `lifesteal`).
      - Chain Lightning : +1 rebond tous les deux rangs (`SpellLibrary.STEP_KEYS`), éclair
        et éclats qui grossissent avec le rang (plafonnés).
      - Sorts mono-cible : Boule de feu + 5 % des PV max de la cible, Exécution + 15 % des
        PV manquants.
      - Infos : cartes de level up « Dégâts : 23 → 26 » pour une amélioration, gains du
        héros sous le titre ; survol du « Niv. » (gains au prochain niveau) et d'un sort
        pendant une montée de rang (« Rang 2 → 3 ») ; encart du monstre dans la roue
        d'envoi (capacité, stats au palier actuel, coût, revenu, stock).
      - **Relance du tirage de sorts** : 1 par partie (bouton sous les cartes, Y à la
        manette), seulement quand le tirage est aléatoire ; évite les sorts déjà proposés.
      - File d'attente au Nexus : les monstres envoyés se bloquaient entre eux → ils se
        traversent comme les neutres, apparition étalée en hauteur.
- [x] *(fait, à valider, 2026-10-16)* **Évolutions au rang 5** (SPELLBOOK.md « Évolutions ») :
      les 19 sorts actifs et passifs (pas les ultis) proposent **2 évolutions** au rang 5,
      choix définitif sur un écran dédié (avant le level up suivant, que le rang vienne
      d'une carte ou d'un « + »). 38 évolutions ; celles des passifs d'équipe profitent à
      toute l'équipe. Grimoire et infobulles les affichent ; console : `evo <1-4> <a|b>`.
      Test automatique : les 38 lancées en jeu sans erreur, effets mesurés (brûlure,
      paralysie, garnison, architecte, intérêts, rempart, surcharge…). À surveiller :
      **Blizzard** (Tour de givre), Slow Field + Glaciation (rayon ~270 au rang 5).
- [x] *(fait, à valider, 2026-10-16)* **Moine** (4e archétype, soutien à distance, STATS.md) :
      boules magiques violettes ; ×1.15 sur les sorts Assist et Fortify, y compris les
      passifs d'équipe (chaque copie × bonus de celui qui l'a équipée) et les ultis
      d'équipe (bonus du lanceur) — règle changée dans CLAUDE.md ; passif **Aura de
      célérité** : +10 % de vitesse d'attaque aux héros alliés dans sa portée (150, lui
      compris, pas de cumul), cercle violet visible par tous. Valeurs de départ à équilibrer
      (fort en équipe, faible seul) ; à vérifier : 4 cartes en écran partagé.
- [x] *(fait, à valider, 2026-10-15)* **Barre de sorts lisible** : en recharge = icône grisée +
      secondes restantes en gros (au-dessus de l'étoile du rang, touche masquée pendant
      le décompte) ; éclair blanc quand le sort redevient prêt (contour vert essayé puis
      retiré : superflu). Chiffres (PV,
      bouclier, recharges) en Jersey 10 (5 et 8 se confondaient) ; PV / bouclier en haut
      des sphères, hors du cadre.
- [x] *(fait, à valider, 2026-10-15)* **Coûts** (MONSTERS.md) : palier de monstres T2
      900 → **700** (perso) ; amélioration des vagues neutres **par joueur** de l'équipe
      (T2 **800** / joueur, T3 **3200** / joueur, total ×taille de l'équipe) — toujours plus
      cher que le palier perso du même rang (700 / 3000).
- [x] *(fait, à valider)* Panneau des améliorations refermé après le déblocage d'un palier
      de monstres (comme après un vote de vagues), en jeu et dans le didacticiel.
- [x] *(fait, à valider)* Héros mort : la caméra va sur son château (où il réapparaît)
      au lieu du centre de la ligne.
- [x] *(fait, à valider)* Givre uniquement au sol, comme les flammes : `frost_sparkle` /
      `impact_frost` sous les unités (calque `GroundFx` de chaque ligne, zones de feu et
      de givre placées juste avant) ; gerbes de cristaux `ice_burst` retirées.
- [x] *(fait, à valider)* Barre de vie du héros remontée (y −50, ne chevauche plus la
      tête) ; pseudo, étourdissement, icônes de statut et alerte décalés d'autant.
- [x] *(fait, à valider)* Sans adversaire (solo / coop), les améliorations de vagues
      s'appliquent à SA propre ligne (avant : jamais visibles en solo).
- [x] *(fait, à valider)* Survie : l'ordinateur choisit les améliorations des vagues
      (T2 dès 4 min, T3 dès 9 min) et débloque ses paliers de monstres (T2 dès 5 min,
      T3 dès 10 min), en épargnant 60 % de son revenu ; il envoie tout son roster
      débloqué. Annonces + panneau « Ordinateur » (MONSTERS.md §7).
- Au passage : les flashs d'impact (héros et monstres) étaient effacés à chaque image
  par la teinte de statut → teinte déplacée (sprite / self_modulate) ; fenêtre Options
  du menu principal qui effaçait le fichier de réglages (pseudo / IP du salon,
  smartcast) → réglages centralisés dans GameSettings.

**Équilibrage** (valeurs validées le 2026-10-13, à reporter dans les .md de référence)
- [x] *(fait, à valider)* **Gold Rush (passif Assist)** — le vrai problème, pas l'ulti : +20 % sur TOUT l'or
      (income compris), +15 %/rang, cumul d'équipe → ~+48 % avec 2 copies de rang 5.
      Proposé : base **10 %**, plafond d'équipe **+25 %**. L'ulti Ruée vers l'Or reste
      inchangée.
- (Rappel, déjà en jeu : les neutres améliorés rapportent plus par kill — Nuée / Brutes
  ≈ ×2 par vague, T3 ×1.5 en plus — à l'équipe qui les REÇOIT = rattrapage voulu.)
- [x] *(fait, à valider)* Chaman : 3 Chamans = pack immortel → soin **mono-cible** (le plus blessé), non
      cumulable sur une même cible, **un Chaman ne soigne pas un autre Chaman**.
- [x] *(fait, à valider)* Paliers de monstres : T2 500 → **900**, T3 1500 → **3000**.
- [x] *(fait, à valider)* Améliorations de vagues : T2 300 → **600**, T3 900 → **1800**.
- [x] *(fait, à valider)* Income : gain d'income d'un envoi calculé sur le **coût de base** (sans le ×1.6 /
      ×2.5 de palier) ; income de base 5 → **8**.
- [x] *(fait, à valider)* PV de base 20 → **30** (parties plus longues).
- [x] *(fait, à valider)* Ligne 1280 × 360 → **1600 × 450** ; caméra à zoom fixe qui suit le héros (au lieu
      de cadrer toute la largeur).

### B3c Robustesse réseau + tableau de fin (fait — à valider)
- **Déconnexion d'un joueur** (pas l'hôte) :
  - pause chez tous, avec le bandeau « X s'est déconnecté — reconnexion possible
    encore N s » (60 s, `Match.RECONNECT_TIME`).
  - Le joueur revient par Multijoueur → Rejoindre avec le **même pseudo** : l'hôte lui
    rend sa place (`Network._try_rejoin`) et lui renvoie l'état complet (joueurs,
    équipes). Il récupère son héros et ses sorts sans refaire la sélection ; monstres,
    tours et héros lui arrivent via les synchroniseurs.
  - Délai écoulé : l'hôte choisit **« Continuer sans X »** (héros et tours retirés ;
    une équipe vidée perd) ou **« Arrêter la partie »** (retour au salon pour tous,
    avec un message). Les autres voient « l'hôte décide… ».
  - Marche aussi pendant la sélection de héros / le draft. Plus de pause ni de
    reconnexion une fois la partie finie.
- **Hôte parti / connexion perdue** : retour au menu avec un message (inchangé). La
  coupure est détectée en 3 à 10 s au lieu de 30 s maxi (`set_timeout` ENet).
- **Réplication seulement vers les PC prêts** :
  - `Network.scene_ready_peers` (diffusé par l'hôte) sert de filtre de visibilité à
    TOUS les synchroniseurs (`make_synchronizer`, toujours actifs même en pause) ;
  - rien n'est envoyé à un PC dont la scène de partie n'est pas chargée, ce qui
    permet la reprise en cours de partie ;
  - les boules de feu ont un synchroniseur (position) pour en profiter.
- **Démarrage / pause** : `Match._net_status` (hôte → tous) décide si la partie tourne
  (tous prêts et personne de déconnecté) ; il remplace `_net_begin`.
- **Écran de fin** : tableau de TOUS les joueurs par équipe (résultat de l'équipe,
  joueur local en jaune, « (parti) ») — Joueur, Héros, Niv, Kills, Morts, Dégâts,
  Subis, Soins, Or, Envois, Base.
  - Nouvelles stats (`MatchStats`) : morts, soins réellement rendus (crédités au
    soigneur : Sanctuaire, Soin de Masse, Fontaine…), or gagné, PV de base retirés
    par ses envois (`sender_player_id` sur les monstres envoyés).
  - Kills et dégâts comptés sur TOUS les monstres (`BaseUnit`), plus seulement les
    neutres.
  - En ligne : l'hôte a **« Retour au salon »** (connexion gardée, revanche
    immédiate) ; chacun peut « Quitter ».
- Limites :
  - choix de level up non faits au moment de la coupure perdus à la reprise ;
  - effets visuels éphémères en cours (zones, novas) non revus par celui qui revient ;
  - le héros revient à son point d'apparition.
- À tester (2-3 instances) :
  - fermer un client en partie → pause + compte à rebours ; le relancer et rejoindre
    avec le même pseudo → reprise (or, niveau, sorts, monstres visibles) ;
  - laisser expirer → les deux choix de l'hôte ;
  - déconnexion pendant le draft ;
  - fermer l'hôte → les clients retournent au menu en ~10 s ;
  - fin de partie : tableau, puis Retour au salon et relancer ;
  - solo / coop : tableau correct, Rejouer OK.

### B3b Actions des non-hôtes + états miroirs (fait — validé)
- **États miroirs** : l'hôte fait foi, les autres PC gardent une copie lue par l'UI
  (aucun écran modifié).
  - `PlayerState` : toutes les 0,1 s, si l'état a changé, l'hôte envoie or, income,
    niveau, XP, palier, stock et recharge, grimoire (`SpellBook.net_export`) et stats
    (`_net_push_state` → `_net_apply`). La copie réémet les signaux EventBus de ce qui
    change (un `hero_leveled_up` par niveau → écran de choix chez le propriétaire).
    Hors hôte : pas de regen de stock ni d'income local.
  - `TeamState` : chaque événement (vague, PV de base, base détruite, votes, achat,
    compte à rebours) passe par `_emit()`, qui envoie d'abord l'état de l'équipe puis
    l'événement. La fin de partie suit donc d'elle-même (`base_destroyed` →
    `GameManager` → `match_ended`).
- **Actions → demandes à l'hôte** (RPC `any_peer`, vérifiées par
  `Network.sender_controls(pid)`) :
  - sorts : `hero._request_cast(slot, pos)` → `_execute_cast` chez l'hôte (revérifie
    recharge, blocage, stun, cible, emplacement), qui renvoie la recharge au
    propriétaire (`_start_cooldown` → `_net_cooldown`) ;
  - draft et choix de level up / rank up (`SpellBook`) : appliqués tout de suite en
    local, puis confirmés par l'hôte ;
  - envois de monstres (`PlayerState.send_monsters`, logique sortie de `SpawnPanel`),
    palier de monstres, proposition d'amélioration et vote (`TeamState`).
- **Statuts** : héros → `net_statuses` dans `HostSync`. Chez le propriétaire, le stun,
  le slow et le blocage (Saboteur) agissent donc sur son déplacement et sa SpellBar,
  bouclier compris. Monstres → `net_status_flags` (teintes, icône de stun).
- **Effets visuels** : nouvel autoload **`NetFx`** (novas, traits, éclair en chaîne,
  flashs, copies visuelles des zones, Muraille). Les tours et boules de feu passent par
  le spawner de la ligne (`spawn_unit` kinds `tower` / `fireball`, qui renvoie le nœud) :
  la logique est branchée chez l'hôte seulement. Rayon Ardent, Charge (déplacée chez le
  propriétaire) et taille du Colosse passent par des RPC du héros.
- **Animations hors hôte** : compteurs d'attaques répliqués (`net_attack_count`).
  Flash, chiffres de dégâts, blessure et mort sont déduits des baisses de PV reçues.
- **Démarrage** : la partie se lance chez tous quand TOUS les joueurs ont fini héros
  et draft (`Match._net_player_ready` → `_net_begin`), avec le message « En attente des
  autres joueurs… ».
- Limites connues :
  - un joueur qui se déconnecte avant d'être prêt bloque le démarrage ;
  - les déconnexions en cours de partie ne sont pas gérées ;
  - un choix de level up peut « clignoter » une fraction de seconde (état de l'hôte
    envoyé juste avant de recevoir le choix).
- À tester (2 instances, en hôte et en client) :
  - héros, draft, attente puis départ simultané ;
  - côté client : sorts de chaque famille avec effets visibles chez l'hôte (et
    inversement), recharges sur la SpellBar ;
  - tours et Muraille visibles et attaquées partout ;
  - or, XP, level up et rank up côté client ;
  - envois de monstres, palier, vote 2v2, Saboteur, stun / slow sur le héros du client ;
  - victoire / défaite des deux côtés ; solo et coop inchangés.

### Repères visuels de ligne et de héros (fait — à valider)
- Retour de test : difficile de savoir si on regarde sa ligne ou celle de l'adversaire
  (surtout avec le même héros des deux côtés).
- Vue sur la ligne adverse : **cadre rouge** autour de la vue
  (`PlayerView._build_enemy_view_overlay()`).
- Chaque héros : **pseudo aux couleurs de son équipe** (équipe 1 bleue, équipe 2 rouge)
  au-dessus de la barre de vie (pseudo du salon en ligne, "J1"/"J2" en local) ; masqué
  à la mort (`hero._build_identity_markers()`). Icône de stun remontée au-dessus du pseudo.

### B3a Monde partagé — seul l'hôte simule (fait — à valider)
- Principe (B3) : l'hôte simule tout (vagues, monstres, dégâts, statuts, économie) ;
  chaque PC a l'autorité sur la position / vitesse / visée de SON héros et enverra ses
  intentions (sorts, envois, choix) ; les autres PC affichent. Hors ligne, Godot traite
  le jeu comme "serveur" → `Network.is_simulation_authority()` est vrai et les modes
  locaux sont inchangés.
- **Monstres** : `TeamLine.spawn_unit(data)` = point d'entrée unique (vagues neutres et
  monstres envoyés décrits par des données). En ligne, l'hôte passe par un
  `MultiplayerSpawner` (`TeamLine/UnitSpawner`, `spawn_function = _build_unit`) → même
  unité chez tous, avec un `MultiplayerSynchronizer` (position, vitesse, PV, 30 Hz).
  Hors hôte : pas d'IA ni d'attaque (`BaseUnit`), barre de vie suivie depuis les PV
  synchronisés ; disparition quand l'hôte détruit le monstre.
- **WaveSpawner** : hôte seulement ; stats des neutres en données (`_enemy_stats()`).
  Traits Élites (bouclier, résistance) appliqués chez l'hôte seulement.
- **Héros** : `OwnerSync` (autorité = PC du joueur : position, vitesse, visée) +
  `HostSync` (autorité = hôte : PV, PV max, mort). Un héros distant n'est pas déplacé
  localement ; auto-attaques chez l'hôte seulement ; chez le propriétaire, retour au
  point d'apparition au respawn. Archétype annoncé à tous (`hero.net_set_archetype`, RPC).
- **Base** : arrivées des monstres gérées chez l'hôte seulement.
- `Network.peer_of_player()`, `player_peers`, `is_simulation_authority()`,
  `make_synchronizer()`. Lignes nommées `Line{team}`, héros `Hero{pid}` (chemins
  identiques sur tous les PC).
- **Pas encore (B3b / B3c)** : sorts et envois des non-hôtes (désactivés), effets
  visuels / tours / zones de l'hôte non visibles chez les autres, animations d'attaque
  et de mort à distance, statuts (stun / slow) sur un héros distant, or / XP / niveaux /
  HUD des non-hôtes, fin de partie synchronisée.
- À tester (2 instances, héberger + rejoindre 127.0.0.1, lancer) : mêmes vagues des deux
  côtés ; chaque héros bouge chez l'autre avec son sprite ; les auto-attaques tuent les
  monstres chez les deux ; les PV des héros et des monstres baissent pareil partout ;
  solo / coop toujours OK.

### B2 Salon en ligne (fait — à valider)
- Autoload **`Network`** (ENet, port 7777) : héberger / rejoindre / quitter, salon tenu
  par l'hôte (équipe auto à l'arrivée, changement d'équipe validé, 2 max par équipe,
  4 joueurs max), lancement → `MatchConfig` "online" avec un seul joueur local par PC.
- **Écran Multijoueur** (`scenes/network/lobby.tscn`, construit en code) : pseudo,
  case "Jouer à la manette", Héberger (affiche ses IPv4, dont celle du VPN), Rejoindre
  (IP) ; salon à 2 colonnes d'équipe, "Rejoindre l'équipe N", "Lancer" (hôte, chaque
  équipe ≥ 1 joueur), "Quitter le salon". Pseudo, dernière IP et manette mémorisés
  (`user://settings.cfg` [network]).
- Menu : bouton "Multijoueur" activé ; retour au menu = déconnexion ; message si l'hôte
  part. Écran de fin en ligne : pas de "Rejouer". Console désactivée en ligne.
- **Limite B2** : chaque PC simule sa propre partie — les héros des autres sont visibles
  mais immobiles, les monstres ne sont pas les mêmes. Synchronisation = B3.
- À tester sur un seul PC : Godot → menu Débogage → "Exécuter plusieurs instances" → 2
  (ou plus) ; instance 1 "Héberger", instance 2 "Rejoindre" avec `127.0.0.1`. Puis entre
  amis via le VPN (Windows demandera d'autoriser le réseau au premier "Héberger").

### B1 Joueurs et périphériques découplés (fait — à valider en jeu)
- Avant : "joueur 0 = clavier/souris, joueur 1 = manette" codé en dur partout
  (`player_id == 0 / 1`). En réseau, chaque PC n'a qu'un joueur local, d'id quelconque.
- `MatchConfig.local_devices` (aligné sur `local_players`) + `PlayerInput` (statique) :
  `device_of(pid)`, `uses_gamepad()`, `uses_keyboard_mouse()`, `action_prefix()`,
  `primary_local_player()`.
- Remplacé dans : héros (`_device` au `_ready` ; héros non local = aucune entrée lue),
  PlayerView, roue radiale (+ dessin), sélection de héros, draft, level up, SpellBar,
  UI d'améliorations, écran de fin (pause par le premier joueur local), console (agit
  sur le premier joueur local).
- Aucun changement visible attendu. À tester : solo, survie, split screen et coop se
  jouent exactement comme avant (clavier/souris en haut, manette en bas).
- Fix dépendance circulaire MatchConfig → PlayerInput → GameManager : l'enum `Device`
  est dans `MatchConfig`.
- **Fantôme de placement privé** (retour de test) : en écran partagé, il n'apparaît que
  dans la vue du joueur qui place — calque de visibilité privé par joueur local
  (`PlayerInput.private_visibility_layer()`), `canvas_cull_mask` de chaque SubViewport =
  calque 1 + son calque privé.
- **Fantôme manette** : le stick le déplace (450 px/s à fond, `PAD_GHOST_SPEED`), le
  relâcher le laisse en place (avant : position = héros + stick → retour au centre).

## Phase 22 — Multi : une ligne par équipe (bloc A, encore en local)

Décisions (2026-10) : formats 2v2 / 3v3 / 4v4 ; **une ligne par équipe, défendue par
tous ses héros** ; les envois vont toujours dans la ligne adverse (en 4v4 : 2 sous-lanes,
apparition alternée — à faire) ; on doit pouvoir regarder la ligne adverse. Réseau
prévu : VPN (Radmin / Tailscale) + hôte qui fait autorité (bloc B). On vise le 2v2.

### 22.A Restructuration "lignes d'équipe" (fait — à valider en jeu)
- **`MatchConfig`** + `GameManager.setup_match()` : composition des équipes par mode
  (`solo`, `survival`, `splitscreen` 1v1, **`coop`** = 2 joueurs locaux sur la même
  ligne). 8 `PlayerState` (4v4 à terme).
- **Scène unique `Match`** pour tous les modes : un monde, une **`TeamLine`** par équipe
  (empilées, `LINE_SPACING` 1400), une **`PlayerView`** par joueur local (caméra +
  toute son UI). Écran partagé = 2 SubViewports qui partagent le même World2D.
  Anciennes scènes supprimées (`lane`, `main`, `splitscreen`, `survival`).
- **Monstres et tours appartiennent à une ligne** : `BaseUnit.player_id` → `team_id` ;
  groupes `line_{team}`, `line_enemies_{team}`, `line_units_{team}`, `heroes_team_{team}`,
  `towers_team_{team}`. Vagues neutres et compteur de vagues par équipe (`TeamState`).
- **Caméra dans PlayerView** (retirée du héros) : suit son héros, **Espace / R3 =
  regarder la ligne adverse**, molette / croix = zoom. Minimap à 2 rangées (ligne adverse
  en haut, la sienne en bas ; héros alliés bleus, adverses orange).
- **Ligne partagée** :
  - XP d'un kill (retour de l'utilisateur, façon Hero Line Wars) : complète pour chaque
    héros **vivant** de l'équipe à moins de **500 px** du monstre (se cacher ou être mort
    ne rapporte rien, un joueur peut prendre du retard) ; or : au tueur (sinon réparti).
    Vaut aussi en solo : un monstre tué loin de soi (par une tour) ne donne pas d'XP.
  - Vagues neutres : nombre × nombre de héros de la ligne (même pression par héros).
  - Taunt : attire vers le héros qui l'a lancé (`get_status_source`).
  - Regen de base, Kamikaze, minimap : tous les héros de l'équipe.
- Menu : bouton **"Coop local (2 joueurs)"**. Console : active en solo / survie / coop.
- **Placement des tours** (retour de test) : plus de recalage automatique au bord de la
  zone autorisée. Hors zone, le fantôme devient rouge et la pose est refusée (pas de
  cooldown) ; en smartcast, bref cercle rouge (`hero._is_valid_cast_position()`).
- **Fix income passif** (cassé depuis 21.4) : la création du timer d'income s'était
  retrouvée après le `return` de `consume_monster_send()` (insertion de code au milieu de
  `_ready()`) → code mort, aucun or passif. Remis dans `PlayerState._ready()`. Scan de tout
  le projet : plus aucun code inatteignable après return / break / continue.
- À tester :
  - **Solo / Survie** : identique à avant (une ligne, caméra, sorts, tours, envois dans
    sa propre ligne).
  - **Split screen 1v1** : 2 lignes empilées dans le même monde ; Espace (J1) / R3 (J2)
    pour regarder la ligne adverse ; les envois arrivent chez l'adversaire ; minimap à
    2 rangées.
  - **Coop local** : les 2 héros sur la même ligne, deux fois plus de neutres, chacun
    gagne toute l'XP, l'or au tueur ; le vote d'amélioration demande 2/2 (J2 vote à la
    croix ←/→).

## Phase 21 — Monstres (cf. `docs/MONSTERS.md`)

### 21.5 Les 5 monstres spéciaux + roue au clic (fait — à valider)
- **Sapeur** (T2) : cible les tours avant le héros, dégâts ×3 contre elles.
- **Chaman** (T2) : distance ; soigne de 6 PV/s les monstres de son équipe émettrice dans
  un rayon de 120 (petite onde verte quand il soigne).
- **Kamikaze** (T3) : fonce, explose au contact du héros ou d'une tour (30 dégâts, rayon
  60, onde orange) et meurt.
- **Assassin** (T3) : ignore les tours, aggro sur le héros jusqu'à 400 px.
- **Saboteur** (T3) : au premier coup sur le héros, bloque un sort actif au hasard (slots
  1-4) 4 s — voile violet sur le slot, cast refusé ; non cumulable.
- Roue : 2 pages (Grunt → Brute, Sapeur → Saboteur).
- **Roue au clic** (retour de test) : Tab ouvre/ferme (plus besoin de maintenir) ; clic
  gauche / droit sur un segment = 1 / max **sans fermer** ; molette ou **flèches
  cliquables** sous la roue = page ; clic hors de la roue ou Échap = fermer. Le survol ne
  change la sélection que sur l'anneau (viser les flèches ne la fait plus sauter).
- Infra : `BaseUnit.ignore_towers`, aggro redimensionnable, `heal()`, hook `_on_hit()` ;
  `hero.silence_random_spell()` / `get_silenced_slot()`.
- À tester (console `tier=3`, `gold=5000`) : Tab → page 2 via molette ou flèches ;
  Sapeur sur une tour ; Chaman au milieu de Grunts blessés ; Kamikaze au contact ;
  Assassin qui t'attrape de loin ; Saboteur → un slot violet 4 s, impossible à lancer.

### 21.4e Courbe de difficulté lissée (fait — à valider)
- Retour de test : monstres trop violents dès le niveau 1 (Bruiser et Tank).
- Principe documenté (MONSTERS.md §1b) : avec le focus, dégâts subis ≈ dégâts × temps de
  kill × n(n+1)/2 → **monstres individuellement faibles**, la menace vient du nombre
  ("débordé" = mort, pas "galère au niveau 1").
- Neutres : 20 PV / 2.5 dégâts → **16 / 1.2**. Envoyables : dégâts ÷~2 (Grunt 24 / 1.8,
  Archer 18 / 1.5, Brute 100 / 3, Assassin 40 / 8, …).
- **Paliers relatifs au déblocage** (`MonsterRoster._relative_mult()`) : les stats du
  tableau sont celles au palier où le monstre se débloque (avant : un monstre T3 prenait
  toujours ×3.2 sur ses stats "T1" — Kamikaze 30 → 96 dégâts).
- À tester : vague 1 → ~20-35% de PV perdus avec Bruiser / Tank ; une grosse vague ou un
  gros envoi reste dangereux ; la difficulté monte avec le nombre de monstres.

### 21.4d Économie des envois + paliers = arbre de technologie (fait — à valider)
- Retour de test : envois trop bon marché, Grunt/Archer trop forts pour les héros.
- **Coûts ×2.5 à ×3** (Grunt 25, Archer 30, … Saboteur 300) : en début de partie, ce
  sont surtout les neutres ; ~3 Grunts/min avec les revenus de départ.
- **Grunt 28 PV / 3.5 dégâts, Archer 22 PV / 3 dégâts** : à peine plus forts que les
  neutres (20 / 2.5).
- **Les paliers débloquent les monstres** : T1 = Grunt + Archer ; T2 (500) = + Coureur,
  Essaim, Sapeur, Brute, Chaman ; T3 (1500) = + Kamikaze, Assassin, Saboteur. Le bonus
  de stats par palier est conservé.
- Achat du palier : panneau U / Select, nouvelle section "Vos monstres envoyables
  (personnel)" (`PlayerState.unlock_next_monster_tier()`, signal `monster_tier_changed`).
  Navigation manette étendue au nouveau bouton.
- Roue : monstres verrouillés grisés avec "Palier T2/T3" (et "T2" au centre).
- Rappel en haut à gauche : "Vos monstres : T1".
- IA de survie : `AI_INCOME_BASE` 20 → 50 (compense la hausse des coûts).
- Clarification : le stock se recharge d'**une unité** toutes les X s, sans autre cooldown
  (colonne renommée "+1 toutes les" dans MONSTERS.md).
- Console : `tier=N`.
- À tester : début de partie → seuls Grunt / Archer envoyables, trop chers pour en
  spammer ; `gold=500` puis U → "Débloquer T2" → Coureur / Essaim / Brute deviennent
  envoyables dans la roue ; les Grunts envoyés sont tankables par le héros.

### 21.4c Tank Balayage, Archer nerfé, fix roue radiale (fait — à valider)
- **Tank** : ATK 4 → 5 + passif d'archétype **Balayage** (nouveaux champs
  `HeroArchetype.cleave_ratio` / `cleave_radius`, `hero._cleave()`) : les monstres à
  50 px de la cible prennent 50% des dégâts, nova grise. Cf. STATS.md "Passifs d'archétype".
- **Archer** (envoyable) : dégâts 8 → 4.
- **Fix roue radiale** : `_angle_to_index()` utilisait `posmod` (entiers en Godot 4) →
  angle tronqué au radian : frontières de segments décalées et dernier segment (Essaim)
  inatteignable. Remplacé par `fposmod`.
- À tester : Tank passe la vague 1 sans trop de casse, nova grise quand le coup touche
  plusieurs monstres ; la roue sélectionne exactement le segment survolé, Essaim compris.

### 21.4b Focus du héros + neutres moins agressifs au début (fait — à valider)
- Retour de test : Bruiser niveau 1 tué par la vague 1 (3 neutres 25 PV / 4 dégâts :
  ~75 dégâts potentiels pour 50 PV), aggravé par le ciblage "le plus proche" qui
  répartissait les coups entre des monstres encerclant le héros à même distance.
- **Focus** : `hero._pick_attack_target()` → monstre à portée avec le moins de PV,
  égalité → cible actuelle conservée, puis le plus proche.
- Neutres T1 : PV 25 → **20**, dégâts 4 → **2.5** (MONSTERS.md §2). Stats des héros
  inchangées (rééquilibrage après les tests multi).
- À tester : Bruiser niveau 1 passe la vague 1 en perdant ~20-25 PV ; le héros finit
  un monstre avant de passer au suivant.

### 21.4 Roster envoyable — données, stock, roue à pages, 5 monstres (fait — à valider)
- `MonsterRoster` (données des 10 monstres + paliers) ; jouables : **Grunt, Archer,
  Coureur, Brute, Essaim** (les 5 autres en 21.5, avec leur comportement).
- Stock par monstre dans `PlayerState` (max + recharge), envoi via
  `consume_monster_send()` (or, income `cost/10`, stock, stats).
- `lane.receive_monster()` remplace `receive_unit()` ; scènes melee / ranged utilisées
  comme gabarit, stats écrasées par le roster, visuel provisoire (teinte + taille).
- Coureur : flag `rush_base` (ignore héros et tours, fonce vers la base).
- Roue radiale à pages (molette / L1-R1), redessinée en continu : stock "x/max", arc de
  recharge, segments grisés si envoi impossible, coût rouge si or insuffisant.
  Clic droit / Y = "max" = autant que l'or **et** le stock le permettent.
- IA de survie : envoie des Grunts / Archers du roster (sans limite de stock).
- Stats changées : Grunt vitesse 60 → 90, Archer 80 → 90 (MONSTERS.md).
- Console : `stock` (remplit les stocks).
- À tester : Tab → 5 monstres avec stock ; envoyer 12 Grunts vide le stock (0/12, grisé)
  et l'arc se remplit (+1 toutes les 2 s) ; Essaim = 5 petits monstres verts ; Brute gros
  et lent ; Coureur jaune qui passe à côté du héros sans s'arrêter ; HUD income qui monte.

### 21.3 Effets des améliorations sur les vagues (fait — à valider en jeu)
- Les vagues d'une lane prennent les choix de l'équipe **adverse** (`_incoming_choices()`).
- **Nuée** : ×2.5 monstres (plafond appliqué au nombre de base → jusqu'à 30), PV/dégâts
  ×0.8, vitesse ×1.3, récompense ×0.8. **Brutes** : ×0.5 monstres, PV ×4, dégâts ×2,
  vitesse ×0.8, récompense ×4.
- **Siège** (T3) : PV/dégâts ×1.6, ciblent les tours avant le héros, dégâts ×3 contre
  les tours. **Élites** (T3) : PV/dégâts ×1.6, bouclier 30% PV à l'apparition, slows
  (valeur) et stuns (durée) réduits de 50%. Récompense ×1.5.
- Visuels provisoires (teinte + taille du sprite) en attendant les sprites dédiés.
- Console : `incoming <t2> [t3]` / `incoming reset` force les vagues reçues en solo.
- À tester :
  - `incoming swarm` → prochaine vague : beaucoup de petits monstres verts, rapides.
  - `incoming brutes` → peu de gros monstres rouges, lents et très résistants.
  - `incoming brutes siege` + poser une tour → les brutes l'attaquent même si tu es là,
    et elle fond vite.
  - `incoming swarm elite` → monstres dorés (bouclier) ; Slow Field / Champ de Stun moins
    efficaces sur eux.

### 21.2 Cagnotte d'équipe + vote d'amélioration (fait — à valider en jeu)
- `WaveUpgrades` (données : coûts T2 300 / T3 900, options Nuée/Brutes puis Siège/Élites).
- `TeamState` : `wave_tier` / `wave_choices`, vote (`propose_upgrade`, `cast_vote`,
  délai 15s = refus, majorité stricte 1/1 · 2/2 · 2/3 · 3/4), or revérifié à la
  validation, répartition équitable plafonnée (`_charge_team`).
- `scripts/ui/wave_upgrade_ui.gd` (CanvasLayer en code, créé par `lane.gd`) : panneau
  d'achat (U / Select), notification de vote avec barre de délai qui se vide
  (O/N ou croix ←/→), message de résultat, rappel "Vagues reçues / Vos vagues".
- HUD : "· Équipe : X" à côté de l'or quand l'équipe a plusieurs joueurs.
- **L'achat enregistre le tier mais n'a pas encore d'effet sur les vagues** → étape 21.3.
- Console : `teammate` (J2 simulé dans ton équipe, 200 or), `vote o|n` (J2 répond),
  `propose <option>` (J2 propose). La composition d'équipe modifiée par `teammate`
  n'est pas remise à zéro par "Rejouer" (relancer `teammate` pour annuler).
- À tester :
  - Solo : `gold=300` → `U` → choisir Nuée → achat immédiat, message vert, "Vos vagues :
    T2 Nuée", 300 or retirés.
  - Vote : `teammate`, `gold=200` → `U` → Brutes : notification "en attente", puis console
    `vote o` → validée, chacun paie 150 ; `vote n` → refusée ; ne rien faire 15s → refusée.
  - Répartition plafonnée : `teammate` (J2 : 200 or), `gold=1000`, acheter T2 (300) →
    chacun paie 150 ; puis T3 (900) : J2 n'a plus que 50 → il paie 50, toi 850.
  - J2 propose : `propose swarm` → notification avec Valider/Refuser et barre de délai.

### 21.1 Stats des neutres + scaling par niveau (fait — à valider en jeu)
- Monstre neutre T1 : PV 10 → **25**, dégâts 3 → **4**, vitesse **100** fixe (avant : 80 +
  5/vague — la valeur "180" des docs n'était plus appliquée depuis le refactor BaseUnit),
  or 5, XP 10.
- PV et dégâts × `(1 + 0.06 × (L − 1))`, L = **niveau moyen de l'équipe qui défend**
  (anti-snowball). Récompenses indépendantes du niveau.
- Nombre par vague : `min(3 + floor(vague / 2), 12)` (avant : 3 + vague, sans plafond).
- Exports `enemies_per_wave_base` / `speed_increase_per_wave` supprimés du WaveSpawner.
- À tester : les sorts ne one-shot plus les neutres (Fireball 25 = juste létale au niv. 1,
  plus à partir du niv. 2) ; vague 10 = 8 ennemis ; console `lvl=10` → les vagues
  suivantes ont +54% PV (≈ 38 PV).

## Phase 20 — Fortify : tours de défense

### 20.A Tours + monstres qui les attaquent (fait — à valider en jeu)
- Design validé (cf. SPELLBOOK "Fortify") : tours posées par sort (pas d'or),
  **1 par type**, durée de vie + PV, placement moitié de lane côté base, ne bloquent
  pas le passage, ~50% du DPS d'un héros. Base Shield / Reinforced Walls supprimés.
- `Tower` générique (`scripts/towers/tower.gd`, construite en code) : `on_tick` passé
  par le sort, cibles via Area2D interne (splitscreen OK), PV + barre de vie, arc de
  durée de vie, `remove()`.
- Sorts : **Tour d'Archer** (4 dégâts/s sur le plus proche, portée 220), **Tour de
  Givre** (slow 30% toutes les 2s, portée 140), **Tour de Brèche** (statut `vulnerable`
  +25% dégâts reçus, toutes sources, portée 130), **Maître Bâtisseur** (passif : tours
  +30% PV et durée, progresse avec le rang ; base +3 PV max **fixe**, cumul d'équipe →
  23 / 25 / 25 / 26 PV pour 1 à 4 joueurs).
- Monstres : layer `tower` ajouté à leurs AttackArea/AggroArea en code ; ciblage
  héros > tour > base ; `_get_attack_targets()` centralisé (BaseUnit + enemy_animated).
- Nouvelle layer physique 4 `tower`. Clés fixes ajoutées : `attack_interval`,
  `pulse_interval`.
- À tester (console : `spell fortify_archer_tower`, etc., `nocd`) :
  - Pose dans la moitié droite uniquement (indicateur bloqué au milieu de la lane).
  - Reposer une tour du même type → l'ancienne disparaît.
  - Les monstres s'arrêtent pour taper une tour à portée (si le héros n'est pas là),
    barre de vie qui baisse, tour détruite à 0.
  - Archer tire (trait jaune) ; Givre pulse (nova bleue, ennemis bleus) ; Brèche :
    les chiffres de dégâts sur les ennemis dans sa zone sont +25%.
  - Maître Bâtisseur équipé : "Base : 23 / 23", tours plus résistantes et durables.

### 20.B Ultis Fortify (fait — à valider en jeu)
- **Muraille** (`ulti_wall.tres`) : `Wall` (`scripts/towers/wall.gd`, StaticBody2D en
  code, nouvelle layer 5 `wall`) — arc de 200 px de rayon (~234°) autour de la base,
  10s. Bloque les monstres (`BaseUnit` : `collision_mask |= Wall.COLLISION_LAYER_WALL`),
  pas le héros.
- **Bastion** (`ulti_bastion.tres`) : `Tower.overcharge()` sur toutes ses tours (tick ×2,
  portée +50%, invulnérables, durée de vie remise au max et figée 10s, contour doré).
  Sans tour : pas de cast.
- **Mortier** (`ulti_mortar.tres`) : tour géante (`visual_scale` 1.8) 15s, obus
  télégraphiés de 30 dégâts (rayon 70) sur un ennemi au hasard à portée 350 toutes les 1.5s.
- **Les 15 ultis (5 familles × 3) sont codés.**
- À tester (console : `ulti ulti_wall` / `ulti_bastion` / `ulti_mortar`, `nocd`) :
  - Muraille : arc de pierre autour de la base, les monstres s'entassent contre, le héros
    traverse ; disparaît après 10s.
  - Bastion : poser 2-3 tours, `R` → contours dorés, tirs plus rapides, portée plus large,
    plus de dégâts subis ; sans tour → rien ne se passe, pas de cooldown.
  - Mortier : grosse tour orange, cercles rouges qui se remplissent puis explosent sur
    les ennemis.

## Phase 19 — Familles de spells restantes

Ordre : Assist → (Ultis) → Fortify en dernier (système de tours immobiles prévu).

### 19.0 Fix splitscreen — sorts qui touchaient l'autre lane (fait — à valider en jeu)
- Cause : Taunt, Charge (arrêt + impact), Vol de Vie, explosion du Bouclier de
  Rétribution, Execute/`cast_range` (`_find_nearest_in_range`) et Chain Lightning
  parcouraient `get_nodes_in_group("enemies"/"player_units")` — groupes globaux au
  SceneTree. Les deux lanes ayant les mêmes coordonnées, un sort pouvait toucher les
  ennemis de l'adversaire situés au même endroit dans son SubViewport.
- Fix : `hero.get_lane_hostiles()` filtre sur `player_id` (= lane du héros) ; tous les
  sorts concernés passent par elle. `ChainLightning._find_nearest()` reçoit la liste
  de candidats au lieu du SceneTree.
- Non concernés : zones (`Zone`), Fireball, auto-attaque — détection physique, isolée
  par SubViewport.
- À tester en splitscreen : les deux héros au même endroit de leur lane, lancer Taunt /
  Vol de Vie / Chain Lightning côté J1 → aucun effet sur les ennemis de J2.

### 19.1 Assist = passifs d'équipe (fait — à valider en jeu)
- Design : les passifs Assist profitent à **toute l'équipe** (cœur du jeu = multi).
  Slow Field reste un actif (exception assumée, à revoir plus tard).
- **Cumul d'équipe** (`TeamState`) : copies d'un même passif triées desc, pondérées
  1 / 0.5 / 0.25… (`TEAM_STACK_DECAY`). Total ≤ 2× la meilleure copie. Valeur pure
  (pas de bonus de famille). API : `get_team_passive_copies`, `get_best_team_passive`,
  `get_stacked_passive_value`.
- **Speed Boost supprimé** (`assist_speed_boost.tres`) — jugé trop faible pour être pick.
- **Frappes Givrantes** (`assist_frost_strikes.tres`, nouveau) : toutes les 5 auto-attaques
  réussies d'un héros, onde de givre centrée sur la cible → slow 30% / 2s / rayon 70.
  `slow_percent` cumulé sur l'équipe, plafonné à `slow_cap` 0.60. `hits_required` et
  `slow_cap` fixes (pas de scaling). Compteur `_frost_hit_count` par héros dans `hero.gd`
  (`_on_auto_attack_landed`). FX : nova bleue (réutilise `retribution_explosion.gd`,
  désormais avec `color` paramétrable → `hero._spawn_nova_fx(pos, radius, color)`).
  Cibles via `get_lane_hostiles()` (lane du héros uniquement).
- **Gold Rush** (`assist_gold_rush.tres`) : 0.10 → **0.20**, passif d'équipe.
  `PlayerState.add_gold()` multiplie l'or gagné par `get_gold_multiplier()`, fractions
  conservées (`_gold_remainder`). HUD : income affiché bonus inclus
  (`get_effective_income_per_tick()`), mis à jour quand un coéquipier change de sort.
- **StatusEffectManager** : statuts non cumulables → **le plus fort gagne** (avant : le
  dernier appliqué écrasait la valeur, un slow 30% pouvait remplacer un slow 40%).
- À tester :
  - Draft Assist → Gold Rush : HUD passe de "+5/20s" à "+6/20s" ; un kill (5 or) donne 6.
  - Frappes Givrantes : la 5e auto-attaque déclenche une nova bleue, les ennemis autour
    de la cible sont teintés bleu et ralentis ~2s. Le compteur repart à 0.
  - Slow Field + Frappes : un ennemi dans le Slow Field (40%) touché par une nova (30%)
    reste à 40%.
  - Icônes SVG absentes pour `assist_frost_strikes` / `assist_gold_rush` → fallback texte.

### 19.2 Système d'ulti + ultis DPS (fait — à valider en jeu)
- Design (cf. SPELLBOOK "Ultis") : 3 ultis par famille (Fortify plus tard, avec les
  tours). 12 fiches rédigées (DPS / Tank / Heal / Assist).
- **Cooldowns fixes** : `SpellLibrary.FIXED_KEYS` (dont `cooldown`) — `get_value()`
  renvoie la valeur brute. Corrige : le rank up et le bonus de famille **allongeaient**
  les cooldowns.
- **Touche ulti** : `R` (action `ulti`) / `R1` (`p2_ulti`, bouton 10). Zoom manette
  déplacé de L1/R1 vers la croix haut/bas. SpellBar : label "U" → "R", cooldown du
  slot ulti affiché.
- **Slot ulti dans hero.gd** : index `SpellBook.ULTI_SLOT` (4), 5e timer de cooldown,
  `SpellBook.get_spell_in_slot()` utilisé partout à la place de `active_spells[i]`.
- **Niveau 10** : 1 ulti par famille draftée. **Niveaux 20/30…** : rank up de l'ulti
  équipé uniquement (avant : 3 ultis au hasard, risque de remplacer le sien).
- **Météore** : zone télégraphiée 1s (mode `TELEGRAPHED` de `Zone`, jamais utilisé
  jusqu'ici) puis `damage + atk*0.3`, nova orange à l'impact. Smartcast / indicateur
  comme les autres zones.
- **Frénésie** : statuts `attack_speed_buff` (+100%) et `lifesteal` (20%) 6s. L'intervalle
  d'attaque est relu à chaque cycle (`_current_attack_interval()`), l'`AttackTimer`
  est relancé au cast pour un effet immédiat. Héros teinté orange.
- **Rayon Ardent** : `Line2D` 400×30 qui suit la visée 3s, héros immobile, tick 0.25s
  `(40 + atk*0.3) * 0.25` sur les ennemis touchés (lane du héros).
- `ulti_mass_heal.tres` resynchronisé (40% PV max équipe) mais **pas encore codé** :
  il peut être proposé si Heal est drafté et ne fera rien.
- À tester :
  - Drafter DPS → niveau 10 : carte DPS + cartes des autres familles (Heal = Soin de
    Masse inactif ; Tank/Assist : pas de carte tant que leurs ultis n'existent pas).
  - `R` (ou R1) : Météore → cercle rouge qui se remplit 1s puis explosion ; Frénésie →
    héros orange, attaque 2× plus vite, se soigne ; Rayon → faisceau orange qui suit
    la souris, héros bloqué 3s.
  - Niveau 20 : une seule carte "Rang 1 -> 2" pour l'ulti.
  - Manette : croix haut/bas zoome, R1 lance l'ulti.
  - Monter un sort de rang ne change plus son cooldown.

### 19.3 Ultis Tank (fait — à valider en jeu)
- **Séisme** (`ulti_earthquake.tres`) : `damage + atk*0.3` + stun 2s dans un rayon de
  180 autour du héros, nova brune.
- **Forteresse** (`ulti_fortress.tres`) : statut `invulnerable` 4s (héros teinté blanc
  bleuté) + taunt de **tous** les ennemis de la lane pendant 4s.
- **Colosse** (`ulti_colossus.tres`) : +50% PV max 8s, PV gagnés ajoutés aux PV
  courants ; sprite ×1.5 (tween 0.25s) ; auto-attaques avec knockback 250. Bonus intégré
  à `_recalculate_base_stats()` (`_colossus_health_bonus`) → compatible level up pendant
  l'effet. Fin : PV max restaurés, PV courants clampés. Coupé à la mort.
- À tester (console) : `ulti ulti_earthquake` / `ulti_fortress` / `ulti_colossus`, `nocd`, `R`.
  - Séisme : ennemis proches 💫 2s.
  - Forteresse : tous les ennemis de la lane foncent sur le héros, aucun dégât subi.
  - Colosse : globe HP max +50%, héros plus gros, ennemis repoussés à chaque coup ;
    après 8s retour à la normale.

### 19.5b Refonte Vol de Vie (fait — à valider en jeu)
- Problème : soin fixe (20 + 5% PV max) quel que soit le nombre de cibles → meilleur que
  Flash Heal même contre 1 ennemi, en infligeant des dégâts en plus.
- Nouvelle logique : `damage_per_target` 6 à chaque ennemi drainé (6 max, les plus
  proches), soin = `heal_per_target` 7 × nb ennemis + 5% PV max. Bruiser : 1 cible → 9.5,
  4 → 30.5, 6 → 44.5 (Flash Heal : 27.5). `max_targets` ajouté aux `FIXED_KEYS`.
- À tester : `spell heal_life_drain` → contre 1 ennemi le globe remonte peu ; au milieu
  d'une vague il remonte beaucoup ; plus de one-shot des ennemis de vague (6 < 10 PV).

### 19.5 Ultis Assist (fait — à valider en jeu)
- **Cri de Guerre** (`ulti_war_cry.tres`) : tous les héros vivants de l'équipe (toutes
  lanes) : statuts `damage_buff` +30% (auto-attaques) et `attack_speed_buff` +30%, 8s.
  Non cumulable avec Frénésie (le plus fort gagne).
- **Appel de la Horde** (`ulti_horde_call.tres`) : les unités envoyées par l'équipe
  (nouveau `unit.sender_team_id`, renseigné par `SpawnPanel` / `lane.receive_unit()`)
  gagnent +40% vitesse (`speed_buff`), +40% dégâts (`damage_buff`), bouclier 25% PV max,
  10s, aura rouge.
- **Ruée vers l'Or** (`ulti_gold_fever.tres`) : `TeamState.boost_kill_rewards(2, 15s)` →
  `enemy._on_death()` double or + XP des kills de vague de l'équipe.
- `BaseUnit._compute_attack_damage()` : calcul des dégâts d'attaque centralisé (buffs +
  debuffs), utilisé aussi par `enemy_animated.gd` (qui dupliquait la logique).
- **Tous les ultis DPS / Tank / Heal / Assist sont codés** (12/12). Reste : Fortify.
- À tester (console) :
  - `ulti ulti_war_cry` → `R` : héros orange, attaque plus vite et plus fort.
  - `ulti ulti_horde_call` : en solo, envoyer des unités (Tab) → elles apparaissent dans
    ta lane → `R` : elles deviennent rouges, plus rapides, avec bouclier.
  - `ulti ulti_gold_fever` → `R` puis `kill` : or/XP doublés pendant 15s.

### 19.4 Ultis Heal (fait — à valider en jeu)
- **Soin de Masse** (`ulti_mass_heal`) : chaque héros vivant de l'équipe (toutes lanes)
  soigné de 40% de **ses** PV max, nova verte sur chacun. Pas de soin de base (prévu en
  effet supplémentaire plus tard).
- **Ange Gardien** (`ulti_guardian_angel.tres`) : statut `guardian_angel` 6s, PV clampés à
  1 minimum dans `take_damage()`, héros teinté doré.
- **Fontaine de Vie** (`ulti_fountain_of_life.tres`) : zone posée (smartcast, portée 300),
  rayon 130, 8s, tick 1s : héros de l'équipe soignés `10 + 5% PV max`, ennemis −10.
- Ajout `hero._heal()` réutilisé (Frénésie, Soin de Masse, Fontaine, console `heal`).
- À tester (console) : `ulti ulti_mass_heal` / `ulti_guardian_angel` / `ulti_fountain_of_life`,
  `nocd`, `R`. Ange Gardien : se laisser taper par une grosse vague → reste à 1 PV 6s.

### 19.3b Rééquilibrage Heal + infobulles SpellBar (fait — à valider en jeu)
- Constat : les ennemis de vague ont **10 PV** (valeur par défaut de `BaseUnit`, aucune
  scène ennemie ne la surcharge) → tout sort ≥ 10 dégâts one-shot. À traiter avec le
  chantier roster de monstres.
- **Bouclier de Rétribution** : `shield_amount` 40 → 25 ; l'explosion **répartit** les
  dégâts absorbés entre les ennemis touchés (avant : la totalité à chacun → one-shot de zone).
- **Vol de Vie** : `total_damage` 30 → 20, `cooldown` 8 → 10.
- **Infobulle SpellBar** (souris, joueur 0) : survol d'un slot équipé → panneau au-dessus
  du slot : nom + rang, type (Actif / Passif / Passif d'équipe / Ultime) + famille,
  description (valeur pure, comme LevelUpScreen), recharge et portée. Détection par
  `get_global_rect().has_point(souris)` dans `_process` (robuste aux enfants qui
  captent la souris), texte reconstruit seulement si slot/spell/rang change.
- À tester : survoler chaque slot (dont l'ulti) ; slot vide → rien ; tooltip ne sort pas
  de l'écran ; le Bouclier n'one-shot plus un groupe ; Vol de Vie moins fort.

### Outil — Console de debug (fait — à valider en jeu)
- Autoload `DebugConsole` (`scripts/debug/debug_console.gd`). Solo + survie
  uniquement, builds debug uniquement. Touche `²` ou `F1` ; jeu en pause pendant
  l'ouverture ; historique ↑/↓.
- Commandes (`--` facultatif) :
  - `lvl+`, `lvl+N`, `lvl=N` — monte de niveau via l'XP (les écrans de level up
    s'enchaînent à la fermeture).
  - `xp+N`, `xp*N` — XP brute / multiplicateur de gains (`xp*1` pour annuler).
  - `gold+N`, `gold=N`, `gold*N` — or direct / multiplicateur de gains.
  - `base`, `base+N` — répare la base.
  - `heal`, `god` (invulnérable on/off), `kill` (tue la lane, gains inclus),
    `cd` (reset cooldowns), `nocd` (sans cooldown on/off).
  - `help spell` / `spells` (liste dynamique par famille, depuis `SpellLibrary` ; actifs
    et ultis sans handler marqués "non codé"), `spell <id> [1-4]`, `ulti <id>`,
    `rank <1-4|r>`.
  - Ctrl+V géré à la main (le paste natif du LineEdit ne passait pas).
- Ajouts dans le jeu : `PlayerState.debug_xp/gold_multiplier`, `SpellBook.force_equip()`,
  `SpellLibrary.get_by_id()`, `TeamState.heal_base()`, `hero.reset_cooldowns()`, statut
  générique `invulnerable` dans `hero.take_damage()` (réutilisable par Forteresse).
- Les multiplicateurs xp/or survivent à "Rejouer" (PlayerState persistant) : `xp*1`,
  `gold*1` pour revenir à la normale. La console les rappelle à l'ouverture.
- À tester : solo → `²` → `help` ; `lvl=10` puis fermer → écran ulti ; `ulti ulti_frenzy`
  puis `R` ; `nocd` → spam de sorts ; splitscreen → `²` ne fait rien.

## Phase 18 — Mode Survie & Améliorations visuelles

### 18.1 Mode Survie (fait)
- Nouveau `scenes/survival/survival.tscn` : `Node2D` + `survival.gd` + `Lane0` (instance `lane.tscn`,
  `spawn_enabled = false`) + `AIOpponent` (Node + `ai_opponent.gd`).
- `scripts/survival/survival.gd` : `_ready()` → `ai.init($Lane0)`, puis construit dynamiquement
  un `PanelContainer` (via `CanvasLayer`) ancré bas-gauche pour afficher l'or et l'income de l'IA.
  `ai.state_changed` → `_update_ai_label(gold, income_per_tick)`.
- `scripts/ai/ai_opponent.gd` :
  - Signal `state_changed(gold, income_per_tick)`.
  - `init(target_lane)` : crée un `Timer` calé sur `PlayerState.PASSIVE_INCOME_INTERVAL`, autostart.
  - `const AI_INCOME_BASE = 20` (4× le joueur) ; income réel = `AI_INCOME_BASE + income_level`.
  - `_spend_all()` : boucle `while gold >= MELEE_COST` → achète mêlée (10g) ou distance (20g, 35%
    aléatoire), `income_level += cost / 10` pour monter le palier IA, appelle `receive_unit()`.
  - L'IA dépense TOUT son or chaque tick, montée en puissance graduelle.
- `lane.gd` : export `spawn_enabled = true`. Si `false` : roue radiale Tab/LT désactivée,
  `hud.set_gold_visible(false)` dans `_ready()` et dans le guard `else`.
- `hud.gd` : `set_gold_visible(v: bool)` → `gold_label.visible = v`.
- `SceneManager` : `"survival"` ajouté au dict `SCENES`.
- `main_menu.gd` + `main_menu.tscn` : bouton "Survie" entre Solo et Split Screen,
  styles identiques aux autres boutons, `_on_survie_pressed()` → `SceneManager.goto("survival")`.
- En survie le joueur voit l'or / l'income de l'ordinateur (HUD bas-gauche) plutôt que son propre or.

### 18.2 Système d'income révisé (fait)
- `player_state.gd` : `PASSIVE_INCOME_INTERVAL 30.0 → 20.0`.
- `hud.gd` : chaînes "+%d/30s" → "+%d/20s" (2 occurrences).
- IA : `AI_INCOME_BASE = 20` (garantit 2 mêlées dès le premier tick + montée via `income_level`).

### 18.3 Visuels unités animées (fait)
- Nouveau `scripts/units/unit_visual.gd` (`extends AnimatedSprite2D`) :
  - Construit `SpriteFrames` à runtime depuis une texture strip 96×24 (4 frames × 24×24).
  - `FRAME_SIZE = 24`, `ANIM_FPS = 8.0`, animation `"walk"` en boucle.
  - `_process()` : flip_h selon `parent.velocity.x` (>5 → droite, <-5 → gauche).
  - `flash_attack()` : `modulate = Color(2.0, 1.4, 0.2)` → WHITE en 0.18s via Tween.
  - `texture_filter = TEXTURE_FILTER_NEAREST` pour rendu pixel-art net.
- `scenes/units/unit_melee.tscn` : `Visual` remplacé par `AnimatedSprite2D` + `unit_visual.gd`
  + `creature-sheet.png` (uid `h0crgnxkymcy`), `scale = Vector2(1.5, 1.5)`.
- `scenes/units/unit_ranged.tscn` : `Visual` remplacé par `AnimatedSprite2D` + `unit_visual.gd`
  + `creature-sheet (1).png` (uid `bclokgqensk4c`), `scale = Vector2(1.5, 1.5)`.
- `HealthBar` repositionné à `y = -24` (adapté à la taille ×1.5).

### 18.4 Flash d'attaque unités (fait)
- `base_unit.gd._on_attack_timer_timeout()` : track `var hit: bool`. Si `hit` → `get_node_or_null("Visual")`
  + guard `has_method("flash_attack")` → `visual.flash_attack()`. Flash orange-jaune `Color(2.0, 1.4, 0.2)`.

### 18.5 Icônes spell bar (fait)
- `spell_bar.gd` : ajout `_icon_rects: Array[TextureRect]`.
- Dans la boucle `_ready()` : crée un `TextureRect` par slot (`anchor_right/bottom = 1.0`,
  `EXPAND_IGNORE_SIZE`, `STRETCH_KEEP_ASPECT_CENTERED`, alpha 0.9, `MOUSE_FILTER_IGNORE`),
  ajouté via `panel.add_child()` puis `panel.move_child(icon_rect, 0)` pour le placer SOUS
  le `CooldownOverlay` (qui reste à l'index supérieur → grisé animé intact).
- `_set_slot_icon(slot_index, spell)` :
  - Construit `"res://assets/sprites/icons/{spell.id}.svg"`.
  - `ResourceLoader.exists(icon_path)` → `load()` si présent.
  - Icon trouvée : `icon_rect.texture = tex`, `SpellLabel.visible = false`.
  - Icon absente : `icon_rect.texture = null`, `SpellLabel.text = nom.substr(0,7)`, visible.
- `_on_spell_equipped` et `_on_spells_changed` appellent `_set_slot_icon()`.
- SVG importés via Godot depuis `assets/sprites/icons/` au premier lancement.

### 18.6 Attaque héros — 360° + délai de frappe + échelle sprite (fait)
- `hero.gd._find_nearest_enemy()` : suppression du filtre demi-espace avant
  (`facing.dot(to_body) < 0`) → le héros attaque l'ennemi le plus proche dans
  toutes les directions.
- `hero.gd._on_attack_timer_timeout()` : `hero_attacked` émis tout de suite
  (déclenche l'anim), dégâts appliqués après `ATTACK_HIT_DELAY = 0.25s` via
  `create_timer` — annulés si le héros est mort ou la cible libérée.
- Setter `archetype` : `attack_timer.start()` après `_recalculate_base_stats()`.
- `hero_archetype.gd` : nouvel export `sprite_scale: float = 1.0` ;
  `hero_visual.gd` l'applique à l'`AnimatedSprite2D` (fallback 1.0 si ≤ 0).
  `hero_ranged.tres` : `sprite_scale = 0.7` (kobold 148px trop grand).

### Fix — Main menu centrage (fait)
- `ContentBox` (VBoxContainer du menu principal) : `offset_left = -320`, `offset_right = 320`
  (640px de large, était 280px). Titre 64px (~600px) débordait à droite → apparaissait décalé.

## Phase 17 — Lane horizontale

### 17.1 Refactor orientation lane (fait)
- Lane passe de **verticale** (600×1200) à **horizontale** (1280×360) :
  ennemis spawn à **gauche** (x≈80), marchent vers la **droite** (base à x≈1200).
- `lane_constants.gd` : `LANE_WIDTH=1280`, `LANE_HEIGHT=360`,
  `LANE_MARGIN_TOP/BOTTOM=80` (désormais marges gauche/droite).
- `lane.gd._setup_lane_layout()` : `SpawnPoint=(80, 180)`, `Base=(1200, 180)`,
  `Hero spawn=(1000, 180)`. Background étendu (-1000 offset vertical, +2000 hauteur).
  Camera limits: x=[0,1280], y=[0,360]. Zoom=1.0 (viewport = largeur lane).
  - Solo 1280×720 : camera centre la lane à y=180, 180px de fond visible au-dessus/dessous.
  - Splitscreen 1280×360 : camera affiche exactement y=0–360.
- `base_unit.gd` : direction de déplacement fallback `Vector2.DOWN → Vector2.RIGHT`.
- `splitscreen.tscn` : `HBoxContainer → VBoxContainer`, VP `640×720 → 1280×360` chacun.
- `splitscreen.gd` : `extends HBoxContainer → VBoxContainer`, confinement souris `x>640 → y>360`.
- `minimap_draw.gd` : `MINIMAP_SIZE 140×280 → 280×80` (paysage proportionnel à 1280×360).
  Base et SpawnPoint repositionnés pour le layout horizontal.
- `minimap.tscn` : container offsets mis à jour pour 280×80.

### À tester
- F5 solo : lane horizontale, ennemis marchent droite vers la base.
- Splitscreen : deux lanes empilées haut/bas (1280×360 chacune), souris confinée en haut.
- Minimap : affichage paysage en bas à droite, base à droite, spawn à gauche.

## Phase 16 — Sprites & Animations

### 16.2 Sprites héros par archétype (fait)
- `assets/sprites/heroes/knight/` (idle, run, attack, hurt, death) → Tank (96×84px/frame, 7+8+6+4+12 frames).
- `assets/sprites/heroes/samurai/` (idle, run, attack, hurt) → Bruiser (96×96px/frame, 10+16+7+4 frames).
- `assets/sprites/heroes/kobold/` (idle, run, attack) → Distance (148×96px/frame, 6+8+5 frames).
- `resources/heroes/hero_archetype.gd` : 7 nouveaux exports (`sprite_idle/run/attack/hurt/death`, `sprite_frame_width/height`).
- `resources/heroes/hero_tank/bruiser/ranged.tres` : refs textures + tailles de frame.
- `hero.gd` : 3 signaux ajoutés (`archetype_loaded`, `hero_attacked`, `hero_took_damage`).
  - `archetype_loaded` émis dans le setter.
  - `hero_attacked` émis dans `_on_attack_timer_timeout()` quand une cible est touchée.
  - `hero_took_damage` émis dans `take_damage()` quand le héros survit.
- `scripts/hero/hero_visual.gd` (Node2D enfant du héros) : attend `archetype_loaded`,
  construit `SpriteFrames` à runtime (auto-détection frames via `texture_width / frame_width`),
  gère idle/run/attack/hurt, sync `modulate` depuis `$Visual` pour les flashes et statuts,
  flip_h basé sur `velocity.x`.
- `hero.tscn` : `$Visual` ColorRect rendu transparent (alpha=0, reste pour rotation/modulate),
  `HeroVisual` (Node2D, position y=-8) + `AnimatedSprite2D` ajoutés.

### 16.1 Sprites ennemis animés (fait)
- `assets/sprites/enemies/demon/` et `blood_monster/` (idle, walk, attack, hurt, death, 100×100px/frame).
  - Demon_A : idle=6, walk=8, attack=7, hurt=4, death=4 frames.
  - Blood Monster_A : idle=6, walk=8, attack=8, hurt=4, death=4 frames.
- `scripts/enemy/enemy_animated.gd` (extends enemy.gd) : construit `SpriteFrames` à runtime,
  états idle/walk/attack/hurt/death. flip_h basé sur `velocity.x`.
  - Mort : `_on_start_death_sequence()` override → joue "death", attend fin animation, puis `queue_free()`.
  - Attaque : override `_on_attack_timer_timeout()` → joue "attack", lock `_is_attacking` jusqu'à fin.
  - Hurt : lock 0.25s pour éviter que walk/idle écrase l'animation.
- `scenes/enemy/enemy_demon.tscn` et `enemy_blood_monster.tscn` : mêmes exports que enemy.tscn
  + textures pré-assignées, `AnimatedSprite2D` à la place du `ColorRect Visual`.
- `base_unit.gd` : `_on_start_death_sequence()` virtual remplace le `queue_free()` direct.
  Implémentation par défaut = `queue_free()` (comportement inchangé pour les unités non-animées).
- `wave_spawner.gd` : `enemy_scenes: Array[PackedScene]` — si non vide, pioche aléatoirement.
  Fallback sur `enemy_scene` (rétrocompatibilité). `lane.tscn` assigne `[demon, blood_monster]`.

## Phase 15 — Famille Heal

### Fixes post-Phase 15 (fait)
- **Splitscreen HP contamination** : `spell_bar.gd._ready()` → `hp_fill.material = hp_fill.material.duplicate()`.
  Cause : le ShaderMaterial était partagé entre les deux instances de SpellBar.
- **Shield explosion sur déplétion** : check `not has_status("shield") and _shield_timer != null` sorti
  du `if amount <= 0.0` → l'explosion se déclenche dès que le bouclier tombe à 0, même avec du dégât résiduel.
- **Shield durée** : 8s → 4s (status_manager + timer).
- **Shield UI** : barre grise `_shield_bar` dans le globe HP de SpellBar (`_update_shield_bar()` chaque frame).
  Ratio = `remaining_shield / max_health`, s'affiche depuis le haut du globe.
- **Manette zone indicator** : `aim.normalized()` → `aim` dans `_process()` —
  l'indicateur se déplace librement dans le cercle (pas bloqué au bord).
- **heal_healing_wave supprimé** (doublon de Flash Heal) → `heal_flash_heal` unique soin instantané Heal.

### 15.4 Bouclier de Rétribution (fait)
- `heal_retribution_shield.tres` : shield_amount 40, explosion_radius 120, cooldown 12.
- `hero.gd` : `_shield_accumulated: float`, `_shield_timer: Timer`, `_retribution_radius: float`.
- `take_damage` : `_shield_accumulated += absorbed`. Si bouclier épuisé + timer actif → `_trigger_retribution_explosion()`.
- `_cast_retribution_shield` : trigger explosion si bouclier déjà actif, pose `"shield"` 4s, démarre Timer expiration.
- `_trigger_retribution_explosion` : retire bouclier, AoE `_shield_accumulated` dégâts dans `_retribution_radius`, `_spawn_retribution_explosion_fx`.
- `_die()` : cleanup du timer + reset `_shield_accumulated`.
- `scripts/fx/retribution_explosion.gd` : Node2D avec cercle + arc doré `Color(1.0, 0.9, 0.2)` animé 0→1 en 0.25s.

### 15.3 Vol de Vie (fait)
- `heal_life_drain.tres` : total_damage 30, radius 150, cooldown 8.
- `hero.gd._cast_life_drain` : itère `enemies + player_units` dans radius. Guard `targets.is_empty() → return` avant cooldown.
  `dmg_per = total_damage / nb_cibles`. Soin = `total_damage + max_health * 0.05`. Flash violet ennemis, vert héros.
- `_spawn_drain_lines(targets)` : `Line2D` par ennemi de sa pos vers le héros, fade en 0.4s.

### 15.2 Sanctuary (fait)
- `heal_sanctuary.tres` : heal_per_tick 8, radius 90, duration 5, cooldown 14, cast_range 250.
- `hero.gd._cast_sanctuary` : zone posée via smartcast. `target_groups = [&"hero"]`, filtre `player_id`
  dans le Callable → soigne uniquement le héros allié. Soin = `heal_per_tick + max_health * 0.05`.
- `_zone_spell_ids` + `_zone_indicator_colors` mis à jour (vert `Color(0.2, 0.9, 0.3, 0.25)`).

### 15.1 Flash Heal (fait)
- `heal_flash_heal.tres` : heal_amount 25, cooldown 5.
- `hero.gd._cast_flash_heal` : soin = `get_value(heal_amount, -1, self) + max_health * 0.05`, clampé à `max_health`.
  Flash vert `Color(0.3, 1.0, 0.3)` → WHITE en 0.3s. Émet `hero_health_changed`.

### 15.0 Nettoyage heal_regeneration (fait)
- `resources/spells/heal_regeneration.tres` supprimé. SpellLibrary charge dynamiquement — aucun code à modifier.
- SPELLBOOK.md : entrée supprimée.

## Phase 14 — Spells Tank

### 14.3 Champ de Stun (fait)
- SPELLBOOK.md mis à jour (stun_duration 1.5, radius 100, cooldown 14, cast_range 250). `tank_stun_field.tres` créé.
- `hero.gd` : `_zone_spell_ids` + `_zone_indicator_colors` mis à jour (violet). `_cast_stun_field(spell, slot_index, cast_pos)` :
  zone PERSISTENT durée 0.1s / tick 0.05s → un seul tick, applique `"stun"` pour `stun_duration`s. Entrée dans `_cast_handlers`.

### 14.2 Charge (fait)
- SPELLBOOK.md mis à jour (charge_distance 200, knockback_force 350, damage 10, radius 80, cooldown 7).
  `tank_charge.tres` créé.
- `hero.gd._cast_charge` : invulnérabilité `armor = 1.0` pendant 0.15s, Tween de déplacement,
  callback : restore armor + dégâts + `apply_knockback(charge_dir, kbf)` sur tous dans radius.
- `_spawn_charge_trail(count)` : 3 ColorRect fantômes copiés du Visual, fade en 0.2s avec délai échelonné.
- Entrée dans `_cast_handlers`.

### 14.1 Taunt amélioré (fait)
- SPELLBOOK.md mis à jour (radius 250, duration 4, attack_debuff 0.30, cooldown 8). `tank_taunt.tres` resynchronisé.
- `base_unit.gd` :
  - `_physics_process` : guard `"taunt"` → cible `hero_{player_id}`, move + return (avant aggro normale).
  - `_on_attack_timer_timeout` : `final_damage *= (1 - attack_debuff_value)` si statut actif.
- `hero.gd._cast_taunt` : itère `enemies + player_units`, applique `"taunt"` + `"attack_debuff"` dans le rayon.
  Flash doré `Color(1.5, 1.2, 0.3)` → WHITE en 0.4s sur visual. Entrée dans `_cast_handlers`.

### Fixes post-Phase 14 (fait)
- **Stun bloque les attaques** : `base_unit.gd._on_attack_timer_timeout()` → guard `has_status("stun")`
  en tête. Avant : les ennemis stunned continuaient d'attaquer malgré l'immobilisation.
- **Charge s'arrête au premier ennemi** : `_cast_charge` calcule `stop_dist` avant le Tween en
  projetant chaque ennemi sur `charge_dir` (filtrage latéral ≤ radius). S'arrête à
  `proj - radius * 0.5` du premier ennemi sur la trajectoire. `travel_time` proportionnel
  à `stop_dist / charge_dist`. Sans ennemi sur la trajectoire : charge la distance complète.

### 14.0 Knockback système dans BaseUnit (fait)
- `base_unit.gd` : `_knockback_velocity: Vector2`, `KNOCKBACK_FRICTION = 800.0` px/s².
- `_physics_process` : si `_knockback_velocity.length() > 10.0` → velocity = knockback, décélère
  de `KNOCKBACK_FRICTION * delta` par frame, `return` (ignore mouvement normal). Sinon reset.
- `apply_knockback(direction, force)` : méthode publique. Hero uniquement côté émetteur — BaseUnit côté récepteur.

## Phase 13 — Spells DPS avancés + Smartcast + Cast Range

### 13.5.3 Scaling dans les cast handlers (fait)
- `fireball.gd` : `caster_hero = null` → `_ready()` appelle `get_value(spell, "damage", -1, caster_hero) + caster_hero.attack_damage * 0.3`.
- `chain_lightning.gd` : `get_value(spell, "damage", -1, caster) + caster.attack_damage * 0.3`.
- `hero.gd._cast_execute` : `get_value(spell, "damage", -1, self) + attack_damage * 0.3`.
- `hero.gd._cast_fire_pit` : `get_value(spell, "damage_per_tick", -1, self)` (bonus famille, pas de +atk).
- `hero.gd._cast_slow_field` : `get_value(spell, "slow_percent", -1, self)` (bonus famille si pertinent).
- CLAUDE.md mis à jour avec les règles de scaling (dégâts directs / soin / reste).

### 13.5.2 SpellLibrary.get_value() avec hero optionnel (fait)
- `get_value(spell, key, at_level=-1, hero=null)` : si hero fourni et
  `archetype.primary_spell_family == spell.family`, multiplie par `primary_family_bonus`.
  Rétrocompatible — tous les appels existants sans hero retournent la même valeur.
- `format_description(spell, at_level=-1, hero=null)` : passe hero à get_value.
  Callers UI (LevelUpScreen, SpellBar) n'en passent pas → valeur pure affichée intentionnellement.

### 13.5.1 HeroArchetype — bonus de famille (fait)
- STATS.md : section "Bonus d'archétype sur les spells" ajoutée (tableau multiplicateurs,
  règles d'implémentation, distinction famille vs stat-bonus).
- `hero_archetype.gd` : `primary_spell_family: StringName` + `primary_family_bonus: float` (groupe "Bonus de famille de spell").
- .tres mis à jour : Tank (Tank × 1.2), Bruiser (DPS × 1.1), Distance (DPS × 1.2).

### 13.4 Execute (fait)
- `dps_execute.tres` créé : damage 15, execute_multiplier 3 (fixe), execute_threshold 0.15 (fixe),
  cooldown 6, cast_range 120.
- `hero.gd._cast_execute(spell, slot_index)` : `_find_nearest_in_range(cast_range)` → null-guard,
  dégâts × 3 si `target.health / target.max_health < threshold` (cast en BaseUnit, valeurs lues
  depuis `spell.base_values[key]` directement — ne scalent pas). Flash rouge intense
  `Color(2.0, 0.1, 0.1)` → WHITE en 0.2s via Tween. Entrée dans `_cast_handlers`.

### 13.3 Puit de Feu (fait)
- `dps_fire_pit.tres` créé : damage_per_tick 8, radius 70, duration 4, cooldown 10, cast_range 300.
- `_zone_spell_ids` mis à jour : `[assist_slow_field, dps_fire_pit]`.
- `_zone_indicator_colors` : `dps_fire_pit → Color(1.0, 0.4, 0.1, 0.25)`.
- `hero.gd._cast_fire_pit(spell, slot_index, cast_pos)` : `ZoneFactory.spawn_persistent_zone()`
  tick 1.0s, `take_damage(damage_per_tick, player_id)`. Visuel rouge-orangé. Zone posée via smartcast.
  Entrée dans `_cast_handlers`.

### 13.2 Chain Lightning (fait)
- SPELLBOOK.md mis à jour (valeurs finales : damage 20, cooldown 2.5, chain_count 2, chain_range 150,
  damage_falloff 0.65, cast_range 200). `dps_chain_lightning.tres` resynchronisé.
- `scripts/spells/chain_lightning.gd` (`class_name ChainLightning extends Node2D`) :
  - `static func cast(parent, caster, spell)` : trouve la cible initiale dans `cast_range`, construit
    la liste de rebonds (ennemi le plus proche dans `chain_range`, sans répétition), applique
    `take_damage(base_damage * falloff^i, caster_pid)` sur chaque cible.
  - Instancie et ajoute le nœud visuel dans `parent`. Tween `_alpha` 1→0 en 0.3s → queue_free.
  - `_draw()` : segments `draw_line` bleu électrique `(0.4, 0.7, 1.0)` 3px + cercles aux cibles.
    Positions en world-space converties en local via `pos - global_position`.
- `hero.gd` : `_cast_chain_lightning(spell, slot_index)` → `ChainLightning.cast()` + start cooldown.
  Entrée dans `_cast_handlers`. `cast_range > 0` assuré par le guard dans `_try_cast_slot`.

### 13.1 GameSettings + Smartcast (fait)
- `scripts/autoload/game_settings.gd` (autoload `GameSettings`) : `smartcast: bool` (défaut `true`),
  chargé/sauvegardé dans `user://settings.cfg [input] smartcast`. `save_smartcast(bool)` fusionne
  avec les valeurs audio existantes (charge avant de sauver).
- `project.godot` : `GameSettings` enregistré comme autoload.
- `main_menu.gd` : CheckBox "Smartcast (sorts de zone posés directement)" créée programmatiquement
  dans le VBox du panel Options (avant CloseButton). Connectée à `GameSettings.save_smartcast()`.
- `hero.gd` : `_zone_indicator_colors: Dictionary`, `_pending_zone_slot: int`, `_zone_indicator: Node2D`.
  - `_handle_zone_cast(spell, slot_index)` : smartcast ON → cast immédiat sous la souris (clampé à
    cast_range). smartcast OFF ou manette → placement en deux temps : première pression → indicateur,
    même slot → confirmer, Echap (p0) ou p2_modifier (p1) → annuler sans cooldown.
  - `_create_zone_indicator(spell)` : Node2D avec `zone_indicator.gd` (cercle + arc), positionné dans
    la lane (world-space). `_destroy_zone_indicator()` : queue_free + reset vars.
  - `_clamp_to_range(target_pos, max_range)` : clamp distance hero→pos à max_range.
  - `_process()` : met à jour `_zone_indicator.global_position` chaque frame (souris ou stick droit,
    clampé à cast_range). Manette : indicateur centré sur le héros à la création, déplacé au stick.
- `scripts/ui/zone_indicator.gd` : Node2D standalone avec `radius`, `color`, `_draw()` cercle + arc.
- `_cast_slow_field(spell, slot_index, cast_pos)` : signature mise à jour (plus `global_position`).

### 13.0 cast_range dans SpellData (fait)
- `spell_data.gd` : nouveau champ `@export var cast_range: float = 0.0`.
  `0.0` = pas de limite (projectiles, passifs, sorts sur soi). `> 0` = portée en px.
- SPELLBOOK.md mis à jour : `cast_range` documenté pour chaque spell. Nouvelles entrées
  `dps_fire_pit` et `dps_execute` ajoutées (non implémentés encore).
- `.tres` mis à jour avec `cast_range` ≠ 0 : `dps_chain_lightning` (200), `assist_slow_field` (300),
  `ulti_meteor_strike` (400). Les autres à 0.0 utilisent la valeur défaut.
- `hero.gd` : `_zone_spell_ids: Array[StringName]` pour les sorts de zone posée (bypass check cible).
  `_find_nearest_in_range(range) -> Node2D` : cherche dans `enemies + player_units`.
  Guard dans `_try_cast_slot` : si `cast_range > 0` et sort non zone → vérifie cible → annule
  sans cooldown si absente.

## Pistes futures

### Priorités (ordre décidé 2026-10)
1. **Roster de monstres** (`docs/MONSTERS.md`) : stats + scaling par niveau, cagnotte +
   vote, types T2 / traits T3, puis roster envoyable par joueur. Sprites dédiés pour
   tous les monstres, y compris chaque type de neutre.
2. **Test réel en multi online** — 1re session faite le 2026-10-13 (retours très
   positifs) → corrections de bugs + **équilibrage** à partir des retours.
3. **Phase polish visuel (en cours)** — formats et packs dans `docs/ASSETS.md`
   (§ « Packs disponibles et plan d'intégration »), crédits dans `CREDITS.md`.

   **Fait (2026-10-13 / 14)** : ✅ casting HAS (héros paladin / swordsman / hunter,
   neutres skeleton / zombie, Nuée spider / imp, Brutes troll / cyclop, Élites = `_1`,
   roster envoyable avec toutes ses animations) ; ✅ icônes des créatures dans la roue ;
   ✅ 34 icônes de sorts (SpellBar + cartes de level up) ; ✅ Nexus Stone Castle (drapeau
   aux couleurs de l'équipe, états de dégâts, effondrement) ; ✅ tours Pixel Defenders
   (+ fantôme de placement) ; ✅ barre de sorts Foozle (cadre retouché, 5 cases) ;
   ✅ décor de ligne Kenney Tiny Town ; ✅ portail d'apparition + fondu des monstres ;
   ✅ `CREDITS.md`.

   **Reste à faire — ordre proposé (2026-10-14)** :
   1. **Menus en pixel art** — pack **Kenney UI Pack Pixel Adventure**
      (`kenney_ui_pixel_adventure`, choisi le 2026-10-14 : plus complet que les panneaux
      Foozle, même style que le décor) : **Theme** Godot commun (StyleBoxTexture 9-slice)
      — panneaux **bois** (accord avec la barre Foozle), plaques parchemin à coins en métal pour les titres (bannière rouge pliée écartée)
      (VICTOIRE / DÉFAITE, « Niveau N ! »), cadres à bordure verte / rouge pour le vote,
      cadres ronds pour les portraits. Écrans : level up, améliorations + vote, menu
      Échap, tableaux des scores (fin de partie et Alt / L3), sélection du héros, draft,
      salon multijoueur, menu principal (+ fond animé Foozle `Main Menu animated
      background 1..40`, 480×270).
      Touches à l'écran : **Kenney Input Prompts** (`kenney_input_prompts`, clavier /
      souris + Xbox) — barre de sorts et rappels de commandes.
      - ✅ (2026-10-14, à valider) Theme `MenuTheme` (`scripts/ui/menu_theme.gd`) ; level
        up, menu Échap, écran de fin, tableau Alt / L3, panneau d'améliorations + vote.
      - ✅ (à valider) **Sélection du héros simplifiée** : portrait animé sur cadre,
        accroche, forces / faiblesses (`strengths` / `weaknesses` des archétypes,
        `docs/STATS.md` § Présentation) ; stats chiffrées dans l'infobulle « ? ».
      - ✅ (à valider) **Draft** : cartes de famille (couleur, rôle, icônes des sorts, coche).
      - ✅ Menu principal habillé (fond animé) ; ✅ (2026-10-14, à valider) **salon
        multijoueur** : même fond animé, panneau parchemin, colonnes d'équipe en bois aux
        couleurs d'équipe, IP de l'hôte copiable, navigation manette, Échap / B = retour.
   1b. **Menu principal — structure (✅ 2026-10-14, à valider)** : Solo (Didacticiel
      barré « Coming soon », Bac à sable, Survie) · Multijoueur local (Coop, Versus) ·
      Multijoueur · Grimoire (Bestiaire, Sorts, Héros) · Options · Crédits · Quitter ;
      navigation manette, Échap / B = retour. Options : + cercle de portée, flèche de
      cible (actifs par défaut, aussi dans le menu Échap), plein écran, aide des
      contrôles (icônes Input Prompts), remappage barré « Coming soon ». Crédits :
      CREDITS.md + licence Godot (obligatoire). Captures : `docs/previews/menu_*.png`.
      **Reste** :
      - ✅ (2026-10-14, à valider) **Grimoire** généré depuis les données du jeu : Sorts
        (onglets par famille + Ultis, valeurs aux rangs 1 / 3 / 5), Bestiaire (vagues
        neutres + améliorations, monstres envoyables animés), Héros (stats complètes) ;
      - habillage visuel (fond animé Foozle, logo) ;
      - **Didacticiel** : scénario en cours d'écriture dans `docs/TUTORIAL.md` (source de
        vérité : partie guidée, guide à portrait + bulles, 15 étapes, garde passif en
        partie libre) ; **remappage des touches**.
   1c. **Effets de sorts et de combat** — ✅ 1re passe (2026-10-14, à valider) :
      `SpriteFx` + `NetFx.sprite` (Super Pixel Effects Gigapack + VFX Free Pack de
      CodeManu ; tableau des usages dans `docs/ASSETS.md`). Feu au sol, givre en zone,
      impacts d'auto-attaque, boule de feu animée, explosions, buffs, étoiles
      d'étourdissement (remplacent 💫). ✅ 2e passe (à valider) : gerbes de glace (Slow
      Field, givre), Rayon Ardent (cristal recoloré en feu), sphère de protection,
      colonne de lumière à la réapparition, Muraille en pierre, icônes de statut
      au-dessus des unités, socles, icônes de touches dans la barre de sorts.
      Retours du mini-test (2026-10-14, à valider) : héros dessiné au-dessus des tours et
      des monstres + contour à la couleur de l'équipe ; réapparition = colonne de
      lumière courte, translucide, attachée au héros ; Muraille = mur droit devant le
      château ; curseur personnalisé (main pointeur). Originaux `assets/sprites/effects/` supprimés.
      Aussi : HUD en blocs (vague + améliorations / bases / or + familles), feu au sol
      en petites flammèches, soin visible sur la base, stats du héros retirées de la
      barre de sorts, pause pendant le choix de sort en solo.
   2. **Petits éléments d'interface en jeu** :
      - icônes de statut à la place de l'emoji 💫 (stun), + slow / bouclier :
        RPG Asset Pack 2 (`rpg_asset_pack_2`, ~16 icônes d'état) ;
      - cadre de minimap Foozle (`HUD/Minimap/MinimapFrame` + `MinimapBackground`) ;
      - socles allié / ennemi sous les personnages (Foozle `Character underlay
        Friendly / Enemy`, 18×7) ;
      - (glyphes de touches : cf. Input Prompts au point 1).
   3. **Export + test réel n°2** : rien n'a été testé à plusieurs depuis le test n°1
      (corrections, équilibrage, polish).
   4. **Sons** (mis de côté) : les 19 sons de Pixel Defenders (`pixel_defenders/Audio` :
      tir de tour, tour posée, monstre détruit, vagues 1-3, alerte, game over, clics,
      pause) ; bus Musique / Effets séparés (le réglage de volume agit aujourd'hui sur
      Master).
   5. **Visuels manquants** :
      - **Muraille** : aucun segment de mur dans les packs (dessinée en code) — piste :
        murs de Kenney Tiny Dungeon (`kenney_tiny_dungeon`, lignes 0-4) ;
      - accessoire du trait **Siège** (teinte ocre provisoire) ;
      - **portraits de héros** (Foozle `Character Icons`, ou icônes HAS 32 px) et
        **icônes de familles** (draft, pastilles du HUD) ;
      - décor enrichi (Tiny Dungeon : torches, tonneaux, coffres, ruines près du portail).
   6. **Nettoyage** une fois le style HAS confirmé : anciens sprites `assets/sprites/heroes/`
      (knight, samurai, kobold), `assets/sprites/enemies/` (demon, blood_monster),
      `creature-sheet*.png`, et les packs non utilisés (s4m_ur4i).
4. **Mode spectateur (multi en ligne)** — ajouté le 2026-10-15, estimé à 1-2 sessions.
   L'hôte simule déjà tout et diffuse l'état : un spectateur = un client qui reçoit tout
   et n'envoie rien ; arrivée en cours de partie via le mécanisme de reconnexion (B3c).
   Pas de brouillard de guerre → rien à cacher.
   - **Salon** : colonne « Spectateurs » (équipe -1), hors `MAX_PER_TEAM` et hors
     condition de lancement.
   - **Vue spectateur** (le gros morceau) : caméra libre entre les deux lignes + zoom +
     suivi d'un héros au choix ; HUD en lecture seule (PV des bases, vagues, niveau / or
     de chaque joueur), minimap, tableau des scores (Alt).
   - **Audit « 1 PC = 1 joueur »** (le vrai risque) : `peer_to_player.get(my_peer_id(), 0)`
     dans `Network._start_match` fait aujourd'hui d'un PC inconnu… le joueur 0 ; HUD, panneau
     d'améliorations, notifications de vote, écran de fin supposent un joueur local ; l'hôte
     ne doit pas attendre la scène d'un spectateur, et son départ n'est pas un abandon.
   - Test : 3 instances minimum (hôte + joueur + spectateur), possible en local.
5. **Mode 4v4 — une ligne en Y par équipe** (objectif final) — ajouté le 2026-10-15.
   L'économie suit déjà la taille des équipes (vagues ×nombre de héros, améliorations de
   vagues par joueur, palier de monstres perso) ; l'essentiel du travail est la carte et
   la charge réseau.
   - **Ligne en Y** : deux branches côté portails qui se rejoignent en un tronc jusqu'au
     château. Version simple : toute la zone de la ligne reste praticable (comme
     aujourd'hui, le chemin n'est qu'un décor), seuls changent :
     - `TeamLine` : taille de la ligne (plus haute), **2 points d'apparition / portails** ;
     - **déplacement des monstres** : aujourd'hui en ligne droite vers le château
       (`BaseUnit` → `direction_to(base)`) — dans un Y ils couperaient l'angle entre les
       branches → suivre des **points de passage** (branche → jonction → tronc) ;
     - `WaveSpawner` et envois : répartition entre les deux branches (apparition alternée,
       décidée en Phase 22 ; ou choix de la branche à l'envoi ?) ;
     - `LaneDecor` : chemin en Y (tuiles du chemin + coudes) ; minimap, caméra, écart
       entre les deux lignes (`LINE_SPACING`), placement des 4 héros au départ ;
     - choix de la carte au lancement selon le format (2v2 = ligne droite, 4v4 = Y).
   - **Réseau / salon** : `Network.MAX_PLAYERS` 4 → 8, `MAX_PER_TEAM` 2 → 4 ; salon à
     4 places par équipe ; tableau des scores et HUD d'équipe à 4 joueurs.
   - **Le vrai risque — charge** : avec 4 héros par ligne, les vagues sont ×4 → bien plus
     d'unités à synchroniser vers 7 clients (positions 20 Hz). À mesurer en vrai (vu en
     test n°1 : ralentissements chez les clients sur les grosses vagues, déjà optimisés
     une fois) ; plafonds d'unités ou envois groupés si besoin.
   - **Équilibrage à revoir** : PV de la base (30 fixes), partage de l'XP entre 4 héros
     sur une même ligne, nombre de neutres par héros, income.

### Améliorations de spell par rang (SpellModifier)
- Tous les X rangs d'un spell, choix d'une **amélioration passive** sur ce spell
  (squelette `SpellModifier` déjà présent dans `resources/spells/spell_modifier.gd`).
- Idées déjà notées : tours Fortify → +1 tour posable du même type ; Soin de Masse →
  soigne aussi la base.

### Gros chantier — Roster de monstres + arbre de tiers (style Hero Line Wars)
**Conception en cours → voir `docs/MONSTERS.md`** (décisions 2026-10 : vagues neutres
scalées sur le niveau moyen de l'équipe qui défend, récompenses indépendantes du niveau,
3 tiers avec choix définitif Nuée/Brutes puis Siège/Élites, cagnotte à répartition
équitable plafonnée, vote à majorité stricte avec délai 15s = refus). Le texte ci-dessous
est la note d'origine.

Objectif final : remplacer les 2 unités envoyables actuelles (Mêlée / Distance) par
un vrai roster façon Hero Line Wars.
- ~10 monstres de base (tier 1), chacun avec une identité propre (stats, rôle,
  coût, income apporté, visuel animé).
- Un **arbre de monstres** : des améliorations achetées débloquent des monstres
  de tiers supérieurs (plus chers, plus forts, plus d'income).
- Impacts prévisibles : `spawn_panel.get_wheel_entries()` dynamique (selon les tiers
  débloqués), roue radiale à plus de segments ou à pages, données des monstres en
  `Resource` `.tres` (même pattern que `SpellLibrary` / `HeroLibrary`), source de
  vérité dédiée type `docs/MONSTERS.md`, IA de survie à adapter (achats par tier),
  équilibrage de `PlayerState.add_income()` par monstre.
- **Arbre de tiers par joueur** (décidé) : cohérent avec l'income, déjà par joueur
  (`PlayerState.income_level`). Chaque joueur débloque ses propres tiers → stocké
  dans `PlayerState`.
- **Amélioration de la vague neutre** (décidé) : upgrade **chère, au niveau de
  l'équipe** (`TeamState`), avec éventuellement une **cagnotte commune** où chaque
  joueur de l'équipe contribue son or jusqu'à atteindre le prix. Elle renforce les
  vagues neutres (`WaveSpawner` : stats, nombre, voire composition par tier).
  **Offensive** (décidé) : elle renforce les vagues neutres qui arrivent **chez
  l'équipe adverse**, jamais les siennes. Aujourd'hui chaque lane a ses propres
  vagues qui attaquent son propriétaire → le `WaveSpawner` d'une lane devra lire le
  niveau d'upgrade de l'équipe **adverse**.
- À cadrer :
  - Les vagues neutres puisent-elles dans le roster de monstres (par tier) ?
  - Cagnotte : contribution libre ou parts imposées ? Remboursement si non atteinte ?
- Icône héro à gauche du globe HP dans la SpellBar, avec le niveau dessus.
- Tours (construction, ciblage, upgrades).
- Multi-lignes / `PlayerState` (cf. "Notes pour les phases futures" dans
  `docs/ARCHITECTURE.md`) — pour le passage en 2v2+.
