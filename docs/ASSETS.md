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
| Élites | **version `_1` du neutre** ✅ (Nuée : teinte violette) |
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

### Kenney Tower Defense Kit (CC0) — non retenu, retiré du projet
- Modèles **3D** (GLB / FBX / OBJ), style low-poly cartoon : il faudrait les
  pré-rendre en 2D, et le style jure avec le pixel art. Contient des murs, mais 3D.

### Crédits à prévoir (écran / fichier de crédits)
- **Obligatoire** : Aleksandr Makarov (HAS Creature Pack).
- Appréciés : ThePixelGame (Stone Castle, Pixel Defenders), CottonCandyNapalm (RPG Asset
  Pack 2), s4m_ur4i si utilisé ; plus les packs déjà en jeu (Tiny RPG, Knight, Samurai,
  Kobold) tant qu'ils ne sont pas remplacés.

### Toujours à trouver
22 icônes de sorts (§1), **segment de muraille** (§5), portraits de héros et icônes de
familles (§6). Le Nexus (§4) et les tours (§5) sont couverts par Stone Castle et
Pixel Defenders.

---

## 1. Icônes de sorts — 22 manquantes sur 34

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

### Assist — ❌ 3 manquantes
| Sort | id | Type | Idée visuelle |
|---|---|---|---|
| Slow Field | `assist_slow_field` | Actif, zone | Cercle au sol bleu, flèches ralenties / sablier |
| Gold Rush | `assist_gold_rush` | Passif d'équipe | Pièces d'or qui jaillissent, flèche montante |
| Frappes Givrantes | `assist_frost_strikes` | Passif d'équipe | Épée / poing entouré de givre, flocon |

### Fortify — ❌ 4 manquantes
| Sort | id | Type | Idée visuelle |
|---|---|---|---|
| Tour d'Archer | `fortify_archer_tower` | Actif, tour | Tour en bois avec un arc |
| Tour de Givre | `fortify_frost_tower` | Actif, tour | Tour de cristal bleu, flocon |
| Tour de Brèche | `fortify_breach_tower` | Actif, tour | Tour violette, armure fissurée / cible |
| Maître Bâtisseur | `fortify_master_builder` | Passif | Marteau + truelle, brique |

### Ultis — ❌ 15 manquantes
Suggestion : un cadre doré ou un fond plus riche pour distinguer les ultis des sorts normaux.

| Ulti | id | Famille | Idée visuelle |
|---|---|---|---|
| Météore | `ulti_meteor_strike` | DPS | Météore enflammé qui tombe |
| Frénésie | `ulti_frenzy` | DPS | Lames croisées rouges, traits de vitesse |
| Rayon Ardent | `ulti_burning_ray` | DPS | Faisceau orange horizontal |
| Séisme | `ulti_earthquake` | Tank | Sol fissuré, poing qui frappe |
| Forteresse | `ulti_fortress` | Tank | Bouclier massif + aimant / flèche vers soi |
| Colosse | `ulti_colossus` | Tank | Silhouette géante, flèches d'agrandissement |
| Soin de Masse | `ulti_mass_heal` | Heal | Plusieurs croix vertes / cœurs |
| Ange Gardien | `ulti_guardian_angel` | Heal | Ailes d'ange, auréole |
| Fontaine de Vie | `ulti_fountain_of_life` | Heal | Fontaine / source verte |
| Cri de Guerre | `ulti_war_cry` | Assist | Cor de guerre, ondes sonores |
| Appel de la Horde | `ulti_horde_call` | Assist | Crâne / bannière rouge, silhouettes de monstres |
| Ruée vers l'Or | `ulti_gold_fever` | Assist | Sac d'or débordant, ×2 |
| Muraille | `ulti_wall` | Fortify | Rempart de pierre en arc |
| Bastion | `ulti_bastion` | Fortify | Tour avec contour doré / éclair |
| Mortier | `ulti_mortar` | Fortify | Canon de mortier, obus en cloche |

---

## 2. Monstres de vague (neutres)

Animations requises : `idle`, `walk`, `attack`, `hurt`, `death`.

| Monstre | Rôle | Statut |
|---|---|---|
| Demon | Neutre de base (T1) | ✅ `assets/sprites/enemies/demon/` |
| Blood Monster | Neutre de base (T1) | ✅ `assets/sprites/enemies/blood_monster/` |
| **Nuée** (T2) | Beaucoup de petits monstres rapides | ❌ — placeholder : neutre de base teinté vert, ×0.75 |
| **Brutes** (T2) | Peu de gros monstres lents et costauds | ❌ — placeholder : neutre de base teinté rouge, ×1.45 |

Traits T3 (s'ajoutent au type T2 → 4 combinaisons). Plutôt qu'un sprite complet par
combinaison, prévoir un **élément visuel ajouté** (accessoire / aura) :

| Trait | Idée | Statut |
|---|---|---|
| **Siège** | Bélier, casque à pointe, outil de démolition | ❌ — placeholder : teinte ocre |
| **Élites** | Armure / couronne, aura violette | ❌ — placeholder : teinte violette |

---

## 3. Monstres envoyables (roster) — ❌ 10 sprites

Aujourd'hui tous utilisent `creature-sheet.png` / `creature-sheet (1).png` (bande de
marche 4 frames de 24×24, sans attaque ni mort), teintés et redimensionnés par monstre.
Animations requises : `idle`, `walk`, `attack`, `hurt`, `death`.

⚠️ Côté code : les unités envoyées n'ont qu'une animation de marche
(`scripts/units/unit_visual.gd`). Il faudra les passer sur le système multi-animations
des neutres (`enemy_animated.gd`) quand les sprites arriveront.

| Monstre | Palier | Silhouette / rôle à faire passer | Taille relative |
|---|---|---|---|
| Grunt | T1 | Soldat de base, mêlée | 1 |
| Archer | T1 | Arc, frêle | 1 |
| Coureur | T2 | Fin, penché en avant, rapide | 0.85 |
| Essaim | T2 | Toute petite créature (5 par envoi) | 0.6 |
| Brute | T2 | Massif, lent | 1.4 |
| Sapeur | T2 | Porte une pioche / une charge, cible les tours | 1.1 |
| Chaman | T2 | Bâton, masque, aura de soin verte | 1 |
| Kamikaze | T3 | Porte un baril / une bombe | 0.9 |
| Assassin | T3 | Capuche, dagues | 1 |
| Saboteur | T3 | Silhouette sombre, artefact qui bloque la magie | 1.15 |

---

## 4. Nexus (base) — ❌

Aujourd'hui : un rectangle de couleur (`scenes/base/base.tscn`, nœud `Visual`).

| Élément | Détail |
|---|---|
| Nexus intact | Bâtiment / cristal défendu, à droite de la lane (~80×120 px à l'écran) |
| États de dégâts | Idéalement 2-3 variantes selon les PV restants (fissures, fumée) |
| Destruction | Frame ou petite animation d'effondrement (fin de partie) |
| Couleur d'équipe | Une variante par équipe, ou une partie colorable (teinte en jeu) |

---

## 5. Tours et structures Fortify — ❌

Aujourd'hui : formes dessinées en code (`scripts/towers/tower.gd`, `wall.gd`).

| Structure | id du sort | Détail |
|---|---|---|
| Tour d'Archer | `fortify_archer_tower` | Tour en bois ; + projectile flèche (optionnel) |
| Tour de Givre | `fortify_frost_tower` | Tour de glace / cristal ; + effet d'impulsion (optionnel) |
| Tour de Brèche | `fortify_breach_tower` | Tour violette / runique ; aura au sol (optionnel) |
| Mortier | `ulti_mortar` | Tour **géante** (~1.8× une tour normale) avec un canon ; + obus (optionnel) |
| Muraille | `ulti_wall` | **Segment de mur répétable** (posé en arc autour du nexus : ~18 segments) |

Une frame par structure suffit au début ; une petite animation d'attaque est un bonus.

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

| Catégorie | Manquants |
|---|---|
| Icônes de sorts | 22 (3 Assist, 4 Fortify, 15 ultis) |
| Neutres améliorés | 2 sprites (Nuée, Brutes) + 2 éléments de trait (Siège, Élites) |
| Monstres envoyables | 10 sprites animés |
| Nexus | 1 bâtiment (+ états de dégâts) |
| Tours / structures | 4 tours + 1 segment de muraille |
| Bonus | animations de héros, portraits, icônes de familles, FX |
