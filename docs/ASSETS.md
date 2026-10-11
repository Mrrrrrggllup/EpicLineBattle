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

Taille de référence : la lane fait 1280 × 360 px ; un monstre de base occupe ~32-40 px à
l'écran, un héros ~50-60 px. Les monstres de vague existants sont en frames de 100×100
(personnage centré, beaucoup de marge transparente).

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
| Héros Distance (kobold) : animations `hurt` et `death` | ❌ (le pack ne les fournit pas) |
| Héros Bruiser (samurai) : animation `death` | ❌ |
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
