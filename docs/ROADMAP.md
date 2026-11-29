# RockFall — Feuille de route

Détail : `docs/PLAN_DE_DEVELOPPEMENT.md` §4 et §8.

| # | Phase | Jalon | État |
|---|---|---|---|
| 0 | Cadrage et socle | Projet créé, tests headless, export Android de test | **En cours** : projet et tests OK, reste l'APK sur téléphone |
| 1 | Prototype de simulation | J1 « Ça creuse, ça tombe » | À faire |
| 2 | Gameplay principal | J2 « Une partie complète en solo » | À faire |
| 3 | Multijoueur local simulé | J3 « Ruée hors ligne contre 3 bots » | À faire |
| 4 | Réseau | J4 « Partie en ligne à 4 » | À faire |
| 5 | Génération procédurale | J5 « Grottes infinies » | À faire |
| 6 | Direction artistique | J6 « Ressemble à la maquette » | À faire |
| 7 | Finalisation Android | J7 « Release candidate » | À faire |
| 8 | Extensions | Après validation du jeu principal | Plus tard |

## Phase 0

- [x] Projet Godot 4.7.2 (portrait 720 × 1280, renderer Mobile), arborescence du CdC §19
- [x] `GameConfig` (ticks, Ruée, cristaux, gadgets, couleurs, réseau)
- [x] `tests/sim_check.gd` en headless
- [x] Presets d'export Android et Linux repris de VoltRiders
- [x] README, ARCHITECTURE, GAME_DESIGN, ROADMAP
- [ ] Export de l'APK et installation sur un téléphone (à faire par Gaël : keystore dans l'éditeur)
