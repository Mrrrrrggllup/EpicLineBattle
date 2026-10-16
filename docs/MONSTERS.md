# Monsters — Source de vérité

⚠️ Source de vérité pour les monstres (vagues neutres, améliorations d'équipe,
roster envoyable). Même workflow que `SPELLBOOK.md` : on édite ici, puis on
demande une resynchronisation du code / des ressources.

(Création : 2026-10, phase de conception — valeurs de départ **à valider en jeu**.)

---

## 1. Principes

- **Une vague neutre non améliorée ne suffit jamais à gagner.** Elle maintient une
  pression de fond ; pour faire mal avec les vagues, une équipe doit **payer**
  l'amélioration.
- **Anti-snowball** : la force des vagues suit le **niveau moyen de l'équipe qui
  les reçoit**, pas le numéro de vague. Une équipe en retard d'XP affronte des vagues
  plus faibles (rattrapage naturel).
- **Les récompenses ne dépendent pas du niveau**, seulement du tier : l'équipe en
  avance tue des monstres plus forts pour le même gain. (Le coût d'XP par niveau,
  `BASE_XP × level^1.5`, freine déjà le leader.)
- **L'amélioration est offensive** : elle renforce les vagues qui arrivent chez
  l'**équipe adverse**, jamais les siennes.
  **Exceptions** (`GameManager.wave_upgrade_source`, décidé le 2026-10-14) :
  - sans adversaire (solo / bac à sable, coop) : elle renforce les vagues de **sa
    propre ligne**, pour pouvoir l'essayer ;
  - **survie** : c'est **l'ordinateur** qui choisit les améliorations des vagues du
    joueur (§7) ; le joueur n'achète rien.
- **Ce qui arrive doit être visible** : les adversaires voient le tier et le type
  des vagues qui leur arrivent (HUD), pour pouvoir s'adapter.

---

## 1b. Courbe de difficulté — principe d'équilibrage

Objectif : **le joueur meurt s'il se fait déborder**, pas parce qu'un petit groupe de
monstres est fort. Avec le focus (le héros tue les monstres un par un), les dégâts subis
sur un groupe de `n` monstres valent environ :

```
dégâts ≈ dégâts_monstre × (PV_monstre / DPS_héros) × n(n+1)/2 × (1 − armure)
```

Le terme `n(n+1)/2` croît **au carré du nombre** de monstres → on garde des monstres
**individuellement faibles** (peu de dégâts) : quelques-uns sont anodins, une masse est
mortelle. La pression vient du **nombre** (vagues qui grossissent, envois adverses,
améliorations Nuée), pas de la force unitaire.

Repères (Bruiser niv. 1 : 50 PV, 6 DPS, 10% armure) :
- Vague 1 (3 neutres 16 PV / 1.2 dégât) : ~10-17 PV perdus (20-35%).
- Vague 10 (8 neutres +30% via le niveau) contre un héros niv. ~6 : débordé à
  l'auto-attaque seule → il faut ses sorts de zone / tours.

Rééquilibrage 2026-10 (retour de test : "trop violent dès le niveau 1") : dégâts de tous
les monstres divisés par ~2, PV un peu baissés.

---

## 2. Vagues neutres — scaling

Chaque lane a ses propres vagues neutres (`WaveSpawner`), qui attaquent la base de
son propriétaire.

| Paramètre | Formule | Notes |
|---|---|---|
| Niveau de référence | `L = niveau moyen des héros de l'équipe qui DÉFEND` | arrondi à l'inférieur |
| PV d'un monstre | `base_health × (1 + 0.06 × (L − 1)) × mult_tier_type` | |
| Dégâts d'un monstre | `base_damage × (1 + 0.06 × (L − 1)) × mult_tier_type` | |
| Nombre par vague | `min(3 + floor(vague / 2), 12) × mult_nombre_type` | plafond sur le nombre **de base** (Nuée : jusqu'à 30), min 1 |
| Vitesse | `base_speed × mult_vitesse_type` | plus de +5/vague |
| Or / XP par kill | `base_reward × mult_récompense_type` | **indépendant de L** |
| Qui reçoit l'XP | chaque héros **vivant** de l'équipe à moins de **500 px** du monstre qui meurt (XP complète pour chacun) | façon Hero Line Wars : se cacher au loin ou être mort ne rapporte rien (`enemy.XP_SHARE_RADIUS`) |
| Qui reçoit l'or | le tueur ; sinon réparti dans l'équipe | |

Monstre neutre de base (T1) :

| Stat | Valeur | (actuel) |
|---|---|---|
| `base_health` | 16 | 10 — trop fragile. (25 en 21.1, 20 en 21.4b : trop dur au niveau 1, cf. §1b) |

Implémenté (Phase 21.1) : constantes en tête de `scripts/wave_spawner/wave_spawner.gd`,
appliquées par `_configure_enemy()` avant `add_child`.
| `base_damage` | 1.2 | 3 (4 en 21.1, 2.5 en 21.4b : trop fort au niveau 1, cf. §1b) |
| `attack_cooldown` | 1.0 s | 1.0 s |
| `base_speed` | 100 | 80 + 5/vague (valeur par défaut de `BaseUnit`) |
| `base_gold` | 5 | 5 |
| `base_xp` | 10 | 10 |

---

## 3. Améliorations des vagues (achat d'équipe)

3 tiers. **T1** = vague de base. En **T2** et **T3**, l'équipe choisit **une** option
parmi deux — **choix définitif**. Le T3 ajoute un **trait** aux monstres du type
choisi en T2 (ex. Nuée + Siège = nuée qui cible les tours) → 4 combinaisons finales.

Repère de puissance : ~×2 de "PV totaux de la vague" par tier.

Coûts **par joueur** de l'équipe (2026-10-15) : le prix total suit la taille de l'équipe
(×2 en 2v2…), payé sur la cagnotte (§4). Une amélioration de vagues touche toute la
ligne adverse : elle reste toujours plus chère, par joueur, que le palier de monstres
personnel (§5).

### T2 — Nature des monstres — coût **800** or **par joueur** (600 pour l'équipe avant le 2026-10-15, 300 avant le test n°1)

| Option | Nombre | PV | Dégâts | Vitesse | Récompense / kill | Contre |
|---|---|---|---|---|---|---|
| **Nuée** | ×2.5 | ×0.8 | ×0.8 | ×1.3 | ×0.8 | héros mono-cible |
| **Brutes** | ×0.5 | ×4 | ×2 | ×0.8 | ×4 | héros à dégâts de zone |

### T3 — Trait — coût **3200** or **par joueur** (1800 pour l'équipe avant le 2026-10-15, 900 avant le test n°1)

S'ajoute au type T2. Multiplicateurs supplémentaires sur PV et dégâts : ×1.6.

| Option | Effet | Contre |
|---|---|---|
| **Siège** | Ciblent les **tours en priorité** (avant le héros), dégâts ×3 contre les tours | joueurs Fortify |
| **Élites** | Bouclier = 30% PV max à l'apparition, slow / stun subis réduits de 50% | contrôle (Tank, Givre, Slow Field) |

Récompense / kill en T3 : ×1.5 (par-dessus le multiplicateur T2).

Implémenté (Phase 21.3) : multiplicateurs, constantes des traits et visuels provisoires
dans `scripts/core/wave_upgrades.gd` ; application dans `WaveSpawner._configure_enemy()` /
`_apply_post_spawn_traits()` à partir de `GameManager.opponent_team_of(lane).wave_choices`.
Visuels (HAS Creature Pack, docs/ASSETS.md §2) : une apparence par type T2 et par
trait T3, à la taille du type T2 (`WaveUpgrades.NEUTRAL_LOOKS` / `T3_LOOKS`) ; Élites gardent la
teinte dorée tant que leur bouclier tient.

---

## 4. Achat : cagnotte commune + vote

### Cagnotte
- Le HUD affiche l'**or de l'équipe** (somme) à côté de l'or perso.
- L'achat n'est possible que si `or_équipe ≥ coût`.
- **Répartition équitable plafonnée** du coût :
  ```
  reste = coût ; joueurs triés par or croissant
  pour chaque joueur (n = joueurs restants) :
      part = reste / n
      s'il a moins que part → il donne tout son or
      sinon                → il donne part
      reste -= don
  ```
  Arrondis : les pièces restantes sont prises aux joueurs les plus riches.

### Vote
- Un joueur **propose** (son vote compte comme "oui").
- Notification chez les coéquipiers : *"Joueur N a voté pour l'amélioration
  <option> — Valider / Refuser"*, avec une **barre de délai qui se vide** en bas
  (15 s).
- Pas de réponse en 15 s = **refus**.
- Seuil : **majorité stricte** `floor(n / 2) + 1` → 1/1, **2/2**, 2/3, **3/4**.
- Quand tout le monde a répondu (ou délai écoulé) : notification pour toute
  l'équipe *"Amélioration validée"* / *"Amélioration refusée"*.
- **L'or est revérifié à la validation** : si l'équipe n'a plus assez →
  *"Amélioration refusée : or insuffisant"*.
- En 1v1 (équipe d'un joueur) : achat immédiat, pas de vote.

### Contrôles (implémenté Phase 21.2)
- Panneau d'achat : **U** (clavier/souris) / **Select** (manette ; croix ←/→ choisir,
  A acheter, B fermer). Rappel permanent en haut à gauche : vagues reçues / envoyées.
- Vote : boutons Valider / Refuser, ou **O / N** au clavier, **croix ← / →** à la manette.
- Code : données `scripts/core/wave_upgrades.gd`, logique `TeamState`
  (`propose_upgrade`, `cast_vote`, `_charge_team`), UI `scripts/ui/wave_upgrade_ui.gd`.

---

## 5. Roster envoyable (par joueur)

### Décisions (2026-10)
- **Envoyer = investir** : chaque envoi coûte de l'or et augmente l'income du joueur
  (+`coût de base / 10` par tick de 20 s, cf. §6). Cœur de l'économie.
- **Paliers globaux, par joueur = arbre de technologie** : chaque palier **débloque de
  nouveaux monstres** ET améliore **tous** les monstres du joueur. Au départ (T1) :
  seulement Grunt et Archer. Arbitrage central : envoyer un maximum de Grunts/Archers
  (pression + income) **ou** économiser pour débloquer le palier suivant.
- **Début de partie = surtout les neutres** : les envois coûtent cher par rapport aux
  revenus du début (~80-90 or/min → ~3 Grunts/min).
- **Stock limité par monstre** (anti-flood, façon Hero Line Wars) : un stock max qui se
  reconstitue d'**une unité** toutes les X secondes (pas d'autre cooldown).
- **Roue radiale à pages** : 1 page = un groupe de monstres, on change de page ;
  ajouter des monstres = ajouter des pages.

### Monstres (stats T1, valeurs de départ à régler en jeu)

Rééquilibrages 2026-10 (retours de test) : envois trop bon marché (coûts ×2.5 à ×3),
puis monstres trop violents dès le niveau 1 (dégâts ÷2, cf. §1b). Grunt / Archer =
**à peine plus forts que les neutres** (16 PV, 1.2 dégât).

Déplacement (2026-10-16, retour de test) : les monstres envoyés **se traversent entre
eux**, comme les neutres (avant, ils se bloquaient et faisaient la queue sur le chemin
jusqu'au Nexus) ; ils apparaissent étalés en hauteur (±50 px) et avancent en groupe. La
Muraille les bloque toujours.

| Monstre | Palier | Coût | Stock | +1 toutes les | PV | Dégâts | Vitesse | Portée | Spécial |
|---|---|---|---|---|---|---|---|---|---|
| **Grunt** | T1 | 25 | 12 | 2 s | 24 | 1.8 | 90 | 20 | Mêlée de base |
| **Archer** | T1 | 30 | 8 | 3 s | 18 | 1.5 | 90 | 150 | Distance |
| **Coureur** | T2 | 60 | 8 | 4 s | 15 | 1.5 | 180 | 20 | Ignore le héros, fonce vers la base |
| **Essaim** | T2 | 70 | 4 | 6 s | 8 ×5 | 1 | 130 | 20 | Un envoi = 5 petits monstres |
| **Sapeur** | T2 | 80 | 4 | 8 s | 35 | 3 | 80 | 20 | Siège : cible les tours en priorité, dégâts ×3 contre elles |
| **Brute** | T2 | 100 | 4 | 8 s | 100 | 3 | 60 | 25 | Encaisse |
| **Chaman** | T2 | 120 | 3 | 12 s | 30 | 1 | 80 | 120 | Soigne **un** monstre allié (le plus blessé, jamais un autre Chaman) : 10 PV toutes les 1.5 s, rayon 120 ; non cumulable (voir ci-dessous) |
| **Kamikaze** | T3 | 75 | 5 | 6 s | 20 | — | 140 | 20 | Explose au contact du héros ou d'une tour : 30 dégâts, rayon 60, meurt |
| **Assassin** | T3 | 180 | 2 | 20 s | 40 | 8 | 120 | 20 | Ignore les tours, aggro large (400) sur le héros |
| **Saboteur** | T3 | 300 | 1 | 30 s | 50 | 2 | 90 | 20 | Voir ci-dessous |

Implémentés : les 10 (Grunt, Archer, Coureur, Brute, Essaim en 21.4 ; Sapeur, Chaman,
Kamikaze, Assassin, Saboteur en 21.5) — données dans `scripts/core/monster_roster.gd`,
comportements dans `unit.gd` / `BaseUnit`. Roue : page 1 = Grunt → Brute, page 2 =
Sapeur → Saboteur.

Roue (souris) : **Tab** ouvre / ferme ; clic gauche sur un segment = 1 envoi, clic droit
= max, la roue reste ouverte ; **molette** ou **flèches** sous la roue = page ; clic hors
de la roue ou Échap = fermer. Manette : LT maintenu, L1 / R1 = page.

**Chaman** (refait après le test n°1 : 3 Chamans rendaient un pack immortel, leurs
auras de zone se cumulant et se soignant entre elles) : soin **mono-cible** du monstre
allié le plus blessé à portée, envoyé par la même équipe, **jamais un autre Chaman**.
Une cible soignée est « verrouillée » 1.5 s : aucun autre Chaman ne peut la soigner
pendant ce temps. Le soin suit le multiplicateur de palier (comme les PV / dégâts).

**Saboteur** : à son **premier coup sur le héros**, bloque un sort actif au hasard parmi
les slots 1-4 (jamais l'ulti ni un passif) pendant **4 s**. **Non cumulable** : tant
qu'un sort du héros est bloqué, aucun autre Saboteur ne bloque. Contre-jeu : le tuer
avant qu'il n'arrive au contact.

### Paliers globaux (par joueur)

Les stats et coûts du tableau des monstres sont ceux **au palier de déblocage** du
monstre ; les multiplicateurs ci-dessous sont **relatifs** à ce palier (une Brute,
débloquée en T2, a 100 PV en T2 et 100 × 3.2/1.8 ≈ 178 PV en T3). Implémenté par
`MonsterRoster._relative_mult()`.

| Palier | Coût de déblocage | Monstres débloqués | PV / dégâts | Coût d'envoi |
|---|---|---|---|---|
| T1 | — (départ) | Grunt, Archer | ×1 | ×1 |
| T2 | **700** or (900 avant le 2026-10-15, 500 avant le test n°1) | + Coureur, Essaim, Sapeur, Brute, Chaman | ×1.8 | ×1.6 (income : non, cf. §6) |
| T3 | **3000** or (1500 avant le test n°1) | + Kamikaze, Assassin, Saboteur | ×3.2 | ×2.5 (income : non, cf. §6) |

Achat : panneau **U / Select** (section "Vos monstres"), avec son or personnel.
Les monstres verrouillés apparaissent grisés dans la roue avec leur palier requis.

Le stock et la recharge ne changent pas avec le palier. Le paiement est personnel (pas
de cagnotte) : c'est l'arbre **du joueur**.

- **Stock et palier** (décidé) : le stock est un simple compteur, le palier s'applique
  au moment de l'envoi → les monstres en stock partent directement au nouveau palier.

### Idées d'équilibrage futur
- Bonus spécifiques par monstre aux paliers supérieurs (ex. Chaman T3 qui soigne en
  zone plus large, Essaim T3 à 7 monstres…) si le ×1.8 / ×3.2 générique ne suffit pas.
- **Palier infini après T3** (à décider après les tests multi) : achats répétables qui
  n'augmentent que les stats, coût croissant. Utile si les joueurs atteignent T3 avec
  de l'or qui s'accumule sans usage. Garde-fous si on le fait : petits pas (ex. +15%
  PV / dégâts par niveau, coût ×1.5 par niveau) pour ne pas contredire §1b (la menace
  doit venir du nombre, pas de monstres individuellement énormes) et limiter l'effet
  boule de neige du joueur le plus riche.

---

## 6. Économie et base (valeurs globales)

Valeurs revues après le test réel n°1 (2026-10-13 : parties un peu courtes, T3 atteint
trop tôt, income qui s'emballe en fin de partie, début lent).

| Valeur | Avant | Maintenant | Code |
|---|---|---|---|
| Income de base (par tick de 20 s) | 5 | **8** | `PlayerState.PASSIVE_INCOME_BASE` |
| Income gagné par envoi | +coût d'envoi / 10 (coût ×1.6 / ×2.5 aux paliers) | +**coût de base** / 10 (coût au palier de déblocage, sans multiplicateur de palier) | `PlayerState.consume_monster_send` |
| PV de la base | 20 | **30** | `TeamState.BASE_MAX_HEALTH` |
| Taille d'une ligne | 1280 × 360 | **1600 × 450** | `LaneConstants` |

Les paliers T2 / T3 coûtent toujours plus cher à envoyer (×1.6 / ×2.5) mais ne font
plus grimper l'income plus vite : monter de palier sert la pression, pas l'économie.

---

## 7. Mode survie : l'ordinateur (`scripts/ai/ai_opponent.gd`)

L'ordinateur envoie des monstres dans la ligne du joueur et choisit les améliorations
de ces vagues. Valeurs de départ (2026-10-14), à régler à l'essai :

| Valeur | Valeur | Code |
|---|---|---|
| Revenu de base (par tick de 20 s) | 50 + income de ses envois (coût de base / 10) | `AI_INCOME_BASE` |
| Amélioration de vagues T2 / T3 | au plus tôt à **4 min** / **9 min**, option au hasard, mêmes coûts qu'un joueur seul (800 / 3200) | `WAVE_UPGRADE_MIN_TIME` |
| Palier de monstres T2 / T3 | au plus tôt à **5 min** / **10 min**, mêmes coûts (700 / 3000) | `MONSTER_TIER_MIN_TIME` |
| Épargne | une fois un achat débloqué : **60 %** du revenu mis de côté, le reste en monstres | `SAVING_RATIO` |
| Envois | monstres débloqués au hasard parmi ceux qu'il peut payer, sans limite de stock | `_spend_all()` |

Priorité : les améliorations de vagues d'abord, puis les paliers de monstres. Côté
joueur : annonce de chaque amélioration, panneau « Ordinateur » (or, épargne, paliers)
en bas à gauche ; le panneau d'achat (U) n'est pas disponible en survie.

---

## Questions ouvertes

- Les valeurs ci-dessus (PV 25, +6%/niveau, coûts 300 / 900, multiplicateurs) sont
  des points de départ, validés tels quels pour l'implémentation — **à réajuster après
  de vraies sessions de test en multi**.

## Assets à prévoir

- **Sprites dédiés pour chaque monstre**, y compris chaque type de neutre amélioré
  (Nuée, Brutes, et leurs variantes Siège / Élites) et chaque monstre du roster
  envoyable. En attendant : réutilisation des sprites existants (demon, blood_monster)
  avec teinte / échelle différentes par type.
