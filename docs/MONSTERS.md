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
- **Ce qui arrive doit être visible** : les adversaires voient le tier et le type
  des vagues qui leur arrivent (HUD), pour pouvoir s'adapter.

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

Monstre neutre de base (T1) :

| Stat | Valeur | (actuel) |
|---|---|---|
| `base_health` | 25 | 10 — trop fragile, tout sort ≥ 10 l'one-shot |

Implémenté (Phase 21.1) : constantes en tête de `scripts/wave_spawner/wave_spawner.gd`,
appliquées par `_configure_enemy()` avant `add_child`.
| `base_damage` | 4 | 3 |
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

### T2 — Nature des monstres — coût **300** or (équipe)

| Option | Nombre | PV | Dégâts | Vitesse | Récompense / kill | Contre |
|---|---|---|---|---|---|---|
| **Nuée** | ×2.5 | ×0.8 | ×0.8 | ×1.3 | ×0.8 | héros mono-cible |
| **Brutes** | ×0.5 | ×4 | ×2 | ×0.8 | ×4 | héros à dégâts de zone |

### T3 — Trait — coût **900** or (équipe)

S'ajoute au type T2. Multiplicateurs supplémentaires sur PV et dégâts : ×1.6.

| Option | Effet | Contre |
|---|---|---|
| **Siège** | Ciblent les **tours en priorité** (avant le héros), dégâts ×3 contre les tours | joueurs Fortify |
| **Élites** | Bouclier = 30% PV max à l'apparition, slow / stun subis réduits de 50% | contrôle (Tank, Givre, Slow Field) |

Récompense / kill en T3 : ×1.5 (par-dessus le multiplicateur T2).

Implémenté (Phase 21.3) : multiplicateurs, constantes des traits et visuels provisoires
dans `scripts/core/wave_upgrades.gd` ; application dans `WaveSpawner._configure_enemy()` /
`_apply_post_spawn_traits()` à partir de `GameManager.opponent_team_of(lane).wave_choices`.
Visuels provisoires (teinte + échelle du sprite seulement) : Nuée vert pâle ×0.75,
Brutes rouge ×1.45, Siège ocre, Élites violet (+ teinte dorée tant que le bouclier tient).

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

## 5. Roster envoyable (par joueur) — à concevoir

- ~10 monstres de base (T1), arbre de tiers **par joueur** (cohérent avec l'income
  par joueur).
- Prévoir des **monstres de siège** envoyables (cibles prioritaires : tours).
- À cadrer dans une prochaine discussion.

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
