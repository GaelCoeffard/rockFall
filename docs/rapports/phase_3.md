# Rapport de fin de phase 3 — Multijoueur local simulé

*29 novembre 2026*

## Résumé

On lance une Ruée vers les cristaux hors ligne depuis un menu : seul ou contre 1 à 3 bots, chacun avec son niveau
(Facile, Normal, Difficile), durée de 2 à 8 minutes. P1 peut aussi être un bot, pour regarder 4 bots s'affronter.
Les bots utilisent les mêmes commandes qu'un humain et sont déterministes, ce qui les rend prêts pour le serveur
de la phase 4.

## Fichiers

Créés : `scripts/ai/pathfinder.gd`, `scripts/ai/bot_controller.gd`, `scripts/core/prefs.gd`,
`scripts/ui/ui_kit.gd`, `scripts/ui/main_menu.gd`, `scripts/ui/offline_menu.gd`, `tests/bot_match.gd`, ce rapport.

Modifiés : `scripts/main.gd` (enchaînement des écrans), `scripts/ui/game_screen.gd` (configuration de partie,
bots, caméra sur P1, Échap, bouton Menu), `tests/sim_check.gd`, `tests/ui_smoke.gd`, README et docs.

## Lancer et tester

- Jeu : F5 → menu principal → **Hors ligne** → choisir grotte, durée, joueurs et niveaux → **Jouer**.
  En partie : R recommence (nouvelle graine), Échap revient à l'écran Hors ligne.
- Tests : `--headless --script res://tests/sim_check.gd` → `RESULT OK — 142 vérifications`.
- Parties entre bots : `--headless --script res://tests/bot_match.gd -- <parties> <minutes>`.

## Tests effectués

- `sim_check.gd` : 142 vérifications OK. Nouveaux : recherche de chemin (contournement d'une case chère, murs,
  chemin complet) ; deux parties à 4 bots de même graine donnent le même état ; les bots sécurisent des points ;
  Difficile > Facile et Normal ≥ Facile en points, Difficile meurt moins que Facile ; moins de 10 ms par tick à 4 bots.
- Niveaux mesurés seuls pendant 1 minute sur 12 graines : Facile 71 points / 2,8 morts, Normal 100 / 1,8,
  Difficile 125 / 0.
- `bot_match.gd`, 4 parties de 3 minutes à 4 bots : 1,8 ms par tick ; Facile nettement derrière, Normal et
  Difficile proches (la grotte ne contient que 164 points, partagés entre 4).
- `ui_smoke.gd` : menu, écran Hors ligne, partie contre 3 bots, résultats et boutons Rejouer / Menu vérifiés sur captures.
- **Non effectué** : essai sur téléphone.

## Décisions prises sans validation préalable

1. Le bot Facile « hésite » (pause d'un tick sur quatre) ; sans cela il faisait aussi bien que le Normal, qui
   perd du temps à contourner les dangers que le Facile ignore.
2. Les bots ne posent ni support ni dynamite pour l'instant.
3. « Rejouer » change la graine, pour que les bots ne rejouent pas exactement la même partie.
4. Les menus sont construits en code avec un style provisoire, comme dans VoltRiders ; les visuels définitifs
   arrivent en phase 6. « Créer un salon », « Rejoindre par code », « Aventure solo » et « Réglages » sont grisés.
5. Seul le mode Ruée est proposé ; une seule grotte (démonstration) en attendant la génération procédurale (phase 5).

## Problèmes connus

- À 4 dans la grotte de démonstration, Normal et Difficile se départagent peu : il y a trop peu de cristaux.
  Les grottes générées (phase 5) seront plus grandes et plus riches.
- Rendu et interface provisoires, aucun son.

## Prochaines étapes (phase 4)

Serveur dédié repris de VoltRiders (port 7780), salons avec code à 4 lettres, partie en ligne à 4 avec
commandes par tick, rejeu et vérification par hash, bots côté serveur pour compléter un salon.
