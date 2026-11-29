# Rapport de fin de phase 2 — Gameplay principal

*29 novembre 2026*

## Résumé

Une Ruée vers les cristaux complète se joue en solo dans la grotte de démonstration : chronomètre de 5 minutes,
butin transporté et sécurisé, redistribution du butin à la mort, supports, dynamite avec réactions en chaîne,
caisses de gadgets, scarabées et papillons de cristal, boutons tactiles avec compteurs, classement en direct
et écran de résultats. Toutes les règles sont dans la simulation déterministe ; le rendu reste provisoire.

## Fichiers

Créés : `scripts/simulation/creature.gd`, `scripts/simulation/charge.gd`, `scripts/gadgets/gadget_system.gd`,
`scripts/entities/creature_system.gd`, `scripts/game_modes/game_mode.gd`, `scripts/game_modes/crystal_rush_mode.gd`,
`scripts/input/action_button.gd`, ce rapport.

Modifiés : `game_config.gd` (gadgets, créatures), `cell.gd` (caisses, créatures, rotations), `grid_world.gd`
(caractères `S D b f`), `miner.gd` (inventaire, statistiques, départage), `game_simulation.gd` (créatures,
charges, mode, ordre du tick), `movement_system.gd` (actions, caisses, contact), `gravity_system.gd` (écrasement
des créatures, ordre mort / butin), `spawn_system.gd`, `loot_system.gd`, `local_controller.gd` (Espace, E, F),
`world_renderer.gd`, `game_screen.gd`, `data/levels/demo_01.json`, `tests/sim_check.gd`, `tests/ui_smoke.gd`,
README et docs.

## Lancer et tester

- Jeu : F5. Flèches ou ZQSD, Espace (creuser / retirer un support), E (support), F (dynamite), R (recommencer).
- Tests : `--headless --script res://tests/sim_check.gd` → `RESULT OK — 124 vérifications`.

## Tests effectués

- `sim_check.gd` : 124 vérifications OK (Godot 4.7.2 headless), dont toute la liste de la §23 du CdC :
  support atomique, passage dessous, retrait ; explosion qui détruit un support, éboulement secondaire ;
  transformation du papillon ; sécurisation, redistribution, conservation de la valeur (3 000 ticks aléatoires
  à 4 joueurs) ; réapparition ; conflits simultanés ; fin de partie ; déterminisme.
- `ui_smoke.gd` : partie lancée, dynamite posée et explosée, écran de résultats vérifié sur captures.
- **Non effectué** : essai sur téléphone.

## Décisions prises sans validation préalable

Notées « (défaut) » dans `docs/GAME_DESIGN.md` :
1. 1 dynamite au départ (le CdC ne donne que les 2 supports) ; une caisse donne +1.
2. Mèche de 2 s ; la dynamite élimine aussi son poseur ; un mineur invulnérable survit.
3. Créatures à 3,3 cases/s ; scarabée « mur à gauche », papillon « mur à droite » ; elles ne passent pas sous un support.
4. Papillon : 5 cristaux (19 points), aussi quand il meurt dans une explosion.
5. Le butin retombe en cristaux les plus gros possibles (25, 10, 5, 3, 1).
6. Libellés provisoires des boutons : « Creuser », « Étai », « TNT ».

## Problèmes connus

- Rendu et interface provisoires, aucun son.
- Un seul joueur dans l'écran de jeu (le multijoueur local et les bots arrivent en phase 3).
- Pas de menu : l'application démarre directement sur la partie.

## Prochaines étapes (phase 3)

Quatre mineurs dans la même grotte, bots (Facile, Normal, Difficile) avec A* pondéré, classement, écran
« Hors ligne » (mode, grotte, nombre et niveau des bots, durée) et menu principal provisoire.

## Corrections après essai (29/11, retours de Gaël)

1. Un rocher poussé au-dessus du vide tombe aussitôt et ne peut plus être poussé latéralement.
2. Les rochers tombent à la vitesse des mineurs (5 cases/s au lieu de 10) : on peut leur échapper en descendant
   puis en s'écartant.

3. Un cristal qui tombe sur un mineur le tue, comme un rocher (il n'est plus ramassé au passage).

Scénarios de test ajoutés ou modifiés (`_check_pushed_rock_falls`, `_check_escape_falling_rock`,
`_check_crystal_falls_into_miner`).
