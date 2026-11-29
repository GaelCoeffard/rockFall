# RockFall — Règles du jeu

Référence des règles exactes. Source : cahier des charges ; les points marqués **(défaut)** sont des choix
pris faute de précision, modifiables.

## Grille et mineurs

- Grille de cases carrées, coupe verticale. Le mineur se déplace case par case dans 4 directions, à 5 cases/s, sans gravité.
- Entrer dans la terre la creuse ; entrer sur un cristal le collecte ; les murs bloquent.
- Un rocher immobile se pousse horizontalement si la case suivante est libre ; jamais verticalement, jamais deux rochers.
- Un rocher poussé au-dessus du vide part aussitôt en chute, sans délai de grâce : on ne peut pas le pousser plus loin (Gaël, 29/11). Un rocher qui attend de tomber ou de rouler ne se pousse pas. S'il tombe sur un mineur, il le tue.
- **(défaut)** Les mineurs se traversent : ils ne peuvent jamais se bloquer, même face à face dans un couloir d'une case (CdC §6).
- **(défaut)** Les commandes sont traitées dans un ordre qui tourne à chaque tick : si deux mineurs visent le même cristal au même tick, le premier de l'ordre le ramasse.
- **(défaut)** Deux mineurs poussant le même rocher en sens opposés : aucun ne pousse.
- Pression courte : exactement une case. Maintien : déplacements successifs. Relâcher : le pas en cours se termine.

## Rochers

- Un rocher tombe si la case du dessous est libre et sans support ; un rocher **en chute** qui atteint un mineur le tue ; un rocher immobile ne tue pas.
- Délai de grâce avant la chute quand le soutien disparaît (`FALL_GRACE_TICKS`).
- **(défaut)** Un mineur sous un rocher immobile le retient : la chute (après le délai) ne commence que quand la case se libère.
- Roulement sur un objet arrondi (rocher ou cristal immobile, **(défaut)** pas sur un mur) si la case latérale et la diagonale inférieure sont libres ; si les deux côtés sont possibles, la gauche est prioritaire. Le délai de grâce s'applique aussi avant un roulement ; un rocher déjà en chute roule sans délai.
- Vitesse de chute = vitesse d'un mineur, 5 cases/s (`FALL_TICKS` = `MOVE_TICKS`) (Gaël, 29/11) : on peut creuser sous un rocher, fuir vers le bas en creusant puis s'écarter ; un mineur qui s'arrête est écrasé.
- **(défaut)** Un mineur invulnérable arrête un rocher ou un cristal en chute, qui reste immobile au-dessus de lui.

## Cristaux

Saphir 1, Émeraude 3, Améthyste 5, Rubis 10, Cristal solaire 25. Forme distincte par type.
Les cristaux tombent et roulent comme les rochers (`CRYSTALS_FALL`) et **tuent comme eux** : un cristal qui tombe sur un mineur l'écrase (Gaël, 29/11). Un cristal immobile au-dessus d'un mineur ne le tue pas.

## Ruée vers les cristaux

- Butin transporté → sécurisé automatiquement en entrant dans un point d'extraction.
- Mort : le butin transporté retombe en cristaux (les plus gros d'abord : 25, 10, 5, 3, 1) sur les cases libres les plus proches, sans perte ni duplication ; réapparition après 3 s, invulnérable 2 s.
- **(défaut)** Si le départ est occupé (rocher tombé dessus), réapparition sur la case praticable la plus proche.
- **(défaut)** Pas d'obligation de rejoindre une sortie en fin de partie : les extractions suffisent.
- Fin à 5 min : le plus haut score sécurisé gagne. **(défaut)** Égalité : gagne celui qui a atteint ce score le plus tôt.

## Gadgets

Inventaire de départ : 2 supports, **(défaut)** 1 dynamite. Caisses à ramasser dans la grotte : +1 support ou +1 dynamite.
Commandes : bouton Interaction / Espace, bouton Étai / E, bouton TNT / F. Les actions visent la case regardée
(dernière direction demandée) et peuvent s'utiliser en marchant.

- **Interaction** : retire un support (case regardée, sinon sa propre case) et le remet dans l'inventaire ; sinon creuse la case regardée sans avancer.
- **Support** : sur la case regardée, vide ou en terre (la terre est remplacée dans le même tick : aucun tick de gravité entre les deux). Interdit sur un rocher, un cristal, une caisse, un mur, une extraction ou une créature. Laisse passer les mineurs, retient l'objet du dessus, empêche tout objet d'entrer dans sa case. Retirable par tout joueur ; le retrait relance la gravité avec le délai de grâce. Détruit par les explosions. **(défaut)** Les créatures ne passent pas sous un support.
- **Dynamite** : posée sur la case du mineur (une charge par case), mèche de 2 s **(défaut)**, zone 3 × 3. Détruit terre, murs fissurés, supports, rochers et caisses ; tue les créatures (le papillon donne ses cristaux) et élimine les mineurs de la zone, poseur compris **(défaut)** ; un mineur invulnérable survit. Ni les murs, ni les extractions, ni les cristaux ne sont touchés. Une charge prise dans une explosion explose aussitôt (chaîne). La terre détruite peut libérer des rochers (éboulement secondaire).

## Créatures

- Se déplacent d'une case tous les 6 ticks (3,3 cases/s) **(défaut)**, uniquement dans les galeries vides.
- **Scarabée** : longe les parois en gardant le mur à sa gauche (essaie gauche, tout droit, droite, demi-tour) : trajet prévisible.
- **Papillon de cristal** : même principe, mur à droite. Écrasé ou pris dans une explosion, il se transforme en 5 cristaux (2 améthystes, 3 émeraudes = 19) **(défaut)** sur les cases libres les plus proches.
- Contact (même case) : le mineur meurt, sauf invulnérable. Tout objet qui tombe sur une créature l'écrase.
- Une créature sous un objet immobile le retient, comme un mineur.

## Caméra

**(défaut)** 11 cases visibles en largeur au lieu de 13, pour la lisibilité au doigt ; réglable.

## Bots

Les bots utilisent les mêmes commandes qu'un humain (CdC §14).

| | Facile | Normal | Difficile |
|---|---|---|---|
| Cible | cristal le plus proche, valeur peu prise en compte | compromis valeur / distance | valeur / distance, poids fort sur la valeur |
| Dangers | ignorés | évite le dessous des rochers, les colonnes de chute, les créatures et la dynamite ; s'écarte d'un objet qui tombe | idem, marge plus large autour des créatures |
| Sécurise | à partir de 30 points | à partir de 18 points | à partir de 25 points, ou plus tôt quand le temps presse |
| Recalcul | toutes les 1,5 s | toutes les 0,75 s ou à l'arrivée | toutes les 0,4 s ou à l'arrivée |
| Hésitation | **(défaut)** pause 1 tick sur 4 | aucune | aucune |

Mesuré seul dans la grotte de démonstration pendant 1 minute (12 graines) : Facile 71 points et 2,8 morts en moyenne,
Normal 100 points et 1,8 mort, Difficile 125 points et 0 mort. À 4, les écarts sont plus faibles car tous
se disputent 164 points de cristaux.

**(défaut)** Les bots ne posent ni support ni dynamite (prévu plus tard si utile).
