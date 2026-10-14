# Assets graphiques — besoins

Liste des sprites et icônes à produire ou trouver, avec le format attendu pour qu'ils
s'intègrent au jeu. ✅ = existe déjà, ❌ = manquant (placeholder en jeu).

(Créé 2026-10 — à tenir à jour quand on ajoute un spell, un monstre ou une structure.)

---

## 0. Conventions de format

| Type | Format | Emplacement / nom | Remarques |
|---|---|---|---|
| **Icône de sort** | SVG carré (ou PNG 128×128 si on adapte le code) | `assets/sprites/icons/<spell_id>.svg` | Chargée automatiquement par la SpellBar si le fichier existe ; lisible à 64×64 px. Sinon, le nom du sort s'affiche. |
| **Personnage animé** (héros, monstres) | PNG, **une bande horizontale par animation** | `assets/sprites/<catégorie>/<nom>/<anim>.png` | Toutes les frames de la même taille ; le nombre de frames est déduit de la largeur. Animations : `idle`, `walk` (ou `run`), `attack`, `hurt`, `death`. Pixel art, filtre "nearest". |
| **Structure** (tours, nexus, muraille) | PNG, frame unique ou petite bande | `assets/sprites/structures/<nom>/…png` | Vue de face / légère 3/4, comme les personnages. |

Taille de référence : la lane fait 1600 × 450 px (vue : 1280 px de large au zoom initial) ; un monstre de base occupe ~32-40 px à
l'écran, un héros ~50-60 px. Les monstres de vague existants sont en frames de 100×100
(personnage centré, beaucoup de marge transparente).

---

## Packs disponibles et plan d'intégration (inventaire 2026-10-13)

Dossier : `assets/third_party/` (`has_creature_pack`, `rpg_asset_pack_2`, `s4m_ur4i`,
`stone_castle`, `pixel_defenders`). Crédits : `CREDITS.md` à la racine du projet.

### HAS Creature Pack v1.4 (Aleksandr Makarov) — à utiliser
- 55 créatures pixel art **16×16**, 7 factions (castle, dark bastion, elementals, great
  elf, necropolis, stronghold, wizards).
- **Une planche par créature** : 4 colonnes (frames) × une ligne par animation, dans
  l'ordre idle, walk, attack, hurt, death (+ spéciale). Planches 64×80 ou 64×96.
- Deux versions : `_0` (base) et `_1` (améliorée, plus équipée) → **paliers T1 / T2+**,
  et trait **Élites** = version `_1` du neutre. Icônes 16 et 32 px par créature (roue).
- **Licence** : usage libre, même commercial, modifications OK ; revente / redistribution
  du pack interdite ; **attribution obligatoire à Aleksandr Makarov** (crédits).
- **Décidé : tout le casting passe en HAS, héros compris** (cohérence de style). Les
  sprites actuels (knight / samurai / kobold, demon / blood monster) seront remplacés.
- Intégration : agrandissement ×4 environ, filtre « nearest » ; mode « planche »
  (`SheetFrames.build`, frames 16 px, une ligne par animation) — fait pour les héros
  (`HeroArchetype.sprite_sheet`).

Correspondance (intégrée — monstres envoyés ×3 × échelle du monstre, version `_1` quand
le palier du joueur dépasse le palier de déblocage ; icônes 32 px dans la roue) :

| Besoin | Créature HAS |
|---|---|
| Héros Tank | **paladin `_0`** ✅ (en jeu) |
| Héros Bruiser | **swordsman `_1`** ✅ (en jeu) |
| Héros Distance | **hunter `_0`** ✅ (en jeu ; l'archer reste pour le monstre Archer) |
| Neutres de base | **skeleton, zombie** ✅ (×3) |
| Nuée | **spider, imp** ✅ (×2.5 ; Élites = version `_1`). Demon / blood monster (ancien style) retirés des vagues, fichiers gardés |
| Brutes | **troll, cyclop** ✅ (×4) |
| Élites | **version `_1` du neutre** ✅ |
| Grunt / Archer (T1) | **goblin / archer** ✅ |
| Coureur | **wolf rider** ✅ |
| Essaim | **gremlin** ✅ (×0.7) |
| Brute (envoi) | **golem** ✅ (×1.35) |
| Sapeur | **dwarf** ✅ |
| Chaman | **shaman** ✅ |
| Kamikaze | **magma elemental** ✅ (pas de version `_1`) |
| Assassin | **vampire** ✅ |
| Saboteur | **lich** ✅ |

### RPG Asset Pack 2 (CottonCandyNapalm) — UI
- Kit d'interface pixel art : panneaux, boutons, barres de vie, bulles, glyphes manette
  A/B/X/Y, bannières « LEVEL UP! » / « K.O. », ~16 icônes d'état (poison, brûlure,
  étourdi…), cœurs.
- Usages : icônes de statut (remplacer l'emoji 💫 du stun, + slow / bouclier),
  habillage SpellBar / HUD / level up, vraies touches manette.
- Pas d'icônes de sorts. Licence : libre (commercial OK), crédit apprécié, pas de revente.

### s4m_ur4i huge assetpack — peu utile
- Pack de plateforme vue de côté (tuiles, nuages, véhicules) : ne colle pas à la vue de
  dessus. Récupérable : éclairs (Chain Lightning), nuages d'explosion / fumée
  (Kamikaze, Météore).
- **Pas de licence dans le dossier** : vérifier sur itch.io avant usage.
- Nettoyé : dossier `__MACOSX` et fichiers sources (`.afdesign`, `.eps`, `.pyxel`) retirés.

### Stone Castle Evolution (ThePixelGame) — **Nexus** ✅
- Bâtiments pixel art vue de face, frames **48×80** : Castle, Mage Tower, Tower.
- Pour chacun : bande « intacte » de 4 frames (drapeau animé) + bande « détruite »
  (château : 8 frames d'effondrement, tours : 6).
- Usage : **Nexus = Castle**. États de dégâts : frames 1-3 de l'effondrement selon les
  PV restants ; destruction en fin de partie : la bande entière. Couleur d'équipe :
  teinte du drapeau (rouge d'origine).
- Les petites tours du pack pourraient servir de tours de garde décoratives.
- Licence : commercial OK, modifications OK, crédit apprécié (non obligatoire), pas de
  redistribution des fichiers d'origine.

### Pixel Defenders project assets — **tours** ✅ (licence à vérifier)
- `towers.png` : 20 tours pixel art en vue 3/4, cases de 96×96, ombre au sol.
- Correspondance proposée :
  - Tour d'Archer → tour en bois cerclée, ou tour de pierre à meurtrière ;
  - Tour de Givre → tour-mage à toit conique teintée bleu, ou tour en treillis blanc ;
  - Tour de Brèche → tour en métal rivetée teintée violet ;
  - Mortier → **tour-canon** (ou le double canon) ;
  - tour en treillis blanc translucide = **fantôme de placement** idéal ;
  - les tours de pierre de tailles croissantes peuvent illustrer les rangs.
- Aussi : 19 **sons** (tir de tour, tour posée, monstre détruit, vague, alerte, game
  over, clics), alors que le jeu n'a encore aucun son ; un projectile ; une barre de vie.
- Pas de fichier de licence dans l'archive. Selon l'utilisateur, il vient de
  https://the-pixel-game.itch.io/ (« pay what you want », comme Stone Castle) : même
  licence que les autres packs ThePixelGame (commercial OK, crédit apprécié).

### Foozle UI « Lucifer » (Baldur / Foozle, CC0) — interface ✅ barre de sorts
- `assets/third_party/foozle_ui` : HUD façon Diablo (cadre Hotbar 198×40 à 2 sphères,
  barre de niveau, 6 cases), sphères colorées, panneaux, boutons, cadre de minimap,
  socles allié / ennemi sous les personnages, 112 icônes de compétences, fond de menu
  animé (40 images 480×270), maquettes complètes.
- **Intégré** : barre de sorts (`spell_bar.gd`, construite en code, ×3 / ×2 en écran
  partagé) — sphère gauche = vie, sphère droite = bouclier, barre du haut = XP
  (« Niv. N »), 4 sorts + ulti. Cadre **retouché** (`assets/sprites/ui/hotbar_5.png`,
  178×40) : logos de souris effacés, 5 cases au lieu de 6 (une période de 20 px retirée).
- À utiliser ensuite : panneaux et boutons (level up, améliorations, menu Échap,
  tableau des scores), cadre de minimap, fond du menu principal.

### Kenney UI Pack Pixel Adventure (CC0) — **menus** (à intégrer)
- `assets/third_party/kenney_ui_pixel_adventure` : même style que Tiny Town. Variantes
  « Thick outline » / « Thin outline ».
- `Tilesheets/Large tiles/…/tilemap_packed.png` (32 px, 13×7) : panneaux 9-slice bois /
  beige / ardoise (lignes 0-2), cadres à bordure rouge / verte / bleue (col 7-9), cercles
  et hexagones (portraits, icônes de familles), **bannières rouges** (col 4-6, lignes 3-6)
  pour les titres, grands anneaux.
- `Tilesheets/Small tiles/…/tilemap_packed.png` (16 px, 23×7) : boutons (normal /
  pressé), cases à cocher et boutons radio, barres de progression colorées, petites
  icônes (« ! », « + », croix, N / S / E / O), petits panneaux et bannières.
- Usage prévu : **thème Godot commun** (StyleBoxTexture) pour level up, améliorations +
  vote, menu Échap, tableaux des scores, sélection du héros, draft, salon, menu
  principal. Panneaux **bois** pour s'accorder avec la barre de sorts Foozle.
- **Intégré (2026-10-14)** : pièces extraites et agrandies ×3 dans
  `assets/sprites/ui/kenney/`, Theme construit en code par `MenuTheme`
  (`scripts/ui/menu_theme.gd`). **Titres** : plaque parchemin à coins en métal
  (`plate_parchment.png`, grande tuile 5,1 « Thick outline », coins 30 px) — la bannière
  rouge pliée a été écartée (pliure peu lisible) ; options comparées dans
  `docs/previews/cadres_titre_options.png`. Parchemin : bordure 15 px, marge intérieure 26 (cartes : 20-24).

### Effets visuels — ✅ intégrés (2026-10-14) via `SpriteFx`
26 planches retenues, copiées sous des noms courts : `assets/third_party/super_pixel_effects/`
(24, + `license.txt`) et `assets/third_party/codemanu_vfx/` (2). Table complète (taille
d'image, nombre d'images, cadence) dans `SpriteFx.LIBRARY` (`scripts/fx/sprite_fx.gd`).
Les packs d'origine (`assets/sprites/effects/`, ~16 000 fichiers / 115 Mo, chemins trop
longs pour git) ont été supprimés le 2026-10-14 après la copie. CodeManu : **domaine public** (itch.io,
« no credit required »), crédité quand même.

| Usage | Effet |
|---|---|
| Auto-attaque corps à corps / distance | `impact_slash` (orienté) / `impact_hit` |
| Fireball | `fireball_core` (CodeManu) en vol, `explosion` à l'impact, `smoke` en fin de course |
| Chain Lightning | `lightning_burst` sur chaque cible |
| Puits de Feu | flammes `fire_a` / `fire_b` en boucle dans la zone |
| Slow Field | éclats `frost_sparkle` dans la zone |
| Sanctuaire, Fontaine de Vie | cœurs `hearts` dans la zone |
| Champ de Stun | `lightning_strike` au lancement ; statut étourdi = `stun_stars` (remplace 💫) |
| Execute | `skull_smoke` |
| Charge / Séisme | `smoke` |
| Taunt | `alert` au-dessus du héros |
| Flash Heal, Soin de Masse | `heal` |
| Vol de Vie | `absorb` |
| Bouclier de Rétribution | `shield_electric` (CodeManu), `explosion` à la fin |
| Frappes Givrantes, Tour de Givre, Slow Field | `impact_frost`, `frost_sparkle` — au sol, sous les unités (`SpriteFx.GROUND`, calque `GroundFx` de la ligne) |
| Météore / Mortier | `explosion_big` / `explosion_shell` |
| Frénésie | `haste` ; Cri de Guerre, Colosse : `attack_up` ; Forteresse, Bastion : `defense_up` |
| Ange Gardien | `light_burst` ; Appel de la Horde : `warp` ; Ruée vers l'Or : `coins` |

**Compléments (2026-10-14)** :
- **500 Pixel Shader Cylinder Effect** de BDragon1727 (https://bdragon1727.itch.io/),
  version gratuite (`assets/third_party/shader_cylinder/`). ⚠️ **Licence FREE : usage
  non commercial ; pour un jeu commercial, contribuer (montant libre) à l'auteur** —
  pas de revente ni de redistribution du pack. Crédit apprécié (fait dans CREDITS.md) : 6 animations de 40-48 images 64×96, 1re ligne seule, numéros
  d'image (imprimés en haut à gauche de chaque image) effacés à la copie. Le pack fait
  tourner sa palette au fil de l'animation : couleurs imposées par `shaders/color_ramp`
  (palettes `SpriteFx.RAMPS` feu / glace / lumière). Usages : `ward_sphere` (Forteresse, Ange Gardien),
  `light_column` (réapparition du héros), `ray_crystal` (Rayon Ardent : couché, étiré
  sur la longueur, palette feu). `ice_burst_a/b/c` restent dans la bibliothèque mais
  ne sont plus utilisés (2026-10-14 : le givre doit rester au sol). Pack d'origine supprimé après copie (2026-10-14).
- **Icônes de statut** : RPG Asset Pack 2, planche x1, icônes 16 px (`StatusIcons`,
  `scripts/fx/status_icons.gd`) — ralenti, bouclier, silence, provoqué, attaque
  affaiblie, vulnérable, buffs de dégâts / vitesse, vol de vie. Au-dessus des héros et
  des monstres (statuts des monstres transmis par `net_status_flags`).
- **Muraille** : mur droit devant le château, briques Kenney Tiny Town (tuile 6,10,
  créneaux 6,8 aux bouts) — remplace l'arc de blocs Tiny Dungeon (peu lisible).
- **Curseur** : main pointeur brune du RPG Asset Pack 2 (planche x1, région 157,19 15×14),
  agrandie ×2 (GameSettings._apply_cursor).
- **Socles** : Foozle `Character underlay` (bleu = équipe 1, rouge = équipe 2 et monstres).
- **Barre de sorts** : icônes de touches Kenney Input Prompts dans le coin des cases.

#### Inventaire initial des deux packs
Planches de comparaison : `docs/previews/effets_gigapack.png`,
`docs/previews/effets_vfx_free_pack.png`.
- **Super Pixel Effects Gigapack (Free Version) v3.0.0** — Will Tice / unTied Games
  (`assets/sprites/effects/Super Pixel Effects Gigapack…`). Licence : usage commercial
  OK dans un jeu, **attribution demandée**, pas de redistribution hors du jeu, interdit
  comme données d'entraînement d'IA. 102 animations gratuites, chacune en `large` et
  `small` (32 à 192 px), **15 images/s**, en images séparées ET en planche. 11 857
  fichiers / 16 Mo ; certains chemins dépassent 260 caractères (git refuse de les
  ajouter) → ne garder que les planches retenues, copiées sous des noms courts.
  Pixels « fins » (1 px réel) face à nos sprites ×3 : afficher les variantes `small`
  agrandies ×2 pour rapprocher la densité.
- **VFX Free Pack** (`assets/sprites/effects/VFX Free Pack`) — **aucun fichier de
  licence, auteur inconnu : source à retrouver avant usage**. 22 effets à 30 / 60
  images/s, images de 70 à 557 px, 4 234 fichiers / 99 Mo (dont GIF, doublons 60 fps).
  Style plus « haute résolution ». Intéressants : DitheredFire (feu au sol en bande),
  FastPixelFire (boule de feu), ElectricShield (bouclier), EldenRing (anneau de feu),
  Anima (flammes bleues).

### Polices des menus — Pixelify Sans + Jersey 10 (OFL 1.1, Google Fonts) ✅
- La police Foozle (`PixelRpgFont`) n'a **aucun accent** (é, è, à, ç…) : écartée.
- **Textes** : `assets/fonts/PixelifySans.ttf` (graisse variable, utilisée en 400) +
  `OFL_PixelifySans.txt`. Thème par défaut des menus.
- **Titres et noms** (bannières, héros, familles, sorts) : `assets/fonts/Jersey10.ttf` +
  `OFL_Jersey10.txt`, sans lissage (`MenuTheme.title_font()`). Pixelify en gras rendait
  B / G et e / o ambigus (comparatif fait avec Press Start 2P, Silkscreen, VT323,
  Jacquard 12). Jersey est petite : ~1,3× la taille d'un texte Pixelify.
- Le HUD en jeu garde la police par défaut. Glyphes absents : ← → (repli système).

### Kenney Input Prompts 1.5 (CC0) — touches à l'écran (à intégrer)
- `assets/third_party/kenney_input_prompts` : gardés **Keyboard & Mouse** et **Xbox
  Series** seulement (autres plateformes supprimées), chacun en `Default` (PNG),
  `Double` (PNG ×2), `Vector` (SVG), `Fonts`.
- Usage prévu : touches de la barre de sorts (1-4 / R, A / B / X / Y / R1), rappels
  (« Espace : vue adverse », « Tab : envois », « U : améliorations »), menus.

Retirés (2026-10-14) : Kenney UI Pack **RPG Expansion** (style lisse, pas pixel art) et
un doublon de Tiny Dungeon.

### Kenney Tiny Town + Tiny Dungeon (CC0) — décor ✅
- `assets/third_party/kenney_tiny_town` / `kenney_tiny_dungeon` : tuiles 16×16 (même grain
  que les créatures HAS), planches `Tilemap/tilemap_packed.png` 12×11 tuiles.
- **Intégré** (`scripts/game/lane_decor.gd`, ×3) : herbe (avec fleurs), chemin de terre du
  portail au château, pavés autour du château, buissons / champignons / petits arbres,
  rangée de grands arbres au-dessus et en dessous de chaque ligne. Tirage déterministe
  par équipe.
- Tiny Dungeon (murs, portes, coffres, tonneaux, torches…) : non utilisé pour l'instant.

### Portail d'apparition — ✅ en code
`scripts/game/spawn_portal.gd` + `shaders/spawn_portal.gdshader` : ovale de pierre et
vortex violet, calculés en pixel art (grille 20×32 agrandie ×3) ; s'illumine à chaque
monstre qui sort ; les monstres apparaissent en fondu. À remplacer par un sprite animé
si on en trouve un.

### Kenney Tower Defense Kit (CC0) — non retenu, retiré du projet
- Modèles **3D** (GLB / FBX / OBJ), style low-poly cartoon : il faudrait les
  pré-rendre en 2D, et le style jure avec le pixel art. Contient des murs, mais 3D.

### Crédits à prévoir (écran / fichier de crédits)
- **Obligatoire** : Aleksandr Makarov (HAS Creature Pack).
- Appréciés : ThePixelGame (Stone Castle, Pixel Defenders), CottonCandyNapalm (RPG Asset
  Pack 2), s4m_ur4i si utilisé. (Tiny RPG, Knight, Samurai, Kobold : plus utilisés en
  jeu depuis le passage au HAS.)

### Toujours à trouver
**Segment de muraille** (§5), portraits de héros et icônes de familles (§6). Le Nexus (§4) et les tours (§5) sont couverts par Stone Castle et
Pixel Defenders.

---

## 1. Icônes de sorts — ✅ 34 / 34 (22 ajoutées le 2026-10-14)

Affichées dans la SpellBar et sur les cartes de l'écran de level up
(`SpellLibrary.get_icon`).

### DPS — ✅ complet
| Sort | id | Statut |
|---|---|---|
| Fireball | `dps_fireball` | ✅ |
| Chain Lightning | `dps_chain_lightning` | ✅ |
| Puit de Feu | `dps_fire_pit` | ✅ |
| Execute | `dps_execute` | ✅ |

### Tank — ✅ complet
| Sort | id | Statut |
|---|---|---|
| Iron Skin | `tank_iron_skin` | ✅ |
| Champ de Stun | `tank_stun_field` | ✅ |
| Charge | `tank_charge` | ✅ |
| Taunt | `tank_taunt` | ✅ |

### Heal — ✅ complet
| Sort | id | Statut |
|---|---|---|
| Flash Heal | `heal_flash_heal` | ✅ |
| Sanctuary | `heal_sanctuary` | ✅ |
| Vol de Vie | `heal_life_drain` | ✅ |
| Bouclier de Rétribution | `heal_retribution_shield` | ✅ |

### Assist — ✅ complet
| Sort | id | Type | Idée visuelle |
|---|---|---|---|
| Slow Field | `assist_slow_field` | Actif, zone | ✅ |
| Gold Rush | `assist_gold_rush` | Passif d'équipe | ✅ |
| Frappes Givrantes | `assist_frost_strikes` | Passif d'équipe | ✅ |

### Fortify — ✅ complet
| Sort | id | Type | Idée visuelle |
|---|---|---|---|
| Tour d'Archer | `fortify_archer_tower` | Actif, tour | ✅ |
| Tour de Givre | `fortify_frost_tower` | Actif, tour | ✅ |
| Tour de Brèche | `fortify_breach_tower` | Actif, tour | ✅ |
| Maître Bâtisseur | `fortify_master_builder` | Passif | ✅ |

### Ultis — ✅ complet (liseré doré pour les distinguer des sorts normaux)

| Ulti | id | Famille | Idée visuelle |
|---|---|---|---|
| Météore | `ulti_meteor_strike` | DPS | ✅ |
| Frénésie | `ulti_frenzy` | DPS | ✅ |
| Rayon Ardent | `ulti_burning_ray` | DPS | ✅ |
| Séisme | `ulti_earthquake` | Tank | ✅ |
| Forteresse | `ulti_fortress` | Tank | ✅ |
| Colosse | `ulti_colossus` | Tank | ✅ |
| Soin de Masse | `ulti_mass_heal` | Heal | ✅ |
| Ange Gardien | `ulti_guardian_angel` | Heal | ✅ |
| Fontaine de Vie | `ulti_fountain_of_life` | Heal | ✅ |
| Cri de Guerre | `ulti_war_cry` | Assist | ✅ |
| Appel de la Horde | `ulti_horde_call` | Assist | ✅ |
| Ruée vers l'Or | `ulti_gold_fever` | Assist | ✅ |
| Muraille | `ulti_wall` | Fortify | ✅ |
| Bastion | `ulti_bastion` | Fortify | ✅ |
| Mortier | `ulti_mortar` | Fortify | ✅ |

---

## 2. Monstres de vague (neutres) — ✅ (HAS Creature Pack)

Apparence tirée selon l'amélioration reçue (`WaveUpgrades.NEUTRAL_LOOKS`, scène
`enemy_has.tscn`) :

| Vague | Créatures | Échelle | Statut |
|---|---|---|---|
| Base (T1) | skeleton, zombie | ×3 | ✅ |
| **Nuée** (T2) | spider, imp | ×2.5 | ✅ |
| **Brutes** (T2) | troll, cyclop | ×4 | ✅ |
| **Siège** (T3) | treant, diamond elemental | celle du type T2 | ✅ (2026-10-14) |
| **Élites** (T3) | devil `_1`, ice elemental | celle du type T2 | ✅ |

T3 : 2 créatures par trait, les mêmes quel que soit le type T2 (`WaveUpgrades.T3_LOOKS`) —
la créature dit le trait, la taille dit le type (Nuée ×2.5, Brutes ×4). Avant : Siège =
teinte ocre, Élites = version `_1` des créatures T2. Candidats comparés :
`docs/previews/candidats_t3_siege_elites.png`.

Anciens sprites (demon, blood monster, `assets/sprites/enemies/`) : plus utilisés,
gardés tant que le style n'est pas définitivement choisi.

---

## 3. Monstres envoyables (roster) — ✅ (HAS Creature Pack)

Planches HAS avec les 5 animations (`unit_visual.gd`, mode `has_sheet`) : idle, marche,
attaque, blessure, **mort animée**. ×3 × l'échelle du monstre ; version `_1` quand le
palier du joueur dépasse le palier de déblocage. Correspondance : tableau du
§ « Packs disponibles » (goblin, archer, wolf rider, gremlin, golem, dwarf, shaman,
magma elemental, vampire, lich). Icônes 32 px dans la roue d'envoi.

---

## 4. Nexus (base) — ✅ Stone Castle (intégré le 2026-10-14)

`scripts/base/base.gd` construit le château en code (`scenes/base/base.tscn` ne garde que
la zone d'arrivée, 110×110) :

| Élément | Intégration |
|---|---|
| Nexus intact | bande « Castle » (4 images 48×80, drapeau qui flotte), ×2.5 |
| États de dégâts | PV ≤ 66 % : image 1 de l'effondrement ; ≤ 33 % : image 2 ; flash rouge à chaque PV perdu |
| Destruction | bande « Castle Destroyed » jouée en entier (7 images 64×80), reste effondré |
| Couleur d'équipe | drapeau recoloré par shader (`shaders/team_flag.gdshader`) avec `TeamState.TEAM_COLORS` (bleu / rouge, comme les pseudos) |

---

## 5. Tours et structures Fortify — ✅ tours (Pixel Defenders), ❌ muraille

Tours : `Tower.SPRITES` (planche `pixel_defenders/towers.png`, cases 96×96, ×1 ; le
fantôme de placement montre la tour en translucide, rouge si interdit).

| Structure | id du sort | Sprite |
|---|---|---|
| Tour d'Archer | `fortify_archer_tower` | ✅ tour en bois (col 0, ligne 1) |
| Tour de Givre | `fortify_frost_tower` | ✅ tour-mage à toit conique, teinte bleue (col 2, ligne 3) |
| Tour de Brèche | `fortify_breach_tower` | ✅ tour en métal riveté, teinte violette (col 0, ligne 2) |
| Mortier | `ulti_mortar` | ✅ tour-canon ×1.5 (col 3, ligne 3) |
| Muraille | `ulti_wall` | ❌ **segment de mur répétable** (posé en arc autour du nexus : ~18 segments) — dessin en code en attendant |

Bastion : halo doré au pied des tours ; durée de vie : arc au sol qui se vide.

---

## 6. Bonus (non bloquant)

| Élément | Statut |
|---|---|
| Héros Distance : animations `hurt` et `death` | ✅ (passage au HAS hunter) |
| Héros Bruiser : animation `death` | ✅ (passage au HAS swordsman) |
| Portraits de héros (champ `icon` de l'archétype, écran de sélection / SpellBar) | ❌ |
| Icônes de familles (draft, pastilles du HUD — aujourd'hui des carrés de couleur) | ❌ ×5 |
| Effets : boule de feu, impacts, ondes (aujourd'hui dessinés en code) | ❌ (optionnel) |

---

## Récapitulatif

| Catégorie | État |
|---|---|
| Icônes de sorts | ✅ 34 / 34 |
| Héros, neutres, monstres envoyables | ✅ HAS (Siège : teinte provisoire) |
| Nexus | ✅ Stone Castle |
| Tours / structures | ✅ tours Pixel Defenders ; **segment de muraille à trouver** |
| Bonus | portraits de héros, icônes de familles, FX |
