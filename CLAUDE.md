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