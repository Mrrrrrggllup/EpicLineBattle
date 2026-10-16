# Architecture

## Vue d'ensemble
Epic Line Battle est un jeu 2D top-down (Godot 4.6, renderer Compatibility).
Le gameplay s'articule autour d'une **ligne** (lane) verticale : les ennemis
spawnent en haut et avancent vers la base en bas, le héros se déplace
librement sur le terrain pour les intercepter.

## Autoloads (singletons globaux)
- **Network** (`scripts/autoload/network.gd`, Phase 23 B2) : multijoueur en ligne via
  ENet, port `DEFAULT_PORT = 7777` (VPN Radmin / Tailscale entre les joueurs).
  - `host(name)` / `join(ip, name)` / `leave()` (remet un `OfflineMultiplayerPeer`),
    `is_online()`, `is_host()`, `my_peer_id()`.
  - **Salon** : `lobby` = `{peer_id: {"name", "team"}}`, copie identique chez tous ;
    **l'hôte (peer 1) fait autorité** : `_request_join` (client → hôte, équipe la moins
    remplie, refus si `MAX_PLAYERS` = 4 atteint), `_request_team` / `request_team(t)`
    (max `MAX_PER_TEAM` = 2), `_sync_lobby` (hôte → tous, `call_local`).
  - `can_launch()` (chaque équipe ≥ 1 joueur) ; `launch()` (hôte) : player_id
    séquentiels équipe 0 puis 1 → `_start_match` (hôte → tous) construit une
    `MatchConfig` mode `"online"` avec **un seul joueur local** (le sien, avec
    `local_device`) et appelle `SceneManager.start_match()`. `player_names` : pid → pseudo.
  - Signaux : `lobby_updated`, `connected_to_lobby`, `connection_failed(msg)`. Hôte
    parti → `pending_message` + retour menu.
  - **Autorité de simulation (B3)** : `is_simulation_authority()` (= `multiplayer.is_server()`,
    vrai hors ligne) — vagues, IA des monstres, dégâts, base, économie ne tournent que
    là. `peer_of_player(pid)` / `player_peers` ; `make_synchronizer(props, authority,
    interval, name)` crée un `MultiplayerSynchronizer` à ajouter comme enfant.
  - B3a : monstres répliqués (spawner + synchroniseur), héros à double synchroniseur
    (`OwnerSync` joueur / `HostSync` hôte : PV, mort, `net_statuses`, `net_attack_count`).
  - **B3b — règle générale** : un PC non-hôte n'exécute aucune logique de jeu. Il
    **demande** à l'hôte (RPC `any_peer` vérifié par `sender_controls(pid)`) et lit des
    **copies miroirs** :
    - `PlayerState._net_push_state` / `_net_apply` (or, XP, niveau, stock, palier,
      grimoire, stats ; 10 Hz si changement) ;
    - `TeamState._emit(signal, args)` = signal EventBus local + état de l'équipe +
      même signal chez tous les PC (`broadcast()` pour les systèmes de l'hôte).
    - Les demandes : `hero._request_cast`, `SpellBook.set_chosen_families` /
      `apply_choice`, `PlayerState.send_monsters` / `unlock_next_monster_tier`,
      `TeamState.propose_upgrade` / `cast_vote`.
    - `should_broadcast()` = hôte en ligne.
  - **B3c — partie en cours** :
    - `in_match` / `match_finished` ;
    - `scene_ready_peers` (`notify_scene_ready()` au `Match._ready`) = filtre de
      visibilité de tous les synchroniseurs : rien n'est répliqué vers un PC dont la
      scène n'est pas chargée ;
    - déconnexion → `player_disconnected(pid)` (`Match` met en pause, 60 s) ;
      `disconnected_names` → reconnexion par pseudo (`_try_rejoin` :
      `_start_match.rpc_id` avec `rejoin` = archétypes + sélection faite,
      `_set_player_peer` met à jour l'autorité d'`OwnerSync`) ;
    - `scene_peer_ready` → `Match` renvoie l'état complet
      (`PlayerState` / `TeamState.send_full_state_to`) ;
    - `abandoned_players` (« Continuer sans lui ») ;
    - `return_to_lobby(msg)` (hôte → tous, connexion gardée) ;
    - timeout ENet 3–10 s.
- **NetFx** (`scripts/autoload/net_fx.gd`, B3b) : effets visuels vus par tous —
  `nova`, `line`, `chain`, `flash`, `zone` (copie visuelle d'une `Zone`, appelée par
  `ZoneFactory`), `wall`. Local + RPC chez l'hôte en ligne ; `spawn_nova` = local seul.
  Tout nouvel effet d'un sort/monstre doit passer par NetFx (sinon invisible chez les
  autres PC). `sprite(parent, id, pos, scale, rotation)` / `sprite_on(node, id, offset,
  scale)` : effet animé `SpriteFx` (joué une fois) ; dans hero.gd, raccourcis `_fx()` /
  `_fx_on()`.
- **SpriteFx** (`scripts/fx/sprite_fx.gd`, statique) : effets animés depuis des planches
  (`LIBRARY` : id → planche, taille d'image, nombre d'images, cadence ; grille lue de
  gauche à droite). `play()` (position monde, une fois), `play_on()` (attaché à un nœud),
  `make_loop()` (boucle, à gérer par l'appelant : étoiles d'étourdissement, flammes,
  boule de feu). Rendu local — passer par NetFx pour le réseau. 5e valeur optionnelle
  d'une entrée de `LIBRARY` = palette imposée par `shaders/color_ramp` (`RAMPS` : fire,
  ice, holy). `make_underlay(blue, scale)` : socle Foozle sous héros / monstres (placé en
  premier enfant, pas de z_index négatif).
- **Lisibilité du héros** : `z_index = 1` (au-dessus des monstres et des tours de sa
  ligne) ; contour à la couleur de l'équipe = 4 silhouettes (`shaders/outline`)
  décalées d'1 texel derrière le sprite, synchronisées par `HeroVisual.set_outline` /
  `_sync_outline` (un contour calculé par lecture des texels voisins ne marche pas sur
  les images découpées avec le rendu Compatibilité).
- **StatusIcons** (`scripts/fx/status_icons.gd`) : rangée d'icônes 16 px (RPG Asset
  Pack 2) au-dessus d'un héros (statuts via `status_manager`, synchronisés) ou d'un
  monstre (`net_status_flags` : slow, shield, damage_buff, vulnerable, taunt,
  attack_debuff, speed_buff). Étourdissement = étoiles ; invulnérable / Ange Gardien =
  sphère `ward_sphere`. `Zone.fx_kind`
  (&"fire" / &"frost" / &"stun" / &"heal", transmis par `_rpc_zone`) habille les zones
  au sol localement sur chaque PC.
- **SceneManager** : `goto("lobby")` → `scenes/network/lobby.tscn` ;
  `start_match(config)` lance `Match` avec une config arbitraire (utilisé par Network).
  Le salon (`scripts/network/lobby.gd`, construit en code) reprend l'habillage du menu
  principal : fond `menu_backdrop.gd`, panneau parchemin (MenuTheme), colonnes d'équipe
  `WoodPanel` aux couleurs `TeamState.color_of`, IP de l'hôte dans un `LineEdit` en
  lecture seule (copiable), focus manette, `ui_cancel` = quitter le salon / retour menu.
- **DebugConsole** (`scripts/debug/debug_console.gd`, CanvasLayer layer 100,
  `PROCESS_MODE_ALWAYS`) : console de test. UI construite en code.
  - Disponible si `OS.is_debug_build()` **et** une seule lane en jeu (`lane_0`
    présent, `lane_1` absent) → solo + survie ; jamais en splitscreen / menu / export.
  - Toggle `²` (`KEY_QUOTELEFT`) ou `F1`, Échap ferme. Met l'arbre en pause pendant
    l'ouverture (restaure l'état de pause précédent à la fermeture).
  - Syntaxe `[--]nom[op][arg]` (op = `+`, `*`, `=` ou rien), parsée par RegEx.
    Commandes : `help` pour la liste (lvl, xp, gold, base, heal, god, kill, cd,
    nocd, spells, spell, ulti, rank, clear). Agit toujours sur le joueur 0.
  - Points d'appui dans le jeu : `PlayerState.debug_xp_multiplier` /
    `debug_gold_multiplier`, `SpellBook.force_equip(slot, spell)`,
    `SpellLibrary.get_by_id()`, `TeamState.heal_base()`, `hero.reset_cooldowns()`,
    statut `invulnerable` (god mode).
- **SceneManager** (`scripts/autoload/scene_manager.gd`) : centralise la
  navigation entre scènes.
  - `SCENES: Dictionary` : map `scene_name → res://...tscn` (main_menu, solo,
    splitscreen, survival).
  - `goto(scene_name)` : `change_scene_to_file(SCENES[scene_name])`.
  - `reload()` : `reload_current_scene()` — utilisé par `game_over_screen.gd`
    pour le bouton "Recommencer".
- **EventBus** (`scripts/autoload/event_bus.gd`) : bus de signaux globaux,
  sans état ni logique. Les systèmes communiquent via ces signaux plutôt que
  par appels directs entre noeuds. Tous les signaux per-joueur ont `player_id`
  en premier paramètre ; les receivers filtrent sur leur propre `player_id`.
  - `wave_started(player_id: int, wave_number: int)`
  - `base_health_changed(team_id: int, current_health: int, max_health: int)`
  - `base_destroyed(team_id: int)`
  - `match_ended(winning_team_id: int)` : émis par GameManager quand une base
    atteint 0. En 1v1, winner = 1 − loser.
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
  - `damage_dealt(world_pos: Vector2, amount: float, line_team_id: int)` :
    émis par `take_damage()` (monstres, héros, tours) avec l'équipe de la **ligne**
    où se trouve l'entité ; la `TeamLine` correspondante affiche le chiffre (Phase 22).
  - `wave_started(team_id, n)` / `wave_countdown(team_id, s)` : par **équipe** (Phase 22).
  - `spell_cooldown_updated(slot_index: int, remaining: float, total: float)` :
    déclaré pour usage futur ; le cooldown est actuellement lu directement
    depuis `hero._spell_timers` dans `SpellBar._process()`.
- **GameManager** (`scripts/autoload/game_manager.gd`) : coordinateur léger.
  - `config: MatchConfig` + `setup_match(config)` (Phase 22) : composition des équipes
    (`TeamState.player_ids`) puis `reset()`. `game_mode` = `config.mode`.
  - `teams` : **2** `TeamState` ; `players` : **8** `PlayerState` (`MAX_PLAYERS`, 4v4 à
    terme) — seuls ceux présents dans la config jouent.
  - `player(id)` / `team(id)` ; `team_of(player_id)` (équipe 0 par défaut) ;
    `opponent_team_of(player_id)` ; `is_local_player(pid)` ; `active_teams()` (équipes
    qui ont des joueurs).
  - `get_winning_team()` : dernière équipe **active** non éliminée, sinon -1.
  - `base_destroyed` → s'il n'y a qu'une équipe active (solo / coop / survie) :
    `match_ended(1 - team)` (défaite) ; sinon `match_ended(winner)` si winner >= 0.
  - `reset()` : délègue à chaque `TeamState.reset()` et `PlayerState.reset()`.
- **TeamState** (`scripts/core/team_state.gd`, `class_name TeamState`, Node) :
  état per-équipe. Instancié et géré par `GameManager`.
  - Champs : `team_id`, `player_ids: Array[int]`, `base_health`, `base_max_health`
    (`BASE_MAX_HEALTH = 30`, 20 avant le test n°1), `is_eliminated`.
  - `damage_base(amount)` : retire des PV à la base, émet
    `EventBus.base_health_changed(team_id, ...)`, puis `base_destroyed(team_id)`
    à 0 PV. Guard `is_eliminated` pour idempotence.
  - `reset()` : restaure `base_health`, remet `is_eliminated = false`, émet
    `base_health_changed`.
  - **Passifs d'équipe** (famille Assist, Phase 19.1) :
    - `get_team_passive_copies(spell_id)` : toutes les copies équipées dans l'équipe.
    - `get_best_team_passive(spell_id)` : copie de plus haut rang (ou `null`).
    - `get_stacked_passive_value(spell_id, key)` : cumul décroissant — copies triées
      desc, pondérées 1, 0.5, 0.25… (`TEAM_STACK_DECAY = 0.5`). Valeur pure, sans
      bonus de famille. Règle détaillée dans `docs/SPELLBOOK.md`.
    - Les effets lisent ces valeurs **à la volée** (pas de cache) : aucun recalcul
      à déclencher quand un coéquipier change de sort.
  - `boost_kill_rewards(multiplier, duration)` / `get_kill_reward_multiplier()` :
    Ruée vers l'Or (Timer interne, remis à 1 dans `reset()`), lu par `enemy._on_death()`.
  - `heal_base(amount)` : répare la base (clampé à `base_max_health`).
  - **Améliorations des vagues** (Phase 21.2, `docs/MONSTERS.md` §3-4) : `wave_tier`
    (1-3), `wave_choices` (option par tier). Elles renforcent les vagues reçues par
    l'équipe **adverse** (`GameManager.opponent_team_of()`).
    - `get_team_gold()`, `get_next_upgrade_tier()`, `votes_required()` (majorité
      stricte `floor(n/2)+1`), `is_vote_active()`.
    - `propose_upgrade(pid, option) -> String` (message d'erreur ou "") : crée le vote
      (le proposant vote oui) ; équipe d'1 joueur → résolu immédiatement.
    - `cast_vote(pid, accepted)` ; `_vote_timer` 15s (non-réponse = refus) →
      `_resolve_vote()` : seuil, puis **or revérifié** via `_charge_team(cost)`
      (répartition équitable plafonnée, des plus pauvres aux plus riches).
    - Signaux EventBus : `wave_upgrade_vote_started/cast/resolved`, `wave_upgrade_purchased`.
- **WaveUpgrades** (`scripts/core/wave_upgrades.gd`, RefCounted, données statiques) :
  `MAX_TIER`, `COSTS`, `OPTIONS`, noms et descriptions, `describe(tier, choices)`.
  - En 1v1 : `team_id == player_id` — comportement identique à l'ancienne
    implémentation base dans PlayerState.
- **PlayerState** (`scripts/core/player_state.gd`, `class_name PlayerState`, Node) :
  état per-joueur. Instancié et géré par `GameManager`.
  - Champs : `player_id`, `gold`, `hero_level`, `hero_xp`, `current_wave`,
    `spell_book: SpellBook`, `stats: MatchStats`.
  - Constantes : `PASSIVE_INCOME_BASE` (5) / `PASSIVE_INCOME_INTERVAL` (**20s** depuis Phase 18.2),
    `BASE_XP` (20), `XP_LEVEL_EXPONENT` (1.5).
  - Méthodes : `add_gold()`, `spend_gold()`, `add_xp()`, `start_next_wave()`,
    `xp_required_for_level()`, `add_income()`, `reset()`.
  - `add_gold(amount)` = or **gagné** : multiplié par `get_gold_multiplier()`
    (1 + Gold Rush cumulé de l'équipe), fractions conservées dans `_gold_remainder`.
    `spend_gold()` n'est pas affecté.
  - `get_income_per_tick()` = income brut ; `get_effective_income_per_tick()` = bonus
    inclus (affiché par le HUD via `income_changed`, ré-émis sur `spells_changed`
    d'un coéquipier).
  - `reset()` recrée `stats = MatchStats.new()` (remise à zéro des statistiques).
  - Émet tous les signaux per-joueur via EventBus avec `player_id` en premier.
  - Income passif géré par un Timer interne créé dans `_ready()`.
  - La santé de la base a été migrée dans `TeamState` (Phase 8.0).
- **MatchStats** (`scripts/core/match_stats.gd`, `class_name MatchStats`,
  `extends RefCounted`) : statistiques de match par joueur.
  - Champs : `damage_dealt`, `damage_taken`, `healing_done`, `kills`, `units_sent`,
    `start_ticks` (initialisé à `Time.get_ticks_msec()` dans `_init()`).
  - Méthodes : `record_damage(amount)`, `record_damage_taken(amount)`,
    `record_kill()`, `record_unit_sent()`, `get_duration_seconds()`,
    `format_duration() -> String` ("Xm Ys").
  - Instanciée dans `PlayerState._ready()` et recrée dans `reset()`.
  - Alimentée par : `enemy.gd` (dégâts reçus + kill), `hero.gd` (dégâts subis),
    `fireball.gd` (dégâts via `caster_player_id`), `spawn_panel.gd` (unités envoyées).
- **SpellLibrary** (`scripts/autoload/spell_library.gd`) : source de vérité
  pour les données et le scaling des spells (voir "Spells").
- **HeroLibrary** (`scripts/autoload/hero_library.gd`) : source de vérité pour
  les archétypes de héros. Même pattern que SpellLibrary : charge automatiquement
  tous les `.tres` de `resources/heroes/` au démarrage, dans `heroes: Array[HeroArchetype]`.
  Expose `get_all() -> Array[HeroArchetype]` et `get_by_id(id) -> HeroArchetype`.
  Ajouter un archétype = créer un `.tres`, aucun code à modifier.
- **PassiveHandler** (`scripts/spells/passive_handler.gd`, autoload) : écoute
  `EventBus.spells_changed` et déclenche un recalcul complet des stats du héros.
  - À chaque signal : récupère le héros via `get_first_node_in_group("hero_N")`
    (null-safe) et appelle `hero._recalculate_base_stats()`.
  - La logique passive est entièrement dans `hero._apply_passive_bonuses()`,
    appelée en fin de `_recalculate_base_stats()`. Ajouter un passif = ajouter
    une méthode `_passive_xxx(spell)` dans `hero.gd` + une entrée dans
    `_passive_handlers` (dict initialisé dans `_ready()`), pas dans PassiveHandler.
  - L'ordre est garanti : reset base → reset armor/stats → puis passifs. Jamais
    d'accumulation entre deux recalculs.
- **SpellBook** (`scripts/autoload/spell_book.gd`) : état de progression du
  joueur en spells.
  - `chosen_families: Array[StringName]` : les 3 familles choisies au draft
    (`set_chosen_families()`, appelé par `DraftScreen`). Émet
    `EventBus.families_chosen(families)` pour l'UI (chips HUD).
  - `active_spells: Array[SpellData]` : 4 slots (1/2/3/4), vides (`null`)
    au départ — remplis via `apply_choice()` au level up.
  - `ulti_spell: SpellData` : slot dédié à l'ultime (touche `R` / `R1`) — assigné via
    `apply_choice()` aux niveaux multiples de `ULTI_LEVEL_INTERVAL` (10).
  - `ULTI_SLOT` (= `ACTIVE_SLOT_COUNT` = 4) : index du slot ulti côté hero/SpellBar.
    `get_spell_in_slot(i)` : `active_spells[i]` pour 0..3, `ulti_spell` pour `ULTI_SLOT`.
  - `is_ulti_level(level) -> bool` : `level % ULTI_LEVEL_INTERVAL == 0`.
  - `get_level_up_choices(level) -> Array[SpellData]` : calcule les
    `CHOICE_COUNT` (3) propositions affichées par `LevelUpScreen` :
    - Niveau ulti, pas encore d'ulti → **1 ulti aléatoire par famille draftée**
      (`SpellLibrary.get_ultis(family)`) ; famille sans ulti → pas de carte.
    - Niveau ulti, ulti déjà équipé → **uniquement son rank up** (1 carte).
    - Liste vide → `lane._show_next_level_up()` saute le niveau.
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
- `scenes/main_menu/main_menu.tscn` : écran de démarrage (scène par défaut), racine
  seule ; tout est construit en code par `scripts/main_menu/main_menu.gd` (thème
  `MenuTheme`). Pages dans un panneau parchemin, une seule visible :
  - accueil : Solo · Multijoueur local · Multijoueur (`lobby`) · Grimoire · Options ·
    Crédits · Quitter ;
  - Solo : Didacticiel (`tutorial`), Bac à sable (`solo`), Survie (`survival`) ;
  - « Bienvenue ! » (`welcome`) : montrée au démarrage tant que `GameSettings.tutorial_done`
    est faux (une fois par session, `static var _welcome_asked`) — Faire le didacticiel /
    Plus tard / Ne plus demander ;
  - Multijoueur local : Coop (`coop`, même ligne), Versus (`splitscreen`) ;
  - Grimoire : Bestiaire, Sorts, Héros — scripts/ui/grimoire.gd (Grimoire, statique),
    généré depuis les données (SpellLibrary, MonsterRoster, WaveUpgrades, constantes de
    wave_spawner.gd, HeroLibrary) : onglets + zone défilante (méta scroll). Sorts :
    une fiche par sort (icône, description au rang 1, valeurs aux rangs 1 / 3 / 5 ; fixes
    = `SpellLibrary.is_fixed_key()` : FIXED_KEYS + SPELL_FIXED_KEYS par sort, à tenir à
    jour avec le SPELLBOOK). Bestiaire : vagues neutres + améliorations, monstres envoyables
    (sprites animés AnimatedIcon). Héros : stats niveau 1 / par niveau. Le grand titre
    du menu est masqué sur les pages hautes (TALL_PAGES) ;
  - Options (`MenuWidgets.build_options`) → Contrôles (`MenuWidgets.build_controls`) ;
  - Crédits (`MenuWidgets.build_credits` : CREDITS.md + licence Godot).
  Fond animé : `scripts/main_menu/menu_backdrop.gd` (calque -1), une ligne « vivante »
  purement visuelle — `LaneDecor`, `SpawnPortal`, château Stone Castle (drapeau d'équipe),
  monstres HAS qui marchent du portail au Nexus, Tank + Distance qui les arrêtent (faux
  combat local, aucune logique de partie) ; `CanvasModulate` + `shaders/menu_vignette`.
  Titre fixe en haut, panneau centré dans l'espace restant.
  Navigation souris / clavier / manette par le focus ; `ui_cancel` (Échap / B) = page
  précédente (`_parent_page`), focus rendu au bouton d'origine (`_return_focus`) ;
  pages longues défilées par `ui_up` / `ui_down` (`_scrolls`).
- **Didacticiel** (scénario : docs/TUTORIAL.md) — mode `tutorial` de `MatchConfig`
  (`teams [[0],[1]]`, `local_players [0]`, `tutorial = true`) :
  - `Match` coupe les vagues automatiques de la ligne (`WaveSpawner.auto_waves = false`)
    et crée `scripts/tutorial/tutorial_director.gd` (`setup(view, lines)`).
  - `TutorialDirector` (PROCESS_MODE_ALWAYS, pause le jeu lui-même) : coroutine `_run`
    avec `_say` (bulles à faire défiler : clic / E / Entrée / A, jamais Espace),
    `_objective` (bulle « À toi de jouer », laisse passer les clics) et `_wait`.
    Placement des bulles : `bottom`, `top`, `low` (tout en bas, pour les écrans de choix).
    Mise en valeur : `tutorial_highlight.gd` (cadre doré + flèche sur un Rect2 écran,
    blocs du HUD via `HUD.get_block_rect("left"/"center"/"right")`) ; repère au sol :
    `tutorial_marker.gd`. Icônes de touches `{move}`, `{wheel}`… selon le périphérique.
  - Héros adverse = joueur 1 (Tank) retiré de l'arbre jusqu'à l'étape 12 ;
    `hero.tutorial_passive` coupe ses auto-attaques à l'étape 14.
  - Monstres envoyés : `_pace_sent_units` (immobiles tant que `_hold_sent`, puis
    ×`SENT_SPEED_FACTOR`) ; `PlayerView.camera_focus` les suit sur la ligne adverse ;
    `WaveUpgradeUI.lock_wave_options` grise les améliorations de vagues (étape 13).
  - Scénario interrompu (passer / quitter) : `_frame()` attend le signal jamais émis
    `_halted` — la coroutine s'arrête net au lieu de reprendre hors de l'arbre.
  - Vagues scriptées : `WaveSpawner.start_scripted_wave(n)` ; fin → `_finish()` :
    `GameSettings.set_tutorial_done(true)`, `enable_auto_waves()` sur la ligne du joueur,
    garde adverse (auto-attaques seulement, niveau calé sur le joueur, n'envoie rien).
  - Supports : `EventBus.monster_sent`, `hero.spell_cast(slot)`,
    `GameSettings.force_attack_feedback` (cercle de portée + flèche forcés, non
    sauvegardé), `SpellBook.get_level_up_choices` sans passifs en mode tutorial.
- `scripts/ui/menu_widgets.gd` (`MenuWidgets`, statique) : briques partagées par le
  menu principal et le menu Échap — `coming_soon(button)` (bouton désactivé + banderole
  rouge en biais), `build_options()` (volumes, smartcast, cercle de portée, flèche de
  cible, plein écran, Contrôles, remappage barré), `build_controls()` (2 colonnes sur
  bois, icônes Kenney Input Prompts ; lettres de déplacement selon la disposition du
  clavier via `keyboard_get_keycode_from_physical`), `build_credits()` (lit
  `res://CREDITS.md` — inclus à l'export par `include_filter` — puis
  `Engine.get_license_text()` / `get_copyright_info()`).
- `GameSettings` : `show_range_ring`, `show_target_marker` (actifs par défaut, lus à
  chaque image par `hero._update_attack_feedback`), `fullscreen` ; section `display`
  de `user://settings.cfg`.
### Modèle "une ligne par équipe" (Phase 22)
Chaque **équipe** défend **une ligne** avec **tous ses héros** (2v2 : 2 lignes de 2
héros ; 4v4 prévu avec 2 sous-lanes par ligne). Les monstres envoyés vont dans la
ligne de l'équipe adverse. Toutes les lignes vivent dans **un seul monde**, empilées
verticalement ; chaque joueur peut regarder la ligne adverse.

- **`MatchConfig`** (`scripts/core/match_config.gd`) : `teams[team_id]` = joueurs,
  `local_players` + `local_devices` (périphérique de chaque joueur local), `ai_opponent`,
  `spawn_enabled`.
- **`PlayerInput`** (`scripts/core/player_input.gd`, statique, étape B1) :
  `device_of(pid)` → `MatchConfig.Device` (`KEYBOARD_MOUSE`, `GAMEPAD`) ou -1 (joueur
  non contrôlé sur ce PC) ; l'enum est dans `MatchConfig` pour éviter une dépendance
  circulaire MatchConfig → PlayerInput → GameManager → MatchConfig ;
  `uses_gamepad()`, `uses_keyboard_mouse()`, `action_prefix()` ("p2_" pour la manette),
  `primary_local_player()`. **Plus aucun code ne déduit le périphérique de l'id du
  joueur** : héros (`_device` calculé au `_ready`, un héros non local ignore les
  entrées), PlayerView, roue, écrans de choix, SpellBar, améliorations, console.
  `preset(mode)` : `solo` [[0],[]], `survival` (+ IA, roue off), `splitscreen`
  [[0],[1]] (1v1 local), `coop` [[0,1],[]] (2 joueurs locaux sur la même ligne).
- **`SceneManager.goto(mode)`** → `GameManager.setup_match(MatchConfig.preset(mode))`
  puis `scenes/game/match.tscn` (tous les modes). `reload()` garde la config.
- **`scenes/game/match.tscn`** + `scripts/game/match.gd` (Node, `PROCESS_MODE_ALWAYS`) :
  - Crée `World` (Node2D, PAUSABLE) puis une **`TeamLine`** par équipe active
    (`origin = (0, index × LaneConstants.LINE_SPACING)`), avec `add_hero()` pour
    chaque joueur de l'équipe.
  - Crée une **`PlayerView`** par joueur local (`own_line`, `enemy_line`, `hero`).
  - 1 joueur local : monde + vue dans la fenêtre. 2 joueurs locaux : `VBoxContainer`
    de 2 `SubViewportContainer` ; le monde vit dans le SubViewport du joueur 0 (la
    souris du héros 0 reste juste), le SubViewport 1 partage son `world_2d` et ne
    contient que la caméra + l'UI du joueur 1. Confinement souris en haut.
  - Survie : nœud `AIOpponent` (`init(ligne 0)`) + panneau IA (`scripts/survival/survival.gd`).
  - Pause pendant sélection de héros / draft ; dépause quand toutes les vues ont émis
    `setup_finished`.
- **`scenes/game/team_line.tscn`** + `scripts/game/team_line.gd` (`class_name TeamLine`) :
  `Background`, `LaneBg`, `SpawnPoint`, `Base`, `WaveSpawner` + les héros.
  - **Le nœud reste à l'origine** ; son contenu est décalé de `origin`. Les objets
    ajoutés dans la ligne avec une position monde (zones, projectiles, FX, tours,
    monstres) restent donc corrects sans conversion.
  - Groupes : `line_{team}` (ligne), `base_team_{team}` (base), héros `hero_{player}` +
    `heroes_team_{team}`.
  - **`spawn_unit(data)`** (B3a) : point d'entrée UNIQUE pour faire apparaître une unité
    (neutre : `scene_idx`, `stats`, `choices` ; envoyée : `id`, `tier`, `sender_team` ;
    + `pos`), sur le PC qui simule seulement. En ligne → `UnitSpawner`
    (`MultiplayerSpawner`, `spawn_function = _build_unit`) : même unité chez tous, avec
    un synchroniseur position / vitesse / PV / `net_status_flags` / `net_attack_count`.
    B3b : aussi `kind` `"tower"` et `"fireball"` ; renvoie le nœud pour que le héros y
    branche la logique propre à l'hôte (`on_tick`, dégâts).
  - `add_hero(pid, index, count)` (répartis sur la hauteur, nommés `Hero{pid}`),
    `get_hero(pid)`, `get_rect()`, `receive_monster(id, tier, sender_team)` (→
    `spawn_unit`), chiffres de dégâts
    (`damage_dealt` filtré sur `line_team_id`), flash de la base au `match_ended`.
- **`scenes/game/player_view.tscn`** + `scripts/game/player_view.gd` (`class_name PlayerView`) :
  `Camera2D` + `HUD`, `HeroSelectScreen`, `DraftScreen`, `LevelUpScreen`, `SpawnPanel`,
  `SpellBar`, `GameOverScreen`, `RadialWheel`, `Minimap` (+ `wave_upgrade_ui` en code).
  Reprend la logique de l'ancien `lane.gd` : héros → draft → `setup_finished`, file de
  level up, roue (Tab / LT), rank up (Ctrl+1-4 / RT+ABXY).
  - **Caméra** : suit son héros, bornée à la ligne regardée ; zoom initial
    `largeur vue / VIEW_WORLD_WIDTH` (1280) ; molette / croix haut-bas = zoom ; **Espace / R3** =
    bascule entre sa ligne et la ligne adverse ; secousse au `match_ended`.
  - **Tableau des scores en direct** : Alt (clavier) / L3 (manette) maintenu →
    `Scoreboard` dans une couche à part, rafraîchi 2×/s.
  - Fin de partie : `_close_all_panels()` (roue, choix de sort, améliorations, vote,
    placement, vue adverse) ; `GameOverScreen` en layer 50.
- **`scripts/ui/scoreboard.gd`** (`class_name Scoreboard`, GridContainer) : tableau de
  tous les joueurs par équipe (stats `MatchStats`) ; `refresh(winning_team = -1)`.
  Utilisé par `GameOverScreen` (nœud `ScoreGrid`) et par `PlayerView`.
- **`scripts/ui/pause_menu.gd`** (`class_name PauseMenu`, construit en code par `Match`) :
  Échap / Start → Reprendre, Options (smartcast, volume → `GameSettings`), Quitter
  (confirmation, message adapté hors ligne / hôte / client). Pause seulement hors ligne.
  Ne prend pas l'Échap d'un placement de sort en cours.
- **`GameSettings`** (autoload) : smartcast + volume, lus / écrits dans
  `user://settings.cfg` sans effacer les autres sections (pseudo / IP du salon).
- Supprimés en Phase 22 : `scenes/game/lane.tscn` + `lane.gd`, `scenes/main/main.tscn`,
  `scenes/splitscreen/*`, `scenes/survival/survival.tscn` (tout passe par `Match`).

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
    `KeyLabel` (numéro de touche), `SpellLabel` (nom tronqué 7 chars, caché si
    icône disponible), `CooldownOverlay` (`ColorRect` noir 60% alpha, `offset_bottom =
    64 * remaining/total` mis à jour chaque frame depuis `hero.SpellTimer`),
    `PassiveIcon` ("P", bas-droite, caché si non passif), `RankUpButton` ("+",
    haut-droite, `visible=false` par défaut).
    **Icônes SVG** : un `TextureRect` par slot créé dans `_ready()`, inséré à
    l'index 0 (sous le `CooldownOverlay`) via `panel.move_child(icon_rect, 0)`.
    `_set_slot_icon(slot_index, spell)` charge `"res://assets/sprites/icons/{spell.id}.svg"`
    via `ResourceLoader.exists()` + `load()`. Icon présente → `SpellLabel` caché ;
    absente → affiche le nom tronqué. L'animation du grisé cooldown n'est pas affectée
    car `CooldownOverlay` reste au-dessus dans la pile.
    Écoute `EventBus.spell_equipped` et `EventBus.spells_changed` pour mettre à jour les icônes.
  - **Barre d'XP** (8px de haut, toute la largeur) : `XPBarFill` `offset_right
    = 424 * ratio`. Écoute `EventBus.hero_xp_changed`.
  - **StatsLabel** (entre slots et barre XP, 10px gris) : affiche
    `ATK X.X | DEF X% | SPD X`. Mis à jour dans `_on_hero_health_changed`
    (appelé après chaque `_recalculate_base_stats()` — level up, archétype, spell change).
  - En `_process` : lit `hero.SpellTimer.time_left` pour mettre à jour le
    `CooldownOverlay` du slot 0 (la Fireball).
- `scenes/ui/health_bar.tscn` + `scripts/ui/health_bar.gd` : petite barre de
  vie en monde 2D (fond noir + remplissage vert), instanciée au-dessus du
  héros et des ennemis. `set_ratio(health / max_health)` met à jour la
  largeur du remplissage.

## Scripts
- `scripts/hero/hero.gd` : déplacement clavier (joueur 1) ou manette (joueur 2),
  clampé aux limites du viewport. Groupes `hero` + `hero_{player_id}`.
  - **Stats pilotées par archétype** : `max_health`, `speed`, `attack_damage`,
    `attack_cooldown`, `attack_range`, `armor` ne sont plus des `@export` —
    ils sont calculés par `_recalculate_base_stats()` depuis `archetype: HeroArchetype`.
  - `var archetype: HeroArchetype` : setter appelle `_recalculate_base_stats()`
    dès que le nœud est prêt. Injecté par `PlayerView` (provisoirement bruiser ;
    sera remplacé par le résultat du HeroSelectScreen en 9.4).
  - `_recalculate_base_stats()` : calcule les stats pour `hero_level` courant
    (`archetype.base_X + archetype.X_per_level * (level - 1)`), garde `health`
    proportionnel à `max_health` (ratio conservé), met à jour `attack_timer.wait_time`
    et le rayon du `CircleShape2D` de l'`AttackArea`, puis appelle
    `_apply_passive_bonuses()` et émet `hero_health_changed`.
  - `_apply_passive_bonuses()` : itère sur `spell_book.active_spells`, appelle
    `_passive_handlers[spell.id].call(spell)` si présent. Initialise `_passive_handlers`
    dans `_ready()` (dict `StringName → Callable`). Extensible : ajouter une
    méthode `_passive_xxx()` + une entrée dans le dict. Appelée EN FIN de
    `_recalculate_base_stats()` — jamais avant le reset.
  - Connecte `EventBus.hero_leveled_up` → `_recalculate_base_stats()` pour
    recalculer stats + passifs à chaque niveau.
  - **Input per-joueur** : préfixe `"p2_"` utilisé si `player_id == 1`,
    sinon `""`. `Input.get_vector(prefix+"move_left", ...)` pour le mouvement ;
    `event.is_action_pressed(prefix+"spell_N")` dans `_unhandled_input`.
  - **Joueur 1** : ZQSD / flèches (actions `move_left/right/up/down`, device -1) ;
    touches `1/2/3/4` pour les spells, `R` pour l'ulti (action `ulti`) ; visée à la souris
    (`direction_to(get_global_mouse_position()).angle()`).
  - **Joueur 2** : stick gauche manette device 0 (`p2_move_*`, axes 0/1) ;
    boutons A/B/X/Y (`p2_spell_1/2/3/4`), R1 = ulti (`p2_ulti`, bouton 10) ; stick
    droit pour l'orientation (`p2_aim_*`, axes 2/3) — `visual.rotation = aim.angle()` si
    `aim.length_squared() > 0.01`, sinon rotation figée. Croix haut (`JOY_BUTTON_DPAD_UP`)
    = zoom caméra, croix bas (`JOY_BUTTON_DPAD_DOWN`) = dézoom, ×1.1 par pression
    (détection de front montant dans `_process`, clamp 0.5–4.0). Phase 19.2 : le zoom
    était sur L1/R1, déplacé pour libérer R1.
  - **Rotation** : `$Visual` (ColorRect 32×32, `pivot_offset = (16,16)`) tourne
    en temps réel pour faire face à la cible (souris ou stick droit).
    Un `FrontIndicator` (ColorRect blanc, côté droit du Visual) matérialise
    le sens du regard.
  - Attaque automatique : toutes les `attack_cooldown` secondes, cible via
    `_pick_attack_target()` (**focus**, Phase 21.4b) le corps de `AttackArea` (rayon
    `attack_range`, `collision_mask = 6`, groupes `enemies` / `player_units`) qui a le
    **moins de PV** ; égalité → garde `_attack_target` (cible actuelle), puis le plus
    proche ; ignore les corps à 0 PV (animation de mort). Dans toutes les directions.
    `hero_attacked` est émis immédiatement (lance l'anim d'attaque), puis les
    dégâts sont appliqués après `ATTACK_HIT_DELAY = 0.25s` pour coller à
    l'animation — annulés si le héros meurt ou si la cible n'est plus valide
    entre-temps. L'`AttackTimer` est (re)démarré dans le setter `archetype`.
  - Spells : direction = `Vector2.from_angle(visual.rotation)` (suit le regard).
  - HP (`max_health`/`health`) : `take_damage(amount)` applique `armor`
    (`amount = maxf(amount * (1.0 - armor), 0.0)`) avant de déduire les PV.
    À 0, `_die()` cache le héros, désactive sa `CollisionShape2D` et son
    `AttackTimer`, puis lance `RespawnTimer` (`respawn_time`). À la fin du
    timer, le héros réapparaît à `spawn_position` avec ses PV au max.
  - `armor: float` : réduction de dégâts (0.0–1.0), remplace `damage_reduction`.
    Réinitialisé à la valeur archétype + niveau à chaque recalcul, puis
    incrémenté par les passifs.
  - `_unhandled_input` : guard `KEY_CTRL` (joueur 0) et `p2_modifier OR p2_wheel_open`
    (joueur 1) bloquent le cast en mode rank-up/roue. Sinon : `[p2_]spell_1/2/3/4`
    → `_try_cast_slot(i)`, `[p2_]ulti` → `_try_cast_slot(SpellBook.ULTI_SLOT)` — vérifie
    slot non null/non passif/cooldown libre/cible dans cast_range (si spell non zone).
    5 timers de cooldown (4 actifs + ulti). L'ulti passe par les mêmes `_cast_handlers`
    et le même système de zone/smartcast que les sorts normaux.
  - Statuts de buff héros (Phase 19.2) : `attack_speed_buff` (intervalle d'attaque =
    `attack_cooldown / (1 + valeur)`, relu à chaque cycle de l'`AttackTimer`) et
    `lifesteal` (soin = `attack_damage * valeur` à chaque auto-attaque réussie).
    `_heal(amount)` : soin clampé + barre + `hero_health_changed`.
  - Rayon Ardent : `Line2D` enfant du héros, suit `visual.rotation` ; héros immobile
    tant que `_ray_time_left > 0` ; tick 0.25s sur `get_lane_hostiles()` ; arrêté à la mort.
  - `get_lane_hostiles() -> Array[Node2D]` : **seul point d'accès** aux cibles
    hostiles par groupe — `enemies` + `player_units` filtrés sur
    `body.player_id == player_id` (= lane du héros). Les groupes sont globaux au
    SceneTree et les deux lanes du splitscreen partagent les mêmes coordonnées :
    tout sort qui cherche des cibles par distance DOIT passer par cette méthode.
    (Zones/projectiles/AttackArea utilisent la physique, isolée par SubViewport.)
  - `_find_nearest_in_range(range: float) -> Node2D` : plus proche de
    `get_lane_hostiles()` dans `range`, ou `null`.
  - `_zone_spell_ids: Array[StringName]` : ids des sorts de zone posée qui bypass
    le check de cible (`assist_slow_field`, `dps_fire_pit`). Initialisé dans `_ready()`.
  - `HealthBar` (instance de `health_bar.tscn`) au-dessus du héros, mise à
    jour via `health_bar.set_ratio(health / max_health)`.
- `scripts/spells/chain_lightning.gd` (`class_name ChainLightning extends Node2D`) :
  - `static func cast(parent, caster, spell)` : trouve la cible initiale dans `cast_range`,
    construit la chaîne de rebonds (`chain_count` max, chacun dans `chain_range` du précédent,
    sans répétition), applique `take_damage(damage * falloff^i, caster_pid)`. Instancie un nœud
    visuel dans `parent` : segments bleu-électrique `draw_line` 3px + cercles aux cibles,
    alpha 1→0 en 0.3s via Tween.
  - `damage_falloff` et `chain_count` lus depuis `spell.base_values` directement (pas via
    `get_value`) car ils ne scalent pas.
- `scripts/ui/zone_indicator.gd` (Node2D standalone) : `radius`, `color`. `_draw()` :
  `draw_circle` + `draw_arc` avec alpha x3 clampé. Utilisé par le système smartcast dans hero.gd.
- `scripts/spells/fireball.gd` (`Area2D`, `collision_mask = 2`) :
  - Propriétés : `spell_data: SpellData`, `caster_player_id: int = -1` (injecté
    par `hero.gd._cast_fireball()` avant ajout à la scène).
  - `_ready()` : lit `_speed` et `_damage` via `SpellLibrary.get_value()`.
  - `_process()` : avance `direction * _speed * delta`, se détruit si hors écran.
  - `body_entered` : si groupe `enemies` ou `player_units`, appelle
    `take_damage(_damage, caster_player_id)` — le stat tracking se fait dans
    `enemy.gd.take_damage()` via `caster_player_id`.
- `scripts/enemy/enemy.gd` (`extends BaseUnit`) : logique spécifique aux ennemis
  de vague. Groupe `enemies`, ajouté à `"lane_enemies_{player_id}"` dans `_ready()`
  (utilisé par la minimap). `@export var gold_reward`, `xp_reward`.
  - Surcharge `take_damage` : enregistre `record_damage()` sur l'attaquant via
    `_last_attacker_id`, puis appelle `super()`.
  - Surcharge `_on_death` : crédite `gold_reward`/`xp_reward` et `record_kill()`
    sur le dernier attaquant.
  - Toute la logique de mouvement (formation en cercle, aggro, base) est héritée
    de `BaseUnit` (voir ci-dessous).
- `scripts/enemy/enemy_animated.gd` (`extends enemy.gd`) : variante animée.
  Exports `tex_idle/walk/attack/hurt/death: Texture2D`. `_setup_frames()` construit
  `SpriteFrames` à runtime (auto-détection count = `tex.get_width() / FRAME_SIZE`).
  Override `_on_attack_timer_timeout`, `take_damage`, `_on_start_death_sequence`.
  `AnimatedSprite2D` enfant, flip_h selon `velocity.x`.
- `scenes/enemy/enemy_demon.tscn` / `enemy_blood_monster.tscn` : utilisent
  `enemy_animated.gd`, sprites 100×100px depuis `assets/sprites/enemies/`.
- `scripts/base/base.gd` : Area2D (`collision_mask = 7`, détecte les layers
  `hero`, `enemy` et `player_unit`). Si le corps entrant est le héros allié
  (`"hero_{team_id}"`) : active `body._on_base = true` (regen HP). Sinon si
  `enemies` ou `player_units` : `queue_free()` + `GameManager.team(team_id).damage_base(1)`.
  `body_exited` reset `_on_base = false` pour le héros. `@export var team_id: int = 0`
  injecté par `PlayerView`.
- `scripts/wave_spawner/wave_spawner.gd` : boucle de vagues. Chaque vague
  spawn `min(3 + floor(vague / 2), 12)` ennemis, espacés de
  `time_between_spawns`, puis attend `time_between_waves` avant la suivante.
  Stats (Phase 21.1, source `docs/MONSTERS.md` §2) : constantes `BASE_*` appliquées par
  `_configure_enemy()` **avant** `add_child` ; PV et dégâts × `(1 + 0.06 × (L − 1))` avec
  `L = _defending_team_level()` (niveau moyen des héros de l'équipe propriétaire de la
  lane). Vitesse et récompenses fixes (indépendantes du niveau et de la vague).
  Phase 21.3 : `_incoming_choices()` = `wave_choices` de l'équipe **adverse** →
  multiplicateurs `WaveUpgrades.get_multiplier()` (count, health, damage, speed, reward)
  dans `_configure_enemy()` ; traits après `add_child` dans `_apply_post_spawn_traits()`
  (Siège : `prioritize_towers` + `tower_damage_multiplier` ; Élites :
  `status_manager.cc_resistance` + bouclier INF ; visuel `apply_variant_visual()`).
- `BaseUnit` (21.3) : `prioritize_towers` (ciblage tour > héros), `_damage_against(body,
  dmg)` (×`tower_damage_multiplier` sur les tours, utilisé par BaseUnit et
  enemy_animated), `apply_variant_visual(tint, scale)` (sprite seulement, pas le corps).
- `StatusEffectManager.cc_resistance` (21.3) : réduit la valeur des `slow` et la durée
  des `stun` appliqués.
- `scripts/ui/hud.gd` (scène racine seule, construit en code dans `_init`) : trois blocs
  `MenuTheme.hud_panel()` (fond sombre translucide, liseré bois) en haut de l'écran.
  - Gauche : « Vague N », compte à rebours, `upgrades_label` (état des vagues reçues /
    envoyées / palier de monstres, écrit par `WaveUpgradeUI` via `status_target`).
  - Centre : notre base et la base adverse (si adversaire) — château aux couleurs de
    l'équipe (shader du drapeau), barre de PV, valeur (rouge sous 33 %). Filtre
    `base_health_changed` sur `team_id`.
  - Droite : or, revenu (+X / 20 s), or d'équipe (si plusieurs joueurs) et familles
    draftées en pastilles (`SpellLibrary.FAMILY_COLORS`). Le niveau du héros n'y est
    plus (barre de sorts).
  - `set_gold_visible(v)` : masque l'or (Survie côté joueur, `spawn_enabled = false`).
  - Premier rafraîchissement différé : `player_id` est posé par PlayerView après le
    `_ready` du HUD.
  - Survie : le panneau « Ordinateur » (`scripts/survival/survival.gd`) reprend le style.
- `scripts/ui/draft_screen.gd` (`scenes/ui/draft_screen.tscn`) : 5 boutons
  "carte" (toggle) pour DPS/Tank/Heal/Assist/Fortify. Le joueur en sélectionne
  exactement 3, le bouton "Confirmer" s'active et émet `families_confirmed(families)`.
  `var player_id: int` injecté par `PlayerView`. Si `player_id == 1` :
  `_setup_gamepad_focus()` configure `focus_neighbor_left/right` sur les 5 cartes
  (navigation circulaire) + `focus_neighbor_bottom` vers Confirmer, et `grab_focus()`
  sur la première carte. D-pad/stick + A (`ui_accept`) pour naviguer et sélectionner.
- `scripts/ui/level_up_screen.gd` (`scenes/ui/level_up_screen.tscn`) : 4 cartes
  construites en code (PanelContainer parchemin : icône, nom à la couleur de la famille
  + liseré, rang, description en encart) pour les choix de
  `SpellBook.get_level_up_choices(level)`. `player_id` injecté par `PlayerView`.
  - `show_choices(level, choices)` : titre « Niveau N » (ou « Ultime débloqué · Niveau
    N »), remplit / cache les cartes ; manette : croix ← / →, A.
  - Sort déjà équipé (`_find_equipped()`) : « Amélioration : rang N+1 » + description
    au rang suivant ; sinon « Nouveau sort » / « Ultime » au rang 1.
  - Clic sur une carte : cache l'écran et émet `spell_chosen(level, spell)`.
  - `pause_game` (2026-10-14) : vrai si un seul joueur local hors ligne (bac à sable,
    survie) — le choix met le jeu en pause (`PROCESS_MODE_ALWAYS` le temps du choix),
    « Masquer » relance le jeu, « Choix » le remet en pause ; `close()` (fin de partie)
    ne laisse pas le jeu en pause. Le rank up par la barre de sorts (Ctrl+1-4) ne met
    pas en pause.

## Héros et archétypes
- `resources/heroes/hero_archetype.gd` (`class_name HeroArchetype`, `Resource`) :
  définit un archétype de héros.
  - Identité : `id: StringName`, `name: String`, `description: String`, `icon: Texture2D`.
  - Stats de base (niveau 1) : `base_health`, `base_armor` (0.0–1.0, réduction de dégâts),
    `base_attack_damage`, `base_attack_speed` (attaques/s), `base_move_speed`, `base_attack_range`.
  - Scaling par niveau : `health_per_level`, `armor_per_level`, `attack_damage_per_level`,
    `attack_speed_per_level`, `move_speed_per_level`, `attack_range_per_level`.
  - Bonus de famille de spell : `family_bonuses: Dictionary` (famille → multiplicateur,
    ex. Bruiser `{DPS: 1.05, Tank: 1.05}`), lu par `get_family_bonus(family)` (1.0 si
    absente). Appliqué par `SpellLibrary.get_value()` quand `hero` est passé en paramètre.
  - Passifs : `cleave_ratio` / `cleave_radius` (Balayage, Tank), `lifesteal` (Bruiser),
    `aura_attack_speed` (Moine : `Hero._aura_attack_speed_bonus()`, meilleur bonus des alliés
    vivants dont la portée couvre le héros, ajouté dans `_current_attack_interval()` ;
    cercle `_aura_ring` visible par tous).
  - Attaque à distance : `projectile_color`, `projectile_radius` (`NetFx.projectile`).
  - Passifs d'équipe : `TeamState.get_stacked_passive_value()` applique à chaque copie le
    bonus de famille de l'archétype de son propriétaire (`_hero_of(pid)`).
  - `level_gains_text()` : gains de stats d'un niveau (écran de level up, survol du
    « Niv. » de la barre de sorts).
  - Sprites : `sprite_idle/run/attack/hurt/death: Texture2D` (strips horizontaux),
    `sprite_frame_width/height: int`, `sprite_scale: float` (défaut 1.0, appliqué
    à l'`AnimatedSprite2D` par `hero_visual.gd` — 0.7 pour le Distance).
- Archétypes disponibles (3 `.tres` dans `resources/heroes/`) :
  - **Tank** (`hero_tank`) : PV 80 (+8/niv), armor 20% (+1%/niv),
    ATK 5 (+0.5/niv), portée 60 — résistant, soutien de ligne. Passif d'archétype
    **Balayage** (`cleave_ratio` 0.5, `cleave_radius` 50 → `hero._cleave()`).
  - **Bruiser** (`hero_bruiser`) : PV 50 (+4/niv), armor 10% (+0.5%/niv),
    ATK 6 (+0.9/niv), portée 60 — équilibré DPS/résistance.
  - **Distance** (`hero_ranged`) : PV 35 (+3/niv), armor 0%,
    ATK 8 (+1/niv), portée 150 — fragile, très offensif à distance.
- `move_speed_per_level` et `attack_range_per_level` sont `0.0` pour tous les
  archétypes — vitesse et portée ne scalent pas au niveau (cf. `docs/STATS.md`).
- **Invariant critique** : `hero.gd._recalculate_base_stats()` est l'unique source
  de vérité des stats. Il réinitialise TOUJOURS les stats aux valeurs archétype +
  niveau AVANT d'appliquer les bonus passifs (`_apply_passive_bonuses()`). Ne jamais
  accumuler de bonus entre deux recalculs — sinon les effets passifs s'empilent à l'infini.

## Spells
- `resources/spells/spell_data.gd` (`class_name SpellData`, `Resource`) :
  définit un spell.
  - `id: StringName`, `name: String`, `description: String` (peut contenir
    `{value}`, remplacé dynamiquement par la valeur calculée à l'affichage).
  - `family: StringName` (`DPS` / `Tank` / `Heal` / `Assist` / `Fortify`).
  - `icon: Texture2D` (nullable, placeholder pour l'instant).
  - `base_values: Dictionary` (ex: `{ "damage": 25.0, "cooldown": 2.0 }`).
  - `cast_range: float` (défaut `0.0` = pas de limite). `> 0` = portée max en px.
    `_try_cast_slot` bloque le cast si aucune cible dans ce rayon (sauf zones posées).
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
  - `get_ultis(family := &"") -> Array[SpellData]` : ultis d'une famille (toutes si vide).
  - `get_value(spell, key, at_level := -1, hero = null) -> float` :
    si `is_fixed_key(spell, key)` (`FIXED_KEYS` dont `cooldown`, ou `SPELL_FIXED_KEYS`
    propres au sort) → `base_values[key]` brut. Sinon `base_values[key] * (1 + 0.15 *
    (level - 1))`, puis multiplie par `hero.archetype.get_family_bonus(spell.family)` si
    `hero` fourni. Clés à paliers (`STEP_KEYS`, ex. `chain_count`) : +1 tous les N rangs.
  - `is_fixed_key(spell, key)` : `FIXED_KEYS` (tous les sorts) ou `SPELL_FIXED_KEYS`
    (un sort) — utilisé par `get_value()` et le Grimoire.
  - Level up : `SpellBook.can_reroll()` / `reroll_choices()` — 1 relance du tirage par
    partie (`REROLLS_PER_MATCH`, remise à zéro par `reset()`), seulement pour un tirage
    aléatoire ; bouton dans `LevelUpScreen`. `Grimoire.rank_changes(spell, de, à)` donne
    les lignes « avant → après » (cartes d'amélioration, infobulle de la SpellBar).
  - **Évolutions du rang 5** : `SpellEvolutions` (`scripts/core/spell_evolutions.gd`,
    données = SPELLBOOK.md) ; choix rangé dans `SpellData.evolution`. Valeurs (`mult` /
    `add`) appliquées par `get_value()` après le rang ; effets (`params`) lus dans le code
    du sort (`param`, `scaled`, `has`). `SpellBook.spell_needing_evolution()` →
    `PlayerView._show_next_level_up()` ouvre `LevelUpScreen.show_evolutions()` en
    priorité ; `SpellBook.apply_evolution()` (RPC vers l'hôte) ; `net_export` des sorts =
    [id, rang, évolution]. Passifs d'équipe : `TeamState.has_team_evolution()`.
    Statuts ajoutés : `burn` (Brûlure, `BaseUnit._tick_burn`), `plunder` (Pillage,
    `Enemy._on_death`) ; tours : `Tower.regen_ratio` (Réparations), plusieurs tours par
    type (`Hero._towers[spell_id]` = liste).
  - Roue d'envoi : encart du monstre sélectionné (`RadialWheel._info`,
    `Grimoire.monster_note`, `MonsterRoster.get_stat_mult`).
    Rétrocompatible : `hero = null` → comportement identique à avant.
    Aucun spell ne calcule ses propres valeurs.
  - `format_description(spell, at_level := -1) -> String` : remplace
    `{value}` dans `spell.description` par `get_value()` de la première clé
    de `base_values`, formatée (pourcentage si < 1, sinon nombre à 1
    décimale). `at_level` permet de prévisualiser la valeur au rang
    suivant (utilisé par `LevelUpScreen` pour les rank-up).
- 15 ressources `.tres` dans `resources/spells/` (2+ par famille DPS + 2 ultis + autres familles) :
  - DPS : `dps_fireball` (actif, Phase 3.5), `dps_chain_lightning` (rebonds, Phase 13.2),
    `dps_fire_pit` (zone posée, Phase 13.3), `dps_execute` (exécution, Phase 13.4).
  - Tank : `tank_iron_skin` (passif, implémenté en Phase 3.5), `tank_taunt`.
  - Heal : `heal_flash_heal` (actif, Phase 15.1), `heal_sanctuary` (zone, Phase 15.2),
    `heal_life_drain` (drain, Phase 15.3), `heal_retribution_shield` (bouclier, Phase 15.4).
  - Assist (passifs d'équipe + 1 actif) : `assist_slow_field` (actif, zone),
    `assist_gold_rush` (passif d'équipe, Phase 19.1), `assist_frost_strikes`
    (passif d'équipe, Phase 19.1 — remplace `assist_speed_boost`, supprimé).
  - Fortify (Phase 20, tours) : `fortify_archer_tower`, `fortify_frost_tower`,
    `fortify_breach_tower` (actifs, posent une tour), `fortify_master_builder` (passif).
    Base Shield / Reinforced Walls supprimés.
  - Ultis (3 par famille, `is_ulti = true`, `family` = famille) — fiches dans SPELLBOOK.md :
    - DPS (Phase 19.2) : `ulti_meteor_strike` (zone télégraphiée), `ulti_frenzy`
      (statuts `attack_speed_buff` + `lifesteal`), `ulti_burning_ray` (canalisé).
    - Tank (Phase 19.3) : `ulti_earthquake` (dégâts + stun autour du héros),
      `ulti_fortress` (statut `invulnerable` + taunt de toute la lane),
      `ulti_colossus` (`_colossus_health_bonus` intégré à `_recalculate_base_stats()`,
      `HeroVisual` agrandi, knockback sur auto-attaque, `_colossus_timer`).
    - Heal (Phase 19.4) : `ulti_mass_heal` (% des PV max de chaque héros de l'équipe,
      toutes lanes), `ulti_guardian_angel` (statut `guardian_angel` → PV ≥ 1 dans
      `take_damage`), `ulti_fountain_of_life` (zone persistante : soigne les héros de
      l'équipe, blesse `enemies`/`player_units`).
    - Assist (Phase 19.5) : `ulti_war_cry` (`damage_buff` + `attack_speed_buff` sur les
      héros de l'équipe), `ulti_horde_call` (buffs sur les unités de `sender_team_id` =
      équipe du lanceur), `ulti_gold_fever` (`TeamState.boost_kill_rewards`).
    - Fortify (Phase 20.B) : `ulti_wall` (`Wall`, bloque les monstres), `ulti_bastion`
      (`Tower.overcharge()` sur le groupe `towers_N`), `ulti_mortar` (`Tower` géante,
      obus = zones télégraphiées).

## Unités envoyables (bâtiment de spawn)

### BaseUnit — classe de base commune
`scripts/units/base_unit.gd` (`class_name BaseUnit`, `extends CharacterBody2D`) :
logique partagée entre ennemis de vague et unités envoyées par le joueur.
- **Stats exportées** : `max_health`, `speed`, `attack_damage`, `attack_range`,
  `attack_cooldown`, `aggro_range`, `direction` (`1` = vers le bas, `-1` = vers
  le haut, réservé pour le futur multi-lane), **`team_id`** = ligne (équipe) où se
  trouve le monstre (était `player_id` avant la Phase 22).
- **`_ready()`** : initialise `health`, connecte `AttackTimer`, trouve `base_node`
  via `"base_team_{team_id}"`, duplique le `CircleShape2D` de l'`AttackArea`
  (évite de modifier une ressource partagée), calcule `_slot_angle` (angle doré
  unique par instance).
- **Mouvement en cercle** (`_physics_process`) : si un héros est dans `AggroArea`,
  cible `hero_pos + Vector2.from_angle(_slot_angle) * attack_range * 0.85` et
  avance vers ce point. S'arrête quand `dist <= attack_range` (`velocity = ZERO`).
  Sinon se dirige vers `base_node`, sinon avance `Vector2.DOWN * direction * speed`.
  Chaque combattant a un slot angulaire unique → les groupes forment naturellement
  un cercle autour du héros au lieu de se superposer.
- **`apply_knockback(direction: Vector2, force: float)`** : initialise `_knockback_velocity`.
  Dans `_physics_process`, si knockback > 10 px/s → prend la priorité sur tout mouvement (y compris
  stun/taunt), décélère à `KNOCKBACK_FRICTION = 800 px/s²`. Hero uniquement côté émetteur.
- **Statuts supplémentaires gérés dans BaseUnit** :
  - `"taunt"` (`_physics_process`) : force le ciblage du héros qui a lancé le taunt
    (`status_manager.get_status_source(&"taunt")` → `hero_{source}`), bypass aggro normale.
  - `"attack_debuff"` : multiplie dégâts par `(1 - debuff_value)`.
  - `"damage_buff"` : multiplie dégâts par `(1 + valeur)` + aura rouge (Appel de la Horde).
    Dégâts calculés par `_compute_attack_damage()` — seul point de calcul, aussi utilisé
    par `enemy_animated.gd._apply_attack_damage()`.
  - `"speed_buff"` (`_physics_process`) : `effective_speed *= (1 + valeur)`.
  - `"stun"`, `"slow"`, `"shield"` : voir Phase 11.
- **`unit.gd`** : `sender_team_id` = équipe qui a envoyé l'unité (≠ `player_id`, la lane
  où elle se trouve), `monster_id` (type du roster). Renseignés par `lane.receive_monster()`.
- **`take_damage(amount, attacker_player_id=-1)`** : réduit `health`, met à jour
  la `HealthBar`, émet `damage_dealt`, flash rouge. À 0 PV : appelle `_on_death()`
  puis `_on_start_death_sequence()`.
- **`_on_death(attacker_player_id)`** : virtual, implémentation vide — surcharger dans les sous-classes.
- **`_on_start_death_sequence()`** : virtual, implémentation par défaut = `queue_free()`.
  `enemy_animated.gd` surcharge pour jouer l'animation de mort avant de libérer le nœud.
- **`_find_hero_in_aggro_range()`**, **`_flash()`** : communs.
- **`_on_attack_timer_timeout()`** : guard stun, applique `attack_debuff` si actif,
  applique dégâts sur les corps dans `AttackArea` (groupe `hero`). Si au moins un
  hit : `get_node_or_null("Visual")` + guard `has_method("flash_attack")` →
  `visual.flash_attack()` (flash orange-jaune sur l'AnimatedSprite2D de l'unité).

### Scripts spécifiques
- `scripts/enemy/enemy.gd` (`extends BaseUnit`) : `gold_reward`, `xp_reward`,
  tracking `_last_attacker_id`. Surcharge `take_damage` (record_damage) et
  `_on_death` (gold/xp/kill). Groupe `"lane_enemies_{player_id}"` dans `_ready()`.
- `scripts/units/unit.gd` (`extends BaseUnit`) : ajoute `cost: int`.
  Groupe `"lane_units_{player_id}"` dans `_ready()` (utilisé par la minimap).
  Groupe `player_units`. Les scènes `.tscn` pointent toujours vers `enemy.gd` /
  `unit.gd` — aucun changement de scène requis.

### Visuels d'unités — unit_visual.gd
`scripts/units/unit_visual.gd` (`extends AnimatedSprite2D`) :
- Construit `SpriteFrames` à runtime depuis une texture strip 96×24px (4 frames × 24×24).
- `FRAME_SIZE = 24`, `ANIM_FPS = 8.0`, animation `"walk"` en boucle.
- `texture_filter = TEXTURE_FILTER_NEAREST` (pixel-art net).
- `_process()` : `flip_h` selon `parent.velocity.x`.
- `flash_attack()` : `modulate = Color(2.0, 1.4, 0.2)` → `Color.WHITE` en 0.18s (Tween).

### Scènes d'unités
- `scenes/units/unit_melee.tscn` : `Visual` = `AnimatedSprite2D` + `unit_visual.gd`
  + `creature-sheet.png`, `scale = Vector2(1.5, 1.5)`.
  Stats : `max_health=30`, `speed=60`, `attack_damage=5`, `attack_range=20`, `cost=10`.
- `scenes/units/unit_ranged.tscn` : `Visual` = `AnimatedSprite2D` + `unit_visual.gd`
  + `creature-sheet (1).png`, `scale = Vector2(1.5, 1.5)`.
  Stats : `max_health=15`, `speed=80`, `attack_damage=8`, `attack_range=150`, `cost=20`.
- Depuis la Phase 21.4, les stats ci-dessus ne sont que des valeurs de gabarit :
  `MonsterRoster.configure()` les écrase à chaque envoi.
- `HealthBar` positionné à `y = -24` (adapté à l'échelle ×1.5).
- Anti-stacking : `collision_layer = collision_mask = 4` (layer `player_unit`) —
  les unités se bloquent entre elles via `move_and_slide`, + décalage aléatoire
  (±20px x, ±10px y) au spawn.
- **Roster envoyable** (Phase 21.4, source `docs/MONSTERS.md` §5) :
  `scripts/core/monster_roster.gd` (`class_name MonsterRoster`, données statiques) :
  `IDS` (ordre de la roue), `IMPLEMENTED` (jouables), `DATA` (coût, stock, recharge,
  stats, portée, `count`, visuel provisoire, flags), paliers (`TIER_*`), `PAGE_SIZE`.
  Les 2 scènes `unit_melee.tscn` / `unit_ranged.tscn` servent de gabarit :
  `MonsterRoster.configure(unit, id, tier)` écrase les stats **avant** `add_child`,
  `apply_visual()` teinte / redimensionne le sprite après.
  - `PlayerState` : `monster_tier`, `monster_stock` (+1 toutes les `regen` s jusqu'au max,
    dans `_process`), `can_send_monster()`, `consume_monster_send()` (or, +income
    `cost/10`, stock −1, `record_unit_sent`), `refill_monster_stock()`.
  - `TeamLine.receive_monster(id, tier, sender_team_id)` : fait apparaître le(s)
    monstre(s) dans la ligne (`unit.team_id` = ligne). Utilisé par `SpawnPanel` et l'IA.
  - Flag `BaseUnit.rush_base` (Coureur) : aucun ciblage ni attaque, fonce vers la base
    (le taunt reste prioritaire).
  - Comportements spéciaux (Phase 21.5), posés par `MonsterRoster.configure()` :
    Sapeur = `prioritize_towers` + `tower_damage_multiplier` (comme le trait Siège) ;
    Assassin = `BaseUnit.ignore_towers` + `aggro_range` 400 (la forme d'`AggroArea` est
    désormais dupliquée et redimensionnée dans `BaseUnit._ready()`) ; dans `unit.gd` :
    Chaman = `heal_aura_per_sec/radius` (soigne toutes les 0.5s les `line_units_{team}` de
    même `sender_team_id`, via `BaseUnit.heal()`), Kamikaze = `explosion_damage/radius`
    (explose quand `_get_attack_targets()` n'est pas vide : héros `heroes_team_{team}` +
    tours `towers_team_{team}` dans le rayon, puis meurt), Saboteur = `silence_duration` (hook
    `BaseUnit._on_hit(body)` : au premier coup sur le héros → `hero.silence_random_spell()`).
  - `hero.silence_random_spell(duration) -> bool` : statut `silence` (valeur = slot 0-3,
    sort actif non passif au hasard, jamais l'ulti), non cumulable ; `get_silenced_slot()` ;
    `_try_cast_slot()` refuse le slot bloqué ; SpellBar : voile violet plein sur ce slot.
- `scripts/ui/spawn_panel.gd` (`scenes/ui/spawn_panel.tscn`, UI de cartes **masquée**,
  rebranchée sur Grunt / Archer) :
  - `var player_id: int` : injecté par `PlayerView`.
  - `get_wheel_pages() -> Array` : pages de `RadialWheelEntry` depuis `MonsterRoster`.
  - `send_monster(id, count) -> int` : envoie jusqu'à `count` fois (s'arrête dès que
    l'or ou le stock manque) dans la **ligne de l'équipe adverse** (`line_{équipe adverse}`),
    sinon dans sa propre ligne (solo / coop, pour tester).
- `scripts/ui/radial_wheel_entry.gd` (`class_name RadialWheelEntry extends RefCounted`) :
  `monster_id`, `label`, `color`, `player_id` ; `get_cost()`, `get_stock()`,
  `can_send()` lus en direct depuis `PlayerState`.
- `scenes/ui/radial_wheel.tscn` + `scripts/ui/radial_wheel.gd` (`CanvasLayer`,
  `layer = 10`, `class_name RadialWheel`) : roue d'envoi **à pages** (`open(pages)`,
  dernière page mémorisée), rendue au-dessus de toute l'UI. Joueur 0 : Tab = bascule
  (PlayerView), clic gauche/droit **sur l'anneau** (`_is_on_ring`) = 1 / max sans fermer,
  molette ou flèches cliquables (`get_page_arrow_rects()`) = page, clic loin de la roue
  ou Échap = fermer. Joueur 1 : LT maintenu, L1/R1 = page. Constantes de géométrie
  (`RADIUS`, `INNER_RADIUS`, flèches) partagées avec `radial_wheel_control.gd`. Redessinée chaque
  frame (stock, recharge, or). `radial_wheel_control.gd` : segments grisés si envoi
  impossible, nom + stock, arc de recharge, coût au centre (rouge si or insuffisant),
  "Page N/M". `close()` → caché. `_process` met à jour `_selected` :
  joueur 0 via angle souris, joueur 1 via stick droit (`p2_aim_*`). `get_selected()`
  retourne l'entrée courante. `_input()` consomme tous les `InputEventMouseButton`
  quand la roue est visible — les clics ne traversent pas jusqu'au spell choice
  screen ou aux boutons rank-up en dessous.
  `_input()` consomme tous les `InputEventMouseButton` quand visible ; émet
  `mouse_spawn_pressed(is_max: bool)` sur clic gauche/droit — `PlayerView` reçoit
  le signal (player 0 uniquement) et appelle `_wheel_spawn(1)` ou `_wheel_spawn_max()`.
  `scripts/ui/radial_wheel_control.gd` (Control enfant) : `_draw()` dessine N
  segments avec `draw_colored_polygon` + `draw_arc` blanc pour le segment sélectionné,
  labels unités et coût au centre.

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
- La `Base` a `collision_mask = 7` (layers `hero` + `enemy` + `player_unit`) :
  elle détecte le héros allié (pour la regen HP), les ennemis et les unités
  du joueur arrivés au bout de la lane.
- Layer 4 : `tower` (bit 8, `Tower.COLLISION_LAYER_TOWER`) — tours Fortify.
  `BaseUnit._ready()` ajoute ce bit au mask de son `AttackArea` et `AggroArea`
  (fait en code, pas dans les .tscn). Aucun CharacterBody ne l'a dans son mask →
  les tours ne bloquent pas le passage.
- Layer 5 : `wall` (bit 16, `Wall.COLLISION_LAYER_WALL`) — Muraille. `BaseUnit._ready()`
  l'ajoute au `collision_mask` du corps → seuls les monstres sont bloqués (le héros a
  `collision_mask = 0`).

## Tours de défense (Fortify, Phase 20)
- `Tower.overcharge(duration, speed_mult, range_bonus)` (Bastion) : tick et portée
  modifiés, invulnérable, durée de vie remise au max et figée ; `visual_scale` (Mortier).
- `scripts/towers/wall.gd` (`class_name Wall extends StaticBody2D`, en code) : arc de
  `SEGMENT_COUNT` rectangles autour de la base (`radius`, `arc_span`), durée limitée,
  fondu à la fin.
- `scripts/towers/tower.gd` (`class_name Tower extends StaticBody2D`), construite en
  code (pas de .tscn). Générique : ne connaît aucun spell — comportement dans
  `on_tick: Callable(tower, targets)` appelé tous les `tick_interval` (pattern Zone).
  - Champs : `spell_id`, `owner_player_id`, `max_health`, `duration`, `attack_range`,
    `tick_interval`, `tower_color`. Groupes `towers` et `towers_N`.
  - Cibles : `get_hostiles_in_range()` via une `Area2D` interne (mask 6) → physique,
    donc isolée par SubViewport (splitscreen OK).
  - `take_damage(amount)` (appelé par les monstres), `remove()` (détruite / expirée /
    remplacée, émet `tower_removed`), `spawn_shot_fx(target_pos)`.
  - `_draw()` : portée discrète, socle + sommet coloré, arc de durée de vie restante.
- `hero.gd` :
  - `_tower_spell_ids` (inclus dans `_zone_spell_ids` → smartcast / indicateur, rayon
    de l'indicateur = clé `range`). `_clamp_cast_position()` ne fait que borner à
    `cast_range` ; `_is_valid_cast_position()` refuse les tours hors de la moitié de
    ligne côté base → indicateur rouge (`zone_indicator.valid`), pose refusée sans
    cooldown (smartcast : cercle rouge bref).
  - `_place_tower(spell, slot, pos, color, tick_interval, on_tick)` : 1 tour par type
    (`_towers[spell_id]`, l'ancienne est `remove()`), applique Maître Bâtisseur
    (`_master_builder_bonus()` : +PV et +durée, passif personnel).
  - `_cast_archer_tower` (tir sur le plus proche), `_cast_frost_tower` (impulsion de
    slow), `_cast_breach_tower` (statut `vulnerable` réappliqué toutes les 0.5s).
- `BaseUnit` : priorité de ciblage héros > tour (`_find_tower_in_aggro_range()`) > base ;
  `_get_attack_targets()` = héros au contact, sinon une tour (aussi utilisé par
  `enemy_animated.gd`) ; statut `vulnerable` appliqué dans `take_damage()`.
- `TeamState._on_spells_changed()` : PV max de la base = 30 + bonus Maître Bâtisseur
  cumulé de l'équipe ; PV gagnés ajoutés aux PV courants ; remis à 20 dans `reset()`.

## Conventions
Voir `CLAUDE.md` à la racine pour les conventions de code (snake_case,
PascalCase, signaux préférés aux appels directs, etc.).

## Zone de jeu et caméra (Phase 10)

### Espace de jeu logique (Phase 17 — lane horizontale)
La lane est **horizontale** depuis Phase 17. Les constantes sont centralisées dans
`scripts/core/lane_constants.gd` (`class_name LaneConstants`) :
- `LANE_WIDTH = 1600.0` px (axe X) — 1280 avant le test n°1
- `LANE_HEIGHT = 450.0` px (axe Y) — 360 avant le test n°1
- `LANE_MARGIN_TOP = 80.0` px — marge gauche (spawn ennemis)
- `LANE_MARGIN_BOTTOM = 80.0` px — marge droite (base)

Les ennemis spawnent à **gauche** (x ≈ 80) et marchent vers la **droite** (base à x ≈ 1520).
`base_unit.gd` : direction fallback = `Vector2.RIGHT` (était `Vector2.DOWN`).

`LINE_SPACING = 1400` (Phase 22) : écart vertical entre deux lignes d'équipe dans le
monde partagé — aucune portée ne déborde d'une ligne à l'autre, et une caméra centrée
sur une ligne ne voit pas la voisine.

Positions (relatives à `origin` de la ligne) : `SpawnPoint (80, 225)`, `Base (1520, 225)`,
héros à x = 1320, répartis sur la hauteur s'ils sont plusieurs. `LaneBg` couvre
`origin → origin + (LANE_WIDTH, LANE_HEIGHT)`.

`hero.gd` : `lane_origin` + `lane_bounds` (posés par `TeamLine.add_hero`) bornent le
héros, le placement des tours et la Charge à SA ligne.

### Caméra (Phase 22 : dans PlayerView, plus dans le héros)
Voir `PlayerView` (section Scènes) : suit le héros dans sa ligne, bornée à la ligne
regardée, zoom molette / croix, bascule Espace / R3 vers la ligne adverse.
Zoom initial = largeur de la vue / `VIEW_WORLD_WIDTH` (1280) : zoom 1 en solo (1280×720)
comme en splitscreen (1280×360). La ligne (1600×450 depuis le test n°1) est plus
grande que la vue : la caméra suit le héros, bornée à la ligne.

**Étirement de la fenêtre (2026-10-14)** : `display/window/stretch/mode = canvas_items`,
`aspect = expand`. Tout le jeu raisonne en 1280×720 logiques (720 de haut minimum) et
l'affichage est agrandi pour remplir la fenêtre (plein écran, fenêtre redimensionnée) :
interface, ligne et écran partagé grandissent ensemble. En format plus large que 16:9, la
largeur logique s'étend (ex. 1299×720 en 1920×1064) — le zoom (largeur / 1280) suit.

### Minimap
`scenes/ui/minimap.tscn` + `scripts/ui/minimap.gd` (CanvasLayer, layer=5) +
`scripts/ui/minimap_draw.gd` (Control enfant), rendu `_draw()` rafraîchi à 10 FPS.

- **Une rangée par ligne d'équipe** (280×74) : ligne adverse en haut, la sienne en
  bas (une seule rangée en solo). Ancrage bas-droit.
- Monstres de vague rouges (`line_enemies_{team}`), monstres envoyés verts
  (`line_units_{team}`), base jaune, spawn bleu ; héros : soi en blanc, alliés en
  bleu, adverses en orange (`heroes_team_{team}`).
- Rectangle de la caméra de la vue (`minimap.camera`, posé par PlayerView), dessiné
  dans la rangée de la ligne regardée.

## Zones au sol génériques (Phase 12)

### Zone — scène réutilisable
`scenes/spells/zone.tscn` (Area2D, `collision_layer=0`, `collision_mask=7`) +
`scripts/spells/zone.gd` (`class_name Zone extends Area2D`).

**Deux modes :**
- `Mode.TELEGRAPHED` : zone visible mais passive pendant `cast_time` secondes
  (cercle rouge semi-transparent + arc de progression), puis explose une seule
  fois (`_trigger()`), flash rouge 0.15s, `queue_free()`.
- `Mode.PERSISTENT` : active immédiatement, tick toutes les `tick_interval`
  secondes, se détruit après `duration` secondes. Visuel : cercle pulsant
  dans `zone_color`.

**Propriétés :**
- `radius`, `cast_time`, `duration`, `tick_interval`, `caster_player_id`
- `target_groups: Array[StringName]` — groupes détectés (ex. `["enemies"]`)
- `zone_color: Color` — couleur visuelle (mode PERSISTENT uniquement)
- `on_tick: Callable` — appelé pour chaque corps dans la zone à chaque tick.
  Reçoit `(body: Node)`. **Aucune logique de spell ici — tout est dans le Callable.**
- `on_visual_update: Callable` — optionnel, reçoit `(ratio: float)` 0→1
  pendant le cast (TELEGRAPHED).

**Détection :** `collision_mask = 7` (layers hero + enemy + player_unit).
Filtrage par groupe dans `_trigger()` pour rester indépendant des layers.
`CollisionShape2D` (CircleShape2D, rayon = `radius`) créé programmatiquement
dans `_ready()`.

**Visuel (`_draw()` sur Area2D) :**
- TELEGRAPHED : `draw_circle` rouge 25% alpha + `draw_arc` rouge 90% alpha
  (de -π/2 à -π/2 + 2π × progress) → telegraphe visuel classique.
  Flash : `draw_circle` rouge 60% alpha pendant 0.15s post-trigger.
- PERSISTENT : `draw_circle` + `draw_arc` dans `zone_color`, alpha pulsant
  à 0.5 Hz via `sin(Time.get_ticks_msec() * 0.001 * π)`.
- `queue_redraw()` appelé chaque frame dans `_process()`.

### ZoneFactory — helpers de construction
`scripts/spells/zone_factory.gd` (`class_name ZoneFactory extends RefCounted`) :
- `const ZONE_SCENE` : preload de `zone.tscn`.
- `static func spawn_persistent_zone(parent, position, radius, duration,
  tick_interval, target_groups, caster_player_id, zone_color, on_tick)` :
  instancie et configure une zone PERSISTENT, l'ajoute comme enfant de `parent`.
- `static func spawn_telegraphed_zone(parent, position, radius, cast_time,
  target_groups, caster_player_id, on_tick)` : même pattern, mode TELEGRAPHED.
- Utilisation depuis un spell : `ZoneFactory.spawn_persistent_zone(get_parent(), global_position, ...)`

**Invariant :** Zone ne connaît aucun id de spell. Tout effet (slow, dégâts, heal)
est dans le `on_tick` Callable passé par le spell. Pattern identique à StatusEffectManager.

### Slow Field (assist_slow_field) — premier usage
`hero.gd._cast_slow_field(spell, slot_index)` :
```gdscript
ZoneFactory.spawn_persistent_zone(
    get_parent(), global_position,
    SpellLibrary.get_value(spell, "radius"),
    SpellLibrary.get_value(spell, "duration"),
    0.5,  # tick toutes les 0.5s
    [&"enemies", &"player_units"],
    player_id,
    Color(0.3, 0.6, 1.0, 0.3),
    func(body): body.status_manager.apply_status(&"slow", 0.6, slow_pct, pid)
)
```
Slow durée 0.6s > tick_interval 0.5s → le slow reste actif sans clignoter entre
deux ticks. Valeurs : radius 120, duration 6s, slow 40%, cooldown 12s.

**Cette zone servira aussi de base** pour Sanctuary (heal), Meteor Strike (explosion
TELEGRAPHED), et les attaques télégraphiées des mobs — même système, Callable différent.

## Système de statuts temporaires (Phase 11)

### StatusEffect — structure de données
`scripts/core/status_effect.gd` (`class_name StatusEffect extends RefCounted`) :
- Champs : `id: StringName`, `duration`, `remaining`, `value: float`,
  `source_player_id: int = -1`, `stacks: bool = false`.
- `_init(p_id, p_duration, p_value, p_source=-1, p_stacks=false)` : construit
  l'effet et initialise `remaining = duration`.
- Pur conteneur de données — aucune logique de jeu.

### StatusEffectManager — gestionnaire générique
`scripts/core/status_effect_manager.gd` (`class_name StatusEffectManager extends Node`) :
- `active_statuses: Array[StatusEffect]` : liste des effets actifs.
- **API** :
  - `apply_status(id, duration, value, source_player_id=-1, stacks=false)` :
    si `stacks=false` (défaut), **le plus fort gagne** : une valeur plus forte
    remplace l'effet existant (value + remaining = duration), une valeur égale
    rafraîchit (remaining = max des deux), une valeur plus faible est ignorée —
    jamais d'addition ni de downgrade (ex. 2 ondes de givre ou onde + Slow Field
    sur le même ennemi). Sinon crée un nouvel effet. Si `stacks=true`, empile
    toujours un nouvel effet.
  - `has_status(id)` → bool : vrai si au moins un effet avec cet id est actif.
  - `get_status_value(id)` → float : valeur du premier effet non-stackable
    (0.0 si absent).
  - `get_total_status_value(id)` → float : somme de toutes les valeurs pour
    cet id (pour les effets stackables).
  - `remove_status(id)` : retire tous les effets de cet id.
  - `consume_status_value(id, amount) -> float` : absorbe jusqu'à `amount`
    de valeur d'un effet (typiquement le bouclier), réduit/supprime les
    effets épuisés. Retourne la quantité effectivement absorbée.
- `_process(delta)` : décrémente `remaining` de tous les effets actifs,
  retire les expirés.
- **Invariant** : aucun id de statut spécifique ("slow", "stun", "shield")
  n'est connu du manager — seule la logique de tick/stack/refresh est ici.
  Tout ce qui est "slow modifie la vitesse" vit dans BaseUnit/hero.gd.

### Intégration dans BaseUnit et hero.gd
Les deux exposent `var status_manager: StatusEffectManager` (créé dans
`_ready()` via `StatusEffectManager.new(); add_child(status_manager)`).

Logique câblée dans `_physics_process` :
- **Stun** : si `has_status("stun")` → `velocity = ZERO`, move_and_slide, return.
- **Slow** : `effective_speed = speed * (1.0 - get_status_value("slow"))`.
  Appliqué à tous les déplacements (vers hero, base, ou input joueur).

Logique câblée dans `take_damage` :
- **Shield** : `absorbed = consume_status_value("shield", amount)`,
  `amount -= absorbed`. Si `amount <= 0`, return (dégât entièrement absorbé).
  Pour le héros : l'armor s'applique sur le montant résiduel après shield.

Logique câblée dans `hero._unhandled_input` :
- Stun bloque le cast de spells (guard `has_status("stun")` après le guard
  `is_dead`, avant les casts). Le zoom molette/croix directionnelle n'est pas bloqué.

### Indicateurs visuels
Méthode `_update_status_visuals()` appelée dans `_process()` des deux classes :
- **Shield actif** → modulate doré `Color(1.0, 0.85, 0.2)`.
- **Slow actif** (sans shield) → modulate bleu `Color(0.7, 0.8, 1.0)`.
- **Aucun statut** → modulate blanc (`Color.WHITE`).
- **Stun actif** → `_stun_label` (Label "💫", créé dans `_ready()`) devient
  visible au-dessus de l'entité. Ne change pas le modulate (priorité shield/slow
  conservée).

Note : `_flash()` (rouge 0.15–0.2s) et `_update_status_visuals()` coexistent ;
le flash l'emporte brièvement puis le modulate de statut est restauré au tick
suivant de `_process()`.

## AIOpponent — adversaire IA (Mode Survie)

`scripts/ai/ai_opponent.gd` (`extends Node`) : IA simple qui envoie des unités
dans une lane cible à intervalle régulier.

- Signal `state_changed(gold: int, income_per_tick: int)` : émis après chaque tick
  de revenu pour mettre à jour le HUD IA.
- `init(target_lane: Node)` : crée et démarre un `Timer` calé sur
  `PlayerState.PASSIVE_INCOME_INTERVAL` (20s).
- Constante : `AI_INCOME_BASE = 50` (20 avant la hausse des coûts d'envoi, Phase 21.4d).
  Coûts lus dans `MonsterRoster` (Grunt / Archer, T1).
- `income_level: int` : monte de `cost / 10` à chaque unité achetée — dépenses
  précédentes se reflètent dans l'income futur (même logique que `add_income()` joueur).
- `_spend_all()` : boucle tant que l'or couvre un Grunt → Grunt ou Archer (35% de
  chance d'Archer si l'or le permet), `target_lane.receive_monster(id)`. Pas de stock.
  Vide tout l'or disponible à chaque tick.
- L'IA ne possède pas de `PlayerState` et ne passe pas par `EventBus`. Son or et
  son income sont gérés localement et exposés uniquement via `state_changed`.

## Notes pour les phases futures
- **Icône héros dans SpellBar** : à gauche du globe HP, avec le niveau en
  overlay.
- **3v3 / 4v4** : une ligne par équipe est en place (Phase 22). Reste : en 4v4,
  **2 sous-lanes par ligne** (apparition des monstres alternée entre les deux).
- **Multi en ligne** (bloc B) : salon (héberger / rejoindre via IP du VPN), autorité de
  l'hôte sur le monde, chaque PC autoritaire sur le déplacement et la visée de son
  héros, réplication des lignes. Joueurs et périphériques sont découplés
  (`PlayerInput`, étape B1).
