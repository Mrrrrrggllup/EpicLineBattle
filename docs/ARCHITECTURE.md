# Architecture

## Vue d'ensemble
Epic Line Battle est un jeu 2D top-down (Godot 4.6, renderer Compatibility).
Le gameplay s'articule autour d'une **ligne** (lane) verticale : les ennemis
spawnent en haut et avancent vers la base en bas, le héros se déplace
librement sur le terrain pour les intercepter.

## Autoloads (singletons globaux)
- **SceneManager** (`scripts/autoload/scene_manager.gd`) : centralise la
  navigation entre scènes.
  - `SCENES: Dictionary` : map `scene_name → res://...tscn` (main_menu, solo,
    splitscreen).
  - `goto(scene_name)` : `change_scene_to_file(SCENES[scene_name])`.
  - `reload()` : `reload_current_scene()` — utilisé par `game_over_screen.gd`
    pour le bouton "Recommencer".
- **EventBus** (`scripts/autoload/event_bus.gd`) : bus de signaux globaux,
  sans état ni logique. Les systèmes communiquent via ces signaux plutôt que
  par appels directs entre noeuds. Tous les signaux per-joueur ont `player_id`
  en premier paramètre ; les receivers filtrent sur leur propre `player_id`.
  - `wave_started(player_id: int, wave_number: int)`
  - `base_health_changed(player_id: int, current_health: int, max_health: int)`
  - `base_destroyed(player_id: int)`
  - `gold_changed(player_id: int, new_gold: int)`
  - `hero_xp_changed(player_id: int, current_xp: float, xp_required: float, level: int)`
  - `hero_leveled_up(player_id: int, new_level: int)`
  - `hero_health_changed(player_id: int, current: float, max: float)`
  - `wave_countdown(player_id: int, seconds_left: float)`
  - `spells_changed()` : émis par `SpellBook.apply_choice()` après tout
    équipement ou rank up — `PassiveHandler` l'écoute pour recalculer les
    passifs du héros.
  - `hero_health_changed(current: float, max: float)` : émis par `hero.gd`
    dans `take_damage()` et `_on_respawn_timer_timeout()` — `SpellBar` l'écoute
    pour mettre à jour le globe de vie.
  - `spell_equipped(slot_index: int, spell: SpellData)` : émis par
    `SpellBook._do_apply_choice()` quand un nouveau spell est placé dans un
    slot actif (pas les rank-up) — `SpellBar` l'écoute pour afficher le nom.
  - `spell_cooldown_updated(slot_index: int, remaining: float, total: float)` :
    déclaré pour usage futur (multi-slot cooldowns) ; le cooldown du slot 0
    est actuellement lu directement depuis `hero.SpellTimer` dans
    `SpellBar._process()`.
- **GameManager** (`scripts/autoload/game_manager.gd`) : coordinateur léger.
  - `game_mode: String` ("solo" / "splitscreen") — settable avant le chargement.
  - `players: Array[PlayerState]` — instancie **2** `PlayerState` dans `_ready()`
    (player_id 0 et 1) même en solo (player 1 reste inactif, aucune UI n'écoute ses signaux).
  - `player(id: int) -> PlayerState` : raccourci d'accès.
  - `reset()` : délègue à chaque `PlayerState.reset()`.
  - Ne contient plus aucun état de jeu directement.
- **PlayerState** (`scripts/core/player_state.gd`, `class_name PlayerState`, Node) :
  état per-joueur. Instancié et géré par `GameManager`.
  - Champs : `player_id`, `gold`, `base_health`, `hero_level`, `hero_xp`,
    `current_wave`, `is_game_over`.
  - Constantes : `BASE_MAX_HEALTH` (20), `PASSIVE_INCOME_AMOUNT/INTERVAL`,
    `BASE_XP` (20), `XP_LEVEL_EXPONENT` (1.5).
  - Méthodes : `add_gold()`, `spend_gold()`, `add_xp()`, `damage_base()`,
    `start_next_wave()`, `xp_required_for_level()`, `reset()`.
  - Émet tous les signaux per-joueur via EventBus avec `player_id` en premier.
  - Income passif géré par un Timer interne créé dans `_ready()`.
- **SpellLibrary** (`scripts/autoload/spell_library.gd`) : source de vérité
  pour les données et le scaling des spells (voir "Spells").
- **PassiveHandler** (`scripts/spells/passive_handler.gd`, autoload) : écoute
  `EventBus.spells_changed` et recalcule les effets passifs du héros.
  - À chaque signal : remet toutes les stats passives du héros à zéro, puis
    itère sur `SpellBook.active_spells` et ré-applique chaque passif via
    `match spell.id`. Structure extensible : ajouter un passif = ajouter un
    `match` case.
  - Accède au héros via `get_tree().get_first_node_in_group("hero_" + str(player_id))`
    (groupe per-joueur, retour null-safe si le héros n'existe pas encore).
  - Cas implémentés : `tank_iron_skin` → `hero.damage_reduction =
    SpellLibrary.get_value(spell, "damage_reduction")`.
- **SpellBook** (`scripts/autoload/spell_book.gd`) : état de progression du
  joueur en spells.
  - `chosen_families: Array[StringName]` : les 3 familles choisies au draft
    (`set_chosen_families()`, appelé par `DraftScreen`). Émet
    `EventBus.families_chosen(families)` pour l'UI (chips HUD).
  - `active_spells: Array[SpellData]` : 4 slots (1/2/3/4), vides (`null`)
    au départ — remplis via `apply_choice()` au level up.
  - `ulti_spell: SpellData` : slot dédié à l'ultime (5/U) — assigné via
    `apply_choice()` aux niveaux multiples de `ULTI_LEVEL_INTERVAL` (10).
  - `is_ulti_level(level) -> bool` : `level % ULTI_LEVEL_INTERVAL == 0`.
  - `get_level_up_choices(level) -> Array[SpellData]` : calcule les
    `CHOICE_COUNT` (3) propositions affichées par `LevelUpScreen` :
    - Niveau ulti → 3 ultis aléatoires parmi `SpellLibrary.get_ultis()`.
    - Sinon, s'il reste un slot actif libre (`_free_slot_index() != -1`) →
      3 spells aléatoires parmi les spells des familles choisies non encore
      équipés (`_unequipped_family_spells()`).
    - Sinon (les 4 slots actifs sont remplis) → les 4 spells actifs
      actuellement équipés, pour un rank up.
    - Ce choix "nouveau spell vs rank up" est basé sur l'état des slots
      plutôt que sur le niveau lui-même, pour rester correct même en cas de
      multi level-up d'un coup (boucle `while` de `add_xp`).
  - `apply_choice(level, spell)` : applique le choix du joueur, puis émet
    `EventBus.spells_changed` (logique déléguée à `_do_apply_choice`).
    - Niveau ulti : assigne `ulti_spell` (dupliqué via `Resource.duplicate()`)
      s'il est vide ou différent, sinon incrémente son `level` (rank up).
    - Sinon, si un slot actif est libre : y place une copie (`duplicate()`)
      du spell choisi. Sinon, retrouve le spell actif de même `id` et
      incrémente son `level`.
    - `duplicate()` est essentiel : chaque rang up modifie `level` sur la
      copie possédée par `SpellBook`, jamais sur la ressource partagée de
      `SpellLibrary`.
    - Le signal `spells_changed` déclenche `PassiveHandler` pour recalculer
      les effets passifs du héros après chaque changement.

## Scènes
- `scenes/main_menu/main_menu.tscn` : écran de démarrage (scène par défaut).
  Fond sombre (#0D0D0D), titre 64px, sous-titre, 5 boutons (280×52, styles
  `StyleBoxFlat` appliqués en GDScript). "Solo" et "Split Screen" actifs ;
  "Multijoueur" désactivé. `OptionsOverlay` (Control, caché par défaut) :
  popup Options avec 2 sliders + section contrôles statique.
  `scripts/main_menu/main_menu.gd` gère la navigation (`SceneManager.goto()`),
  le volume (`AudioServer` + `ConfigFile user://settings.cfg`) et les styles.
- `scenes/main/main.tscn` : wrapper solo — simple `Node2D "Main"` contenant
  une instance de `scenes/game/lane.tscn` (player_id 0 implicite).
- `scenes/game/lane.tscn` : la scène de jeu réelle, réutilisée en solo et en
  splitscreen.
  - Nœud racine `Node2D "Lane"`, script `scripts/game/lane.gd`.
  - Enfants : `Background` + `LaneBg` (ColorRect, remplis dynamiquement au
    viewport), `SpawnPoint` (Marker2D, haut), `Base` (instance base.tscn),
    `Hero` (instance hero.tscn), `WaveSpawner` (Node2D + script), `HUD`,
    `DraftScreen`, `LevelUpScreen`, `SpawnPanel`, `SpellBar`, `GameOverScreen`.
  - `scripts/game/lane.gd` (coordinateur) :
    - `@export var player_id: int = 0` : propagé à tous les enfants dans
      `_ready()`.
    - Ajoute `Hero` au groupe `hero_{player_id}`, `Base` au groupe
      `base_{player_id}`, et lui-même au groupe `lane_{player_id}` pour les
      lookups cross-viewport.
    - Positionne les éléments de jeu dynamiquement via
      `_reposition_for_viewport()` (call_deferred) en lisant
      `get_viewport_rect().size` — s'adapte à 1280×720 (solo) ou 640×720
      (SubViewport splitscreen).
    - Passe les références `spell_book`, `spawn_point`, `player_id` aux nœuds
      UI enfants.
    - Gère le cycle draft → jeu → level up : écoute `DraftScreen.families_confirmed`,
      `LevelUpScreen.spell_chosen`, `SpellBar.spell_ranked_up`,
      `EventBus.hero_leveled_up`.
    - `DraftScreen.process_mode = PROCESS_MODE_ALWAYS` : les boutons de draft
      restent cliquables même quand `get_tree().paused = true`.
    - Expose `receive_unit(unit_scene: PackedScene)` : instancie l'unité dans
      le monde local (bon SubViewport), la positionne au SpawnPoint.
- `scenes/splitscreen/splitscreen.tscn` : mode 2 joueurs côte à côte.
  - Racine `HBoxContainer` (`anchor_right/bottom = 1.0`), script
    `scripts/splitscreen/splitscreen.gd`.
  - 2 × `SubViewportContainer` (`size_flags_horizontal = FILL|EXPAND`,
    `process_mode = PROCESS_MODE_ALWAYS`, `stretch = true`) chacun contenant
    un `SubViewport` (640×720, `render_target_update_mode = UPDATE_ALWAYS`)
    avec une instance de `lane.tscn` (`player_id` 0 et 1).
  - `process_mode = ALWAYS` sur les conteneurs : garantit le forwarding des
    events souris vers les SubViewports même quand l'arbre est pausé.

## Composants UI réutilisables
- `scenes/ui/spell_bar.tscn` + `scripts/ui/spell_bar.gd` (`CanvasLayer`,
  centré en bas de l'écran, marge 16px) : barre de spells + globe de vie
  héros + barre d'XP.
  - **Globe de vie** (gauche, 64x64, `Panel` arrondi StyleBoxFlat rouge
    sombre) : `HPFill` (`ColorRect` rouge vif) clipppé par un `Control`
    `clip_contents=true`, dont `offset_top = 64 * (1 - ratio)` donne un
    remplissage de bas en haut. `HPLabel` affiche "current/max" centré.
    Écoute `EventBus.hero_health_changed`.
  - **5 slots** (Slot1–4 + SlotUlti, `Panel` 64x64 chacun, 8px d'espacement) :
    `KeyLabel` (numéro de touche), `SpellLabel` (nom du spell tronqué, "?" si
    vide), `CooldownOverlay` (`ColorRect` noir 60% alpha, `offset_bottom =
    64 * remaining/total` mis à jour chaque frame depuis `hero.SpellTimer`),
    `PassiveIcon` ("P", bas-droite, caché si non passif), `RankUpButton` ("+",
    haut-droite, `visible=false` par défaut).
    Écoute `EventBus.spell_equipped` pour afficher le nom une fois équipé.
  - **Barre d'XP** (8px de haut, toute la largeur) : `XPBarFill` `offset_right
    = 424 * ratio`. Écoute `EventBus.hero_xp_changed`.
  - En `_process` : lit `hero.SpellTimer.time_left` pour mettre à jour le
    `CooldownOverlay` du slot 0 (la Fireball).
- `scenes/ui/health_bar.tscn` + `scripts/ui/health_bar.gd` : petite barre de
  vie en monde 2D (fond noir + remplissage vert), instanciée au-dessus du
  héros et des ennemis. `set_ratio(health / max_health)` met à jour la
  largeur du remplissage.

## Scripts
- `scripts/hero/hero.gd` : déplacement clavier (joueur 1) ou manette (joueur 2),
  clampé aux limites du viewport. Groupes `hero` + `hero_{player_id}`.
  - **Input per-joueur** : préfixe `"p2_"` utilisé si `player_id == 1`,
    sinon `""`. `Input.get_vector(prefix+"move_left", ...)` pour le mouvement ;
    `event.is_action_pressed(prefix+"spell_N")` dans `_unhandled_input`.
  - **Joueur 1** : ZQSD / flèches (actions `move_left/right/up/down`, device -1) ;
    touches `1/2/3/4` pour les spells ; visée à la souris
    (`direction_to(get_global_mouse_position()).angle()`).
  - **Joueur 2** : stick gauche manette device 0 (`p2_move_*`, axes 0/1) ;
    boutons A/B/X/Y (`p2_spell_1/2/3/4`) ; stick droit pour l'orientation
    (`p2_aim_*`, axes 2/3) — `visual.rotation = aim.angle()` si
    `aim.length_squared() > 0.01`, sinon rotation figée.
  - **Rotation** : `$Visual` (ColorRect 32×32, `pivot_offset = (16,16)`) tourne
    en temps réel pour faire face à la cible (souris ou stick droit).
    Un `FrontIndicator` (ColorRect blanc, côté droit du Visual) matérialise
    le sens du regard.
  - Attaque automatique : toutes les `attack_cooldown` secondes, cible le
    corps le plus proche dans `AttackArea` (rayon `attack_range`,
    `collision_mask = 6`) appartenant au groupe `enemies` ou `player_units`,
    **dans le demi-espace avant** du héros (`facing.dot(to_body) >= 0`).
  - Spells : direction = `Vector2.from_angle(visual.rotation)` (suit le regard).
  - HP (`max_health`/`health`) : `take_damage(amount)` applique d'abord
    `amount *= (1.0 - damage_reduction)` avant de déduire les PV.
    À 0, `_die()` cache le héros, désactive sa `CollisionShape2D` et son
    `AttackTimer`, puis lance `RespawnTimer` (`respawn_time`). À la fin du
    timer, le héros réapparaît à sa position de spawn avec ses PV au max.
  - `damage_reduction: float` (0.0 par défaut) : mis à jour par
    `PassiveHandler` via `EventBus.spells_changed`.
  - `_unhandled_input` : détecte `[p2_]spell_1/2/3/4` → `_try_cast_slot(i)` —
    vérifie slot non null/non passif/cooldown libre, dispatch par `spell.id`.
  - `HealthBar` (instance de `health_bar.tscn`) au-dessus du héros, mise à
    jour via `health_bar.set_ratio(health / max_health)`.
- `scripts/spells/fireball.gd` (`Area2D`, `collision_mask = 2`) :
  - Propriété `spell_data: SpellData` définie avant l'ajout à la scène.
  - `_ready()` : lit `_speed` et `_damage` via `SpellLibrary.get_value()`.
  - `_process()` : avance `Vector2.UP * _speed * delta`, se détruit si hors
    écran (`position.y < -50`).
  - `body_entered` : si groupe `enemies`, appelle `take_damage(_damage)` sur
    l'ennemi puis `queue_free()` sur lui-même (frappe le premier touché).
- `scripts/enemy/enemy.gd` : avance vers la base par défaut (`speed`,
  `max_health`/`health`), `take_damage()` appelé par le héros (et plus tard
  les tours). Groupe `enemies`. `@export var player_id: int = 0` settable par
  WaveSpawner. À 0 PV, crédite `gold_reward` et `xp_reward` via
  `GameManager.player(player_id).add_gold/add_xp()` avant `queue_free()`.
  - Aggro : à chaque frame, si le héros (groupe `hero`, vivant) est dans
    `AggroArea` (rayon `aggro_range = 150`, détecte la layer `hero`),
    l'ennemi se dirige vers lui. Sinon il se dirige vers la `Base` (groupe
    `base_{player_id}`, récupérée une fois dans `_ready()`), pas juste
    "tout droit" — ça lui permet de revenir sur la base même après avoir été
    attiré hors de la lane par le héros.
  - Attaque de contact : toutes les `attack_cooldown` secondes, infuge
    `attack_damage` (5.0) au héros si celui-ci est dans `AttackArea` (rayon
    de contact, détecte la layer `hero`).
  - `HealthBar` (instance de `health_bar.tscn`) au-dessus de l'ennemi, mise
    à jour via `health_bar.set_ratio(health / max_health)`.
- `scripts/base/base.gd` : Area2D (`collision_mask = 6`, détecte les layers
  `enemy` et `player_unit`), détecte les ennemis et les unités du joueur
  arrivés (groupes `enemies` et `player_units`), les détruit et appelle
  `GameManager.damage_base()`.
- `scripts/wave_spawner/wave_spawner.gd` : boucle de vagues. Chaque vague
  spawn `enemies_per_wave_base + wave_number` ennemis, espacés de
  `time_between_spawns`, puis attend `time_between_waves` avant la suivante.
  La vitesse des ennemis augmente légèrement à chaque vague.
- `scripts/ui/hud.gd` : écoute EventBus, affiche le numéro de vague, la vie
  de la base, l'or, le niveau du héros et une barre d'XP (`XPBarBackground`
  / `XPBarFill`, ColorRects en Control, remplissage proportionnel via
  `hero_xp_changed`).
  - `FamiliesContainer` (3 "chips" `ColorRect` + `Label`, en haut à droite) :
    rappelle les 3 familles choisies au draft. Mis à jour via
    `EventBus.families_chosen`, couleur par famille définie dans
    `FAMILY_COLORS` (placeholder en attendant des icônes/`SpellData.icon`).
- `scripts/ui/draft_screen.gd` (`scenes/ui/draft_screen.tscn`,
  `process_mode = PROCESS_MODE_WHEN_PAUSED` pour rester interactif pendant
  la pause) : 5 boutons "carte" (toggle) pour DPS/Tank/Heal/Assist/Fortify.
  Le joueur en sélectionne exactement 3 (les clics supplémentaires sont
  ignorés/dé-togglés), le bouton "Confirmer" s'active alors et émet
  `families_confirmed(families)`.
- `scripts/ui/level_up_screen.gd` (`scenes/ui/level_up_screen.tscn`,
  `process_mode = PROCESS_MODE_WHEN_PAUSED`) : affiche jusqu'à 4 boutons
  "carte" (`Card1`-`Card4`) pour les choix retournés par
  `SpellBook.get_level_up_choices(level)`.
  - `show_choices(level, choices)` : titre adapté ("Ultime débloqué !" pour
    un niveau ulti, sinon "Niveau N !"), remplit/cache les cartes.
  - `_format_card_text(spell)` : si le spell est déjà équipé (recherche dans
    `SpellBook.active_spells` / `ulti_spell` via `_find_equipped()`), affiche
    "Nom (Rang N -> N+1)" avec la description prévisualisée au rang suivant
    (`SpellLibrary.format_description(spell, spell.level + 1)`) ; sinon
    affiche le nom et la description du nouveau spell au rang 1.
  - Au clic sur une carte, cache l'écran et émet
    `spell_chosen(level, spell)`.

## Spells
- `resources/spells/spell_data.gd` (`class_name SpellData`, `Resource`) :
  définit un spell.
  - `id: StringName`, `name: String`, `description: String` (peut contenir
    `{value}`, remplacé dynamiquement par la valeur calculée à l'affichage).
  - `family: StringName` (`DPS` / `Tank` / `Heal` / `Assist` / `Fortify`).
  - `icon: Texture2D` (nullable, placeholder pour l'instant).
  - `base_values: Dictionary` (ex: `{ "damage": 25.0, "cooldown": 2.0 }`).
  - `level: int` (rang actuel, commence à 1), `is_passive: bool`,
    `is_ulti: bool`, `modifiers: Array[SpellModifier]` (vide pour l'instant).
- `resources/spells/spell_modifier.gd` (`class_name SpellModifier`,
  `Resource`) : squelette pour de futurs modificateurs (non implémenté).
  `id: StringName`, `description: String`, `overrides: Dictionary`.
- **SpellLibrary** (`scripts/autoload/spell_library.gd`) : au démarrage,
  charge automatiquement tous les `.tres` de `resources/spells/` dans
  `spells: Array[SpellData]`. Ajouter un spell = créer un `.tres`, aucun
  code à modifier.
  - `get_spells_by_family(family) -> Array[SpellData]` : spells non-ulti
    d'une famille donnée.
  - `get_ultis() -> Array[SpellData]` : spells du pool commun d'ultimates.
  - `get_value(spell, key, at_level := -1) -> float` : `base_values[key] *
    (1 + 0.15 * (level - 1))` (avec `level = spell.level` si `at_level` non
    précisé) — **seul endroit à modifier** pour changer le scaling par rang.
    Aucun spell ne calcule ses propres valeurs.
  - `format_description(spell, at_level := -1) -> String` : remplace
    `{value}` dans `spell.description` par `get_value()` de la première clé
    de `base_values`, formatée (pourcentage si < 1, sinon nombre à 1
    décimale). `at_level` permet de prévisualiser la valeur au rang
    suivant (utilisé par `LevelUpScreen` pour les rank-up).
- 12 ressources `.tres` dans `resources/spells/` (valeurs placeholder, 2 par
  famille + 2 ultis dans le pool commun) :
  - DPS : `dps_fireball` (actif, implémenté en Phase 3.5), `dps_chain_lightning`.
  - Tank : `tank_iron_skin` (passif, implémenté en Phase 3.5), `tank_taunt`.
  - Heal : `heal_regeneration` (passif), `heal_healing_wave` (actif).
  - Assist : `assist_speed_boost` (actif), `assist_gold_rush` (passif).
  - Fortify : `fortify_base_shield` (passif), `fortify_reinforced_walls` (passif).
  - Ultis (pool commun, `is_ulti = true`) : `ulti_meteor_strike`,
    `ulti_mass_heal`.

## Unités envoyables (bâtiment de spawn)
- `scripts/units/unit.gd` (`CharacterBody2D`, script partagé par les deux
  scènes d'unité, calqué sur `enemy.gd`) :
  - Stats exportées : `max_health`, `speed`, `attack_damage`,
    `attack_range`, `attack_cooldown`, `aggro_range`, `cost`, `direction`
    (`1` = vers le bas / lane actuelle, `-1` = vers le haut / lane adverse
    en multi-lane — réservé dès maintenant pour éviter un refactor en 4v4).
  - `health` + `HealthBar` (instance de `health_bar.tscn`), `take_damage()`
    met à jour la barre et `queue_free()` à 0 PV.
  - Pendant cette phase de test, une unité se comporte comme un ennemi : à
    chaque frame, elle cible le `hero` s'il est dans son `AggroArea` (rayon
    `aggro_range`, `collision_mask = 1`, ne détecte que la layer `hero`),
    sinon elle se dirige vers la `Base` (groupe `base`), sinon elle avance
    tout droit (`Vector2.DOWN * direction * speed`).
  - `AttackArea` (rayon `attack_range`, `collision_mask = 1`, ne détecte que
    la layer `hero`) + `AttackTimer` (`attack_cooldown`) : toutes les
    `attack_cooldown` secondes, infuge `attack_damage` au héros s'il est
    dedans.
  - Aucune interaction avec les `enemies` de vague (ni aggro, ni combat) :
    seul le `hero` et la `Base` sont des cibles.
  - En atteignant la `Base`, l'unité est détruite et infuge 1 dégât à la
    base, comme un ennemi (voir `scripts/base/base.gd`).
  - Groupe `player_units` (distinct du groupe `enemies`).
- `scenes/units/unit_melee.tscn` : `Visual` = `ColorRect` 24x24 (vert),
  `max_health=30`, `speed=60`, `attack_damage=5`, `attack_range=20` (corps à
  corps), `aggro_range=150`, `cost=10`.
- `scenes/units/unit_ranged.tscn` : `Visual` = `Polygon2D` triangle 24x24
  (cyan), `max_health=15`, `speed=80`, `attack_damage=8`, `attack_range=150`
  (tir à distance), `aggro_range=150`, `cost=20`.
- Anti-stacking : `collision_layer = 4` / `collision_mask = 4` (nouvelle
  layer `player_unit`, voir "Collision layers") sur le `CharacterBody2D` des
  unités — elles se bloquent physiquement entre elles via `move_and_slide`,
  ce qui les sépare quand plusieurs spawnent au même endroit. `SpawnPanel`
  ajoute en plus un petit décalage aléatoire (`spawn_offset`, ±20px en x,
  ±10px en y) à la position de spawn pour éviter un chevauchement parfait.
- `enemy.gd` reste inchangé par rapport au comportement d'origine : il ne
  cible/attaque que le `hero` (`_find_hero_in_aggro_range`,
  `AttackArea`/`AggroArea` `collision_mask = 1`) et ignore les
  `player_units`.
- `scripts/ui/spawn_panel.gd` (`scenes/ui/spawn_panel.tscn`, `CanvasLayer`
  ancré bas-gauche, marge 16px) : une carte par type d'unité (visuel +
  nom + coût + bouton "Spawn" + bouton "Max").
  - `var player_id: int` et `var spawn_point: Node2D` : injectés par `lane.gd`
    dans `_ready()` (plus de lookup par groupe).
  - Bouton "Spawn" : `GameManager.player(player_id).spend_gold(cost)` puis
    cherche la lane adverse via `get_tree().get_first_node_in_group("lane_" + str(1 - player_id))`.
    Si elle existe (splitscreen), appelle `lane_adverse.receive_unit(scene)`
    → l'unité est instanciée dans le bon SubViewport. Sinon (solo), spawn
    sur la lane locale (fallback).
  - Bouton "Max" : idem en boucle jusqu'à épuisement de l'or.
  - `_on_gold_changed(pid, new_gold)` filtre sur `player_id` et grise les
    boutons si `gold < cost`.

## Collision layers
- Layer 1 : `hero` (l'`AttackArea` et l'`AggroArea` de l'ennemi, ainsi que
  l'`AttackArea` et l'`AggroArea` des `player_units`, surveillent cette
  layer)
- Layer 2 : `enemy` (la Base et l'`AttackArea` du héros surveillent cette
  layer)
- Layer 3 : `player_unit` (la Base surveille aussi cette layer, en plus de
  `enemy`)
- Hero et Enemy ne se bloquent pas physiquement entre eux (`collision_mask=0`
  sur leurs `CharacterBody2D`), seules les `AttackArea`/`AggroArea` (Area2D)
  détectent l'adversaire pour le combat et l'aggro.
- Les unités du joueur (`player_unit`, layer 3) ont
  `collision_layer = collision_mask = 4` : elles se bloquent physiquement
  entre elles (anti-stacking) mais pas avec le héros ou les ennemis.
- La `Base` a `collision_mask = 6` (layers `enemy` + `player_unit`) : elle
  détecte aussi bien les ennemis que les unités du joueur arrivés au bout de
  la lane.

## Conventions
Voir `CLAUDE.md` à la racine pour les conventions de code (snake_case,
PascalCase, signaux préférés aux appels directs, etc.).

## Notes pour les phases futures
- **Navigation manette complète** (phase 7.5) : joueur 2 ne peut pas encore
  naviguer dans les menus (draft, level up, spawn panel) à la manette. Pistes :
  `FocusMode` Godot sur les boutons + `ui_*` actions manette, ou overlay de
  sélection custom. Affichage des touches manette sur les slots de la SpellBar
  (icônes A/B/X/Y au lieu de "1/2/3/4" pour player 2).
- **Confinement souris** : en splitscreen, la souris du joueur 1 peut sortir de
  sa moitié d'écran. À implémenter via `Input.mouse_mode = MOUSE_MODE_CONFINED`
  ou clippage côté SubViewportContainer.
- **Icône héros dans SpellBar** : à gauche du globe HP, avec le niveau en
  overlay.
- **Multi-lignes / 4v4** : la structure `lane.tscn` + `PlayerState` est
  déjà prête pour être dupliquée. SpawnPanel envoie déjà les unités dans la
  lane adverse via `lane_{opponent_id}` group.
- **Tours** : construction sur la lane, ciblage des ennemis, upgrades.
