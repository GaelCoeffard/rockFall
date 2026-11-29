# RockFall — Feuille de route

Détail : `docs/PLAN_DE_DEVELOPPEMENT.md` §4 et §8.

| # | Phase | Jalon | État |
|---|---|---|---|
| 0 | Cadrage et socle | Projet créé, tests headless, export Android de test | **Fait** |
| 1 | Prototype de simulation | J1 « Ça creuse, ça tombe » | **Fait**, voir `docs/rapports/phase_1.md` |
| 2 | Gameplay principal | J2 « Une partie complète en solo » | **Fait** (reste l'essai sur téléphone), voir `docs/rapports/phase_2.md` |
| 3 | Multijoueur local simulé | J3 « Ruée hors ligne contre 3 bots » | **Fait** (reste l'essai), voir `docs/rapports/phase_3.md` |
| 4 | Réseau | J4 « Partie en ligne à 4 » | **Fait** en local (reste le déploiement et l'essai), voir `docs/rapports/phase_4.md` |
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
- [x] Export de l'APK et installation sur un téléphone

## Phase 1

- [x] `GridWorld`, `LevelData`, `Cell`, `MinerInput`, `DetRng`, `GameSimulation`, `GameSession`
- [x] Déplacements, creusement, collecte, poussée horizontale d'un seul rocher
- [x] Gravité : délai de grâce, chute, roulement à gauche prioritaire, un mouvement par objet et par tick
- [x] Mort par rocher en chute, réapparition, invulnérabilité ; extraction du butin
- [x] Rendu provisoire, caméra bornée, clavier (flèches, ZQSD/WASD), pavé tactile, pression courte / maintien
- [x] Grotte de démonstration 32 × 40 (`data/levels/demo_01.json`)
- [x] 84 vérifications dans `tests/sim_check.gd`, dont le déterminisme sur 1 200 ticks ; `tests/ui_smoke.gd`
- [x] Essai par Gaël

## Phase 2

- [x] Redistribution du butin à la mort (valeur conservée, testée sur 3 000 ticks à 4 joueurs)
- [x] `CrystalRushMode` : chronomètre de 5 min, fin de partie, classement et départage
- [x] Supports : pose atomique, passage dessous, retrait par tout joueur, destruction
- [x] Dynamite : zone 3 × 3, réactions en chaîne, éboulements secondaires ; caisses de gadgets
- [x] Scarabée et papillon de cristal
- [x] Boutons Creuser / Étai / TNT avec compteurs, HUD (chrono, butin, classement), écran de résultats
- [x] Grotte de démonstration avec supports, caisses et créatures
- [x] 124 vérifications dans `tests/sim_check.gd`
- [ ] Essai sur téléphone (Gaël)

## Phase 3

- [x] `Pathfinder` : chemin le moins cher (Dijkstra) sur une carte de coûts par case
- [x] `BotController` Facile, Normal, Difficile : mêmes commandes qu'un humain, déterministes
- [x] Partie à 1–4 mineurs, humains ou bots, caméra sur P1, classement avec les noms
- [x] Menu principal provisoire (pseudo enregistré, salons grisés jusqu'à la phase 4) et écran « Hors ligne »
- [x] 142 vérifications dans `tests/sim_check.gd` (bots : déterminisme, points sécurisés, niveaux, temps de calcul) ; `tests/bot_match.gd`
- [ ] Essai par Gaël

## Phase 4

- [x] Autoload `Net` (client et serveur), vérification de version, salons à code de 4 lettres, hôte
- [x] `RoomMatch` (serveur, 20 ticks/s, bots joués par le serveur), `NetFrame` (1 octet par mineur), `NetSession` (rejeu)
- [x] Pression courte résolue par le serveur (`RemoteController`), commandes répétées contre la perte
- [x] Empreinte de l'état une fois par seconde, instantané complet en cas d'écart
- [x] Départ d'un joueur en cours de partie (butin redistribué), fin de partie et retour au salon
- [x] Écrans Créer un salon, Rejoindre par code, salon d'attente, Options avancées (serveur personnalisé)
- [x] `tests/net_check.gd` : serveur + 3 joueurs + 1 bot, 10 % de perte, écart forcé et départ
- [x] `tools/deploy_server.ps1` et `tools/server_install.sh` (port 7780)
- [ ] DNS `rockfall.coeffard.com` et déploiement sur le VPS (Gaël)
- [ ] Partie en ligne sur téléphones (Gaël)
