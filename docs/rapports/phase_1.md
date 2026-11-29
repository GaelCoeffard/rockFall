# Rapport de fin de phase 1 — Prototype de simulation

*29 novembre 2026*

## Résumé

La simulation de la grille est en place et testée : déplacements case par case, creusement, collecte, poussée,
gravité avec délai de grâce, roulement, mort et réapparition, extraction du butin. Elle est déterministe
(mêmes commandes, même hash à chaque tick) et ne dépend d'aucun nœud. Une grotte de démonstration de 32 × 40
se joue en solo au clavier ou au pavé tactile, avec un rendu provisoire dessiné en code.

## Fichiers

Créés : `scripts/core/det_rng.gd`, `scripts/core/game_session.gd`, `scripts/simulation/*.gd` (cell, miner,
miner_input, game_simulation, movement_system, gravity_system, spawn_system, loot_system),
`scripts/world/grid_world.gd`, `scripts/world/level_data.gd`, `scripts/input/*.gd` (miner_controller,
local_controller, touch_pad), `scripts/rendering/world_renderer.gd`, `scripts/ui/game_screen.gd`,
`data/levels/demo_01.json`, `tests/ui_smoke.gd`, `docs/LEVEL_FORMAT.md`, ce rapport.

Modifiés : `scripts/core/game_config.gd` (`CRYSTALS_FALL`), `scripts/main.gd` et `scenes/main.tscn` (lancent
le jeu), `tests/sim_check.gd`, `README.md`, `docs/ARCHITECTURE.md`, `docs/GAME_DESIGN.md`, `docs/ROADMAP.md`.

## Lancer et tester

- Jeu : F5 dans l'éditeur. Flèches ou ZQSD/WASD, R pour recommencer.
- Tests : `Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/sim_check.gd`
  → `RESULT OK — 84 vérifications`.
- Captures : `tests/ui_smoke.gd` (voir README).

## Tests effectués

- `sim_check.gd` : 84 vérifications OK avec Godot 4.7.2 (Linux, headless).
- `ui_smoke.gd` : écran de jeu lancé, déplacements clavier et tactile simulés, captures vérifiées.
- Lancement du projet sur le PC Windows : OK.
- **Non effectué** : essai sur téléphone (export APK à refaire par Gaël).

## Décisions prises sans validation préalable

Toutes notées « (défaut) » dans `docs/GAME_DESIGN.md`, faciles à changer :
1. Les mineurs se traversent (aucun blocage possible entre joueurs).
2. Priorité tournante à chaque tick pour départager deux mineurs.
3. Les cristaux tombent et roulent, sans tuer ; un cristal qui tombe sur un mineur est ramassé.
4. Un mineur invulnérable arrête un rocher qui tombe.
5. Roulement seulement sur rochers et cristaux (pas sur les murs), gauche prioritaire, délai de grâce aussi avant un roulement.
6. Vitesse de chute 10 cases/s, délai de grâce 0,2 s, caméra de 11 cases de large.
7. Grotte de démonstration de 32 × 40 (le format 40 × 40 viendra avec la génération procédurale).

## Problèmes connus

- Rendu provisoire : formes simples, aucun son.
- Le butin transporté est perdu à la mort (la redistribution en cristaux est prévue en phase 2).
- Pas encore de bouton Interaction, de support ni de dynamite (phase 2).
- Le serveur MCP Godot du PC lance encore Godot 4.7.1 mono ; le projet, lui, cible 4.7.2.

## Prochaines étapes (phase 2)

Mode Ruée vers les cristaux complet : redistribution du butin à la mort, chronomètre et fin de partie,
supports, dynamite, scarabée et papillon, bouton Interaction et boutons de gadgets, écran de résultats.
