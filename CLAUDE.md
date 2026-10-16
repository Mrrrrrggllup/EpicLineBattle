# Epic Line Battle

## Stack
- Godot 4.x, GDScript
- Renderer : Compatibility (2D)

## Structure du projet
- scenes/ → scènes Godot (.tscn)
- scripts/ → GDScript (.gd)
- assets/ → sprites, sons

## Conventions de code
- snake_case pour les variables et fonctions
- PascalCase pour les noms de classes
- Un script par scène max
- Signaux Godot préférés aux appels directs entre noeuds

## Architecture core
- GameManager (autoload) → gère l'état global
- EventBus (autoload) → signaux globaux entre systèmes

## Commandes utiles
- Lancer le jeu : F5 dans Godot
- Console de debug (solo/survie, build debug) : touche `²` ou `F1`, puis `help`.
  Toute nouvelle commande de test va dans `scripts/debug/debug_console.gd`.

## Sources de vérité — Spells & Stats

`docs/SPELLBOOK.md` et `docs/STATS.md` sont les SOURCES DE VÉRITÉ pour les
valeurs de spells et de stats de héros. `docs/MONSTERS.md` l'est pour les
monstres (vagues neutres, améliorations d'équipe, roster envoyable). Ne jamais éditer un .tres
directement pour une valeur qui existe dans ces fichiers.

Workflow : l'utilisateur édite le .md → demande une resynchronisation →
Claude Code met à jour les .tres correspondants pour matcher exactement.

Si l'utilisateur demande d'ajuster une valeur de spell ou de stat
directement "en dur", rediriger vers ces fichiers d'abord.

## Règles de scaling des spells dans hero.gd

Lors de l'implémentation d'un nouveau sort dans hero.gd :

- **Dégâts directs (DPS actif)** :
  `var dmg = SpellLibrary.get_value(spell, "damage", -1, self) + attack_damage * 0.3`
- **Soin actif (Heal actif)** :
  `var heal = SpellLibrary.get_value(spell, "heal_amount", -1, self) + max_health * 0.05`
- **Tout le reste** (utilitaires, passifs, zones DoT, buffs) :
  `SpellLibrary.get_value(spell, key, -1, self)` — bonus famille uniquement, pas de stat bonus
- **Passifs d'équipe** (famille Assist) : via `TeamState` (`get_stacked_passive_value` /
  `get_best_team_passive`) — chaque copie prend le bonus de famille de celui qui l'a
  équipée (Moine), pas de stat bonus.
- **Ultis d'équipe** (Cri de Guerre, Appel de la Horde, Ruée vers l'Or) :
  `SpellLibrary.get_value(spell, key, -1, self)` — bonus de famille du lanceur (Moine),
  pas de stat bonus.
- **Valeurs fixes** (marquées "fixe" dans SPELLBOOK.md, dont `cooldown`) : listées dans
  `SpellLibrary.FIXED_KEYS` (clés fixes pour tous les sorts) ou `SpellLibrary.SPELL_FIXED_KEYS`
  (clés fixes d'un seul sort) — `get_value()` les renvoie sans scaling ni bonus famille.
  Toute nouvelle clé fixe doit être ajoutée à cette liste.

Le paramètre `hero = self` applique le bonus de famille de l'archétype (`family_bonuses`).
Les descriptions UI (`LevelUpScreen`, `SpellBar`) n'incluent **pas** `hero` — elles affichent
la valeur pure du spell. C'est intentionnel.