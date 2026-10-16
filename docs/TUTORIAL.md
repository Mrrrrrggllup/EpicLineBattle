# Didacticiel — Source de vérité du scénario

Ce fichier est la SOURCE DE VÉRITÉ du didacticiel (textes des bulles, ordre des étapes,
ce que chaque étape montre et attend). Comme pour `SPELLBOOK.md` : l'utilisateur édite
ce fichier → demande une resynchronisation → le code est mis à jour pour correspondre.

Statut : **validé (2026-10-14)**, implémenté (scripts/tutorial/), à valider en jeu.

---

## 1. Principes

- **Partie guidée** : une vraie partie, avec un guide qui parle par bulles de dialogue et
  attend que le joueur fasse l'action demandée. On apprend en jouant, sur les vrais écrans.
- **Bulles courtes** : 1 à 2 lignes, 3 bulles maximum par étape.
- **Passer une bulle** : clic, `Entrée` ou `E` (clavier) / `A` (manette). Pas `Espace` :
  il sert à basculer vers la ligne adverse.
- **Passer le didacticiel** : bouton « Passer le didacticiel » toujours visible, et dans le
  menu Échap → retour au menu principal (le didacticiel est alors marqué comme vu).
- **Touches affichées avec leur icône** (Kenney Input Prompts) selon le périphérique :
  clavier / souris ou manette.
- **Hors ligne uniquement**, un seul joueur local.

### Le guide
- Portrait : le **moine** du HAS Creature Pack (`castle/monk`, icône 32 px agrandie),
  dans un cadre parchemin à gauche de la bulle.
- Nom : **Frère Reuf**.
- Ton : bienveillant, tutoiement, phrases courtes.

### Lancement
- **Premier lancement du jeu** : fenêtre « Bienvenue ! Veux-tu faire le didacticiel ? »
  → **Oui** / **Plus tard** / **Ne plus demander**.
- Toujours accessible depuis **Solo → Didacticiel** (le bouton n'est plus « Coming soon »).
- Didacticiel terminé ou passé → enregistré dans `user://settings.cfg`, la fenêtre du
  premier lancement n'apparaît plus.

---

## 2. Mise en place de la partie (technique)

| Élément | Réglage pendant le didacticiel |
|---|---|
| Mode | Nouveau mode `tutorial` : **2 équipes, 2 lignes**, un seul écran (pas d'écran partagé) ; la ligne adverse se voit avec `Espace` / `R3` |
| Héros adverse | **Mannequin** : n'apparaît qu'à l'étape 12. Immobile devant sa base, ne fait que des auto-attaques. Réapparaît normalement quand il meurt |
| Vagues neutres | **Pilotées par le didacticiel** (minuteur normal coupé) : un monstre, puis une petite vague, aux moments prévus |
| Cercle de portée et flèche de cible | **Forcés visibles**, même si le joueur les a désactivés dans les options |
| Or | Donné par le didacticiel aux moments prévus (envoi de monstre, palier T2) |
| XP | Accordée directement pour passer niveau 2 puis 3 |
| Pause | Le jeu est en pause pendant les bulles qui l'indiquent (⏸ dans le tableau) |
| Familles | **Libres** : les bulles sur les sorts restent générales |
| Sorts proposés | **Actifs uniquement** pendant le didacticiel (jamais de passif à choisir : il y a toujours un sort à lancer) |

---

## 3. Le scénario, étape par étape

Légende : ⏸ = jeu en pause pendant l'étape ; **Montre** = ce qui est mis en valeur
(cadre doré clignotant + flèche) ; **Attend** = ce qui fait passer à l'étape suivante.

### Étape 1 — Choisir un héros (écran de sélection)
- **Montre** : les trois cartes de héros.
- Bulles :
  1. « Bienvenue, recrue ! Je suis Frère Reuf. Je vais t'apprendre à défendre ta ligne. »
  2. « Commence par choisir ton héros. Le **Tank** encaisse et tient face aux vagues, le
     **Bruiser** est polyvalent, le **Distance** frappe fort mais reste fragile, le **Moine**
     renforce son équipe et ses tours. »
  3. « Le bouton **?** de chaque carte montre ses statistiques. Choisis celui qui te plaît ! »
- **Attend** : héros confirmé.

### Étape 2 — Choisir trois familles (écran du draft)
- **Montre** : les cartes de familles.
- Bulles :
  1. « Les sorts sont rangés en **familles** : dégâts, défense, soin, soutien, tours. »
  2. « À chaque niveau, tu choisiras un sort parmi les familles que tu prends maintenant. »
  3. « Choisis-en **trois**. Pas d'inquiétude : il n'y a pas de mauvais choix. »
- **Attend** : 3 familles confirmées.

### Étape 3 — Découverte de l'écran ⏸
Arrivée en jeu, partie en pause. Un bloc à la fois, le joueur valide chaque bulle.
1. **Montre** le bloc de gauche : « Ici, le numéro de la **vague** et le temps avant la
   suivante. Dessous, l'état de tes améliorations. »
2. **Montre** le bloc du centre : « Les **points de vie des bases** : la tienne et celle
   de l'adversaire. Si la tienne tombe à zéro, la partie est perdue. »
3. **Montre** le bloc de droite : « Ton **or** et ton **revenu**, gagné toutes les
   20 secondes. Dessous, tes familles de sorts. »
4. **Montre** la barre de sorts : « Tes **sorts** et ta vie. Ils se remplissent au fil
   des niveaux. »
5. **Montre** la minimap : « La **carte** : ta ligne, et celle de l'adversaire juste à côté. »
- **Attend** : dernière bulle validée.

### Étape 4 — Se déplacer
- Bulles : « Déplace-toi avec [Z][Q][S][D] (ou le stick gauche) jusqu'au repère. »
- **Montre** : un repère au sol, un peu devant le château.
- **Attend** : héros sur le repère.

### Étape 5 — Le premier monstre
- Bulles : « Un monstre sort du portail. Tu attaques **automatiquement** ce qui est à ta
  portée : approche-toi ! »
- Le didacticiel fait sortir **un** monstre neutre du portail.
- **Attend** : la flèche de cible apparaît (monstre réellement ciblable, quelle que soit
  la portée du héros — Distance compris).

### Étape 6 — Portée et cible ⏸
- **Montre** : le cercle de portée et la flèche au-dessus de la cible.
- Bulles :
  1. « Ce **cercle**, c'est ta portée d'attaque. Tout monstre dedans peut être frappé. »
  2. « La **flèche** montre ta cible : le monstre à portée qui a le moins de vie. »
- **Attend** : bulles validées → reprise.
- Puis **attend** : le monstre est tué.

### Étape 7 — Niveau 2 et premier sort
- Le didacticiel accorde l'XP manquante → **niveau 2** → l'écran de choix de sort
  s'ouvre (il met déjà le jeu en pause en solo).
- Bulles :
  1. « Bravo ! À chaque niveau, tu choisis un **nouveau sort**, ou tu en améliores un. »
  2. « Les cartes viennent de tes familles. Lis-les et prends celui qui te tente. »
- **Attend** : sort choisi (seuls des sorts actifs sont proposés pendant le didacticiel).

### Étape 8 — Une petite vague (et le premier sort)
- Le didacticiel fait sortir **une petite vague** (3 monstres). Le sort se lance ICI,
  pas sur une ligne vide : certains (Chain Lightning…) exigent une cible à portée.
- Objectif : « Une vague arrive ! Lance ton nouveau sort avec [1] (ou [A]). Certains se
  posent au sol : vise avec la souris (ou le stick droit). »
- **Attend** : sort lancé, ou vague déjà éliminée (jamais bloquant).
- Objectif : « Élimine la vague ! » (sauté si elle l'est déjà).
- **Attend** : vague éliminée → XP accordée → **niveau 3** → choix d'un sort.
- **Attend** : sort choisi.

### Étape 8 bis — Se soigner au château
- Toujours montrée (l'astuce à 50 % PV du §4 peut ne jamais se déclencher).
- Bulle : « [Les monstres t'ont blessé.] Ton **château** te soigne : près de lui, ta
  vie remonte toute seule. » (1re phrase seulement si le héros a perdu des PV)
- Repère doré devant le château ; objectif « Retourne près de ton château. »
- **Attend** : héros sur la zone de soin de sa base.
- Bulle : « Pense-y quand tu es blessé : un aller-retour au château vaut mieux qu'une
  défaite ! »

### Étape 9 — Envoyer un monstre ⏸
- Le didacticiel donne assez d'or pour un envoi.
- Bulles :
  1. « Défendre, c'est bien. **Attaquer**, c'est mieux ! »
  2. « Appuie sur [Tab] (ou [LT]) pour ouvrir la **roue d'envoi**. »
- **Attend** : roue ouverte.
- Bulle : « Choisis le **Grunt** pour l'envoyer dans la ligne adverse. » Pour les **deux
  premiers envois** (étapes 9 et 12), seul le Grunt est envoyable (`PlayerState.send_only`,
  les autres monstres grisés) et son segment de roue a un contour doré pulsant
  (`RadialWheel.highlight_id`, page du Grunt affichée). Roue refermée sans envoi → retour
  à « Appuie sur [Tab]… ».
- **Attend** : monstre envoyé → la roue se referme d'elle-même ; le Grunt reste **immobile
  au portail adverse** tant que le joueur ne regarde pas la ligne adverse (étape 10). Même
  règle pour chaque envoi des étapes 12 et 14.

### Étape 10 — La ligne adverse et le revenu
- Bulles : « Appuie sur [Espace] (ou [R3]) pour regarder la **ligne adverse**. »
- **Attend** : vue de la ligne adverse.
- **Montre** : le monstre envoyé, puis le revenu dans le bloc de droite.
- Bulles :
  1. « Ton Grunt marche vers le château adverse : la caméra le suit. » (la caméra de la
     ligne adverse suit le dernier monstre envoyé, jusqu'à la fin du didacticiel)
  2. « Astuce : [molette / croix haut-bas] pour zoomer ou dézoomer, et voir toute la
     ligne d'un coup. »
  3. « Chaque monstre envoyé augmente ton **revenu** : tu gagneras plus d'or toutes les
     20 secondes. »
- **Attend** : bulles validées.

### Étape 11 — Toucher la base adverse
- **Attend** : le Grunt atteint le château adverse.
- **Montre** : les PV de la base adverse (bloc du centre).
- Bulles :
  1. « Touché ! Chaque monstre qui atteint un château lui retire **1 point de vie**. »
  2. « Une base à **zéro** : la partie est perdue pour son équipe. Protège la tienne ! »
- Bulle : « Appuie de nouveau sur [Espace] pour revenir sur ta ligne. »
- **Attend** : retour sur sa ligne.

### Étape 12 — Le héros adverse
- Le **héros adverse** (mannequin) apparaît devant son château.
- Bulles :
  1. « Attention : un **héros adverse** garde maintenant son château. »
  2. « Renvoie un monstre avec [Tab]. »
- **Attend** : monstre envoyé.
- Bulle : « Regarde ce qui se passe : appuie sur [Espace] (ou [R3]). »
- **Attend** : vue de la ligne adverse (obligatoire ; le monstre part alors) → objectif
  « Ton Grunt affronte le héros adverse… » → le mannequin tue le monstre.

### Étape 13 — Les améliorations ⏸
- Le didacticiel donne l'or du palier **T2** (`TIER_UNLOCK_COSTS[2]`, 700).
- Bulles :
  1. « Ton Grunt était trop faible. Je viens de te donner de l'or : **améliore tes monstres** ! »
  2. « Ouvre le panneau des améliorations avec [U] (ou [Select]). »
- **Attend** : panneau ouvert.
- Les améliorations de **vagues sont grisées** pendant cette étape (les acheter dépenserait
  l'or du palier T2 et bloquerait le didacticiel).
- **Montre** : le panneau, puis le bouton du palier.
- Bulles :
  1. « En haut, les **vagues** : avec ton équipe, tu rends plus dangereuses celles qui
     attaquent l'adversaire. »
  2. « En bas, ton **palier de monstres** : il les renforce tous et en débloque de nouveaux. »
  3. « Pour le moment, on va tester le passage au **palier 2** de tes monstres. » (bouton
     mis en valeur)
- Objectif : « Débloque le palier **T2** ! » (panneau rouvert s'il est fermé)
- **Attend** : palier T2 acheté.

### Étape 14 — La revanche
- Pendant cette étape, le mannequin est **fragile** (PV réduits) et **ne frappe plus** :
  la victoire est garantie.
- Bulles : « Renvoie un monstre : il est bien plus fort maintenant ! »
- **Attend** : monstre envoyé → « Appuie sur [Espace] pour regarder ta revanche. » (sauté si
  déjà sur la ligne adverse) → objectif « Ton monstre renforcé attaque le héros
  adverse… » → mort du héros adverse ; les bulles suivantes s'affichent **dès sa mort**.
- **Montre** : la colonne de lumière de réapparition au château adverse.
- Bulles :
  1. « Le héros adverse est tombé ! Il **réapparaît** à sa base après quelques secondes. »
  2. « Ce sera pareil pour toi : si ton héros meurt, il revient à ton château. »
- **Attend** : bulles validées.

### Étape 15 — Fin
- Bulles :
  1. « Dernier secret : au **niveau 10**, tu débloques un **sort ultime**, bien plus puissant. »
  2. « Tu connais l'essentiel ! Continue à jouer pour t'entraîner, ou fais [Échap] pour
     revenir au menu. »
- Le didacticiel est marqué comme **terminé**.
- → **Partie libre**.

---

## 4. Astuce contextuelle (à tout moment)

- **Se soigner sur sa base** : la première fois que le héros du joueur passe sous **50 %
  de ses PV** avant l'étape 8 bis (qui l'enseigne de toute façon), sans mettre en pause :
  « Tu es blessé ! Retourne près de ton château : tu y récupères de la vie. »

---

## 4 bis. Rythme

- Les monstres envoyés par le joueur marchent **2,5× plus vite** sur la ligne adverse
  pendant le didacticiel (`SENT_SPEED_FACTOR`) : on les regarde jusqu'au château.

## 5. Partie libre (après l'étape 15)

- Les **vagues neutres normales** démarrent sur la ligne du joueur.
- Le **héros adverse** reste un **garde** : immobile devant sa base, auto-attaques
  seulement, il redevient normal (fin de la fragilité de l'étape 14).
- Il **monte de niveau** au même rythme que le héros du joueur, pour rester un obstacle
  quand les monstres envoyés deviennent plus forts.
- L'adversaire **n'envoie rien** : le joueur ne subit que les vagues neutres.
- La partie se termine normalement (base détruite d'un côté ou de l'autre), ou par
  Échap → menu.

---

## 6. Questions ouvertes

- Faut-il **récompenser** la fin du didacticiel (titre, message) ?

Tranché le 2026-10-14 : guide = moine HAS, **Frère Reuf** ; sorts proposés = actifs
uniquement ; vue de la ligne adverse **obligatoire** à l'étape 12.
