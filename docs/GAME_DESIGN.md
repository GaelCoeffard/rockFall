# RockFall — Règles du jeu

Référence des règles exactes. Source : cahier des charges ; les points marqués **(défaut)** sont des choix
pris faute de précision, modifiables.

## Grille et mineurs

- Grille de cases carrées, coupe verticale. Le mineur se déplace case par case dans 4 directions, à 5 cases/s, sans gravité.
- Entrer dans la terre la creuse ; entrer sur un cristal le collecte ; les murs bloquent.
- Un rocher immobile se pousse horizontalement si la case suivante est libre ; jamais verticalement, jamais deux rochers.
- **(défaut)** Deux mineurs visant la même case au même tick : priorité tournante à chaque tick.
- **(défaut)** Deux mineurs poussant le même rocher en sens opposés : aucun ne pousse.

## Rochers

- Un rocher tombe si la case du dessous est libre et sans support ; un rocher **en chute** qui atteint un mineur le tue ; un rocher immobile ne tue pas.
- Délai de grâce avant la chute quand le soutien disparaît (`FALL_GRACE_TICKS`).
- **(défaut)** Un mineur sous un rocher immobile le retient : la chute (après le délai) ne commence que quand la case se libère.
- Roulement sur un objet arrondi si la case latérale et la diagonale inférieure sont libres ; si les deux côtés sont possibles, la gauche est prioritaire.

## Cristaux

Saphir 1, Émeraude 3, Améthyste 5, Rubis 10, Cristal solaire 25. Forme distincte par type.
**(défaut)** Les cristaux posés dans la grotte ne tombent pas ; les cristaux « libres » (butin redistribué, papillon écrasé) tombent comme des rochers mais ne tuent pas.

## Ruée vers les cristaux

- Butin transporté → sécurisé automatiquement en entrant dans un point d'extraction.
- Mort : butin transporté redistribué en cristaux sur les cases libres proches, valeur conservée ; réapparition après 3 s, invulnérable 2 s.
- **(défaut)** Pas d'obligation de rejoindre une sortie en fin de partie : les extractions suffisent.
- Fin à 5 min : le plus haut score sécurisé gagne. **(défaut)** Égalité : gagne celui qui a atteint ce score le plus tôt.

## Gadgets

- Support : voir CdC §11 (pose atomique, laisse passer les mineurs, retient les rochers, retirable par tous, détruit par explosion). 2 au départ.
- Dynamite : zone 3 × 3, mèche de 2 s **(défaut)**. **(défaut)** Le poseur est aussi éliminé s'il reste dans la zone. **(défaut)** Les cristaux pris dans l'explosion restent en place (indestructibles).

## Caméra

**(défaut)** 11 cases visibles en largeur au lieu de 13, pour la lisibilité au doigt ; réglable.
