# RockFall — Feuille de route

Détail : `docs/PLAN_DE_DEVELOPPEMENT.md` §4 et §8.

| # | Phase | Jalon | État |
|---|---|---|---|
| 0 | Cadrage et socle | Projet créé, tests headless, export Android de test | **Fait** |
| 1 | Prototype de simulation | J1 « Ça creuse, ça tombe » | **Fait**, voir `docs/rapports/phase_1.md` |
| 2 | Gameplay principal | J2 « Une partie complète en solo » | **Fait** (reste l'essai sur téléphone), voir `docs/rapports/phase_2.md` |
| 3 | Multijoueur local simulé | J3 « Ruée hors ligne contre 3 bots » | **Fait** (reste l'essai), voir `docs/rapports/phase_3.md` |
| 4 | Réseau | J4 « Partie en ligne à 4 » | **Fait**, voir `docs/rapports/phase_4.md` |
| 5 | Génération procédurale | J5 « Grottes infinies » | **Fait** (reste l'essai), voir `docs/rapports/phase_5.md` |
| 6 | Direction artistique | J6 « Ressemble à la maquette » | **Fait** (reste les effets sonores) |
| 7 | Finalisation Android | J7 « Release candidate » | **Fait** (reste le keystore et les essais sur 2 téléphones) |
| 8 | Extensions | Modes, Aventure, gadgets, créatures, personnalisation | **Fait** (reste l'essai), voir `docs/rapports/phase_8.md` |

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
- [x] Partie en ligne sur téléphones (Gaël), corrections de la prédiction après essai

## Phase 5

- [x] `LevelGenerator` : grotte à partir d'une graine, 3 préréglages (30 × 30, 40 × 40, 50 × 50), paramètres documentés
- [x] Départs en miroir dans les coins, extractions à égale distance, butin et caisses reportés en miroir par quart
- [x] Zones riches (une par quart) : cristaux précieux sous des rochers serrés
- [x] Tassement : rien ne tombe ni ne roule au départ ; créatures dans les galeries, loin des départs
- [x] `LevelValidator` (contraintes du CdC §13), rejet et regénération avec une graine dérivée
- [x] Menus Hors ligne et salon : grottes générées en tête de liste ; « Nouvelle grotte » après une partie hors ligne
- [x] En ligne : seule la graine circule (protocole 4)
- [x] `tools/generate_level.gd` (export JSON), `tests/gen_check.gd`, `bot_match.gd` sur grotte générée
- [ ] Essai par Gaël

## Niveaux prédéfinis et magma (après la phase 5)

- [x] Magma (`~`) : propagation déterministe, victimes, refroidissement, durcissement, dynamite, bots
- [x] Règles par niveau (`rules`)
- [x] 8 séries originales × 5 difficultés, validées (`tools/build_series.gd`, `tests/series_check.gd`)
- [x] Menus Hors ligne et salon : choix de la série et de la difficulté ; protocole 5
- [ ] Essai par Gaël

## Phase 6 — Direction artistique

Choix de Gaël (29/11) : 2D peinte cartoon, planches de sprites fournies par Gaël, un seul modèle de mineur en
4 couleurs, interface conforme à la maquette, sons fournis plus tard par Gaël.

- [x] Découpe des planches (`tools/art/art_cut.py`) : fond transparent, vignettes de 128 px dans `assets/sprites/`
- [x] Mineurs rouge, vert et jaune recolorés à partir du bleu
- [x] Tuiles (`tools/art/art_build.py`) : magma (planche dédiée, 16 vignettes), 5 cristaux (couleur et silhouette
      différentes), murs, mur fissuré, fond de grotte, caisses de supports et de dynamite
- [x] `ArtSet`, rendu par sprites dans `WorldRenderer` (option `art` de `GameScreen`), éclairage 2D `LightRig`
- [x] Scène test 10 × 10 : `scenes/tests/art_slice.tscn` (captures : `tests/art_shot.gd`)
- [x] Validation de la scène test par Gaël (grotte éclaircie à sa demande)
- [x] Nouveaux graphismes par défaut dans tout le jeu (option `art` = false pour le rendu provisoire)
- [x] Effets : terre qui s'effrite, gerbe d'étincelles à la collecte, poussière d'éboulement, braises du magma,
      explosion, éclats d'une créature détruite
- [x] Interface d'après la maquette : bandeau (`HudBar`), étiquettes P1–P4, pavé et boutons lumineux, menus
      (logo, fond de roche, boutons dorés), police Fredoka (OFL, `assets/fonts/OFL.txt`)
- [x] Bus audio Music / SFX / UI (`default_bus_layout.tres`)
- [x] Musiques de Gaël (`MusicPlayer`) : accueil dans les menus ; en partie, les 2 morceaux enchaînés en boucle, départ alterné à chaque niveau (tiré au hasard au premier)
- [ ] Effets sonores (fournis par Gaël)
- [ ] Normal maps (si le rendu le demande)

## Phase 7 — Finalisation Android

- [x] Écran Réglages (menu principal) : volumes Musique / Effets, commandes, vibrations, vue (9, 11 ou 13 cases),
      30 ou 60 img/s, éclairage 2D, compteur de performances ; enregistrés dans `user://prefs.cfg` (`Settings`)
- [x] Commandes : taille 70–140 % (boutons en colonne si l'écran est trop étroit), opacité, mode gaucher, pavé
      flottant ; multitouch vérifié (pavé + bouton, deux doigts)
- [x] Vibrations (`Haptics`) : collecte, butin sécurisé, mort, explosion proche, boutons ; permission VIBRATE
- [x] Zones sûres (`SafeArea`) : bandeau sous l'encoche, commandes au-dessus de la barre de gestes, menus ;
      essai sur PC avec `-- --safe-area=0,90,0,60`
- [x] Profilage : `tests/perf_check.gd` (60 img/s stables sur PC, grotte 50 × 50, 4 bots Difficile) ; compteur en jeu
- [x] Icône de l'application (`tools/art/make_icon.gd`, icône adaptative Android), version 0.7.0 (code 7)
- [x] `tools/android_release.ps1` : APK de débogage ou de publication signé, vérification de la signature,
      installation sur les téléphones branchés ; mot de passe jamais écrit dans le projet
- [x] `tests/touch_check.gd` (20 vérifications) ; fiche d'essai `docs/TESTS_ANDROID.md`
- [ ] Keystore de publication (Gaël)
- [ ] Essais sur deux téléphones de gamme différente (Gaël, voir `docs/TESTS_ANDROID.md`)

## Phase 8 — Extensions

- [x] Modes Course à l'extraction, Survie (secousses, vies), Expédition coopérative : hors ligne et en ligne (protocole 6)
- [x] Aventure solo : 15 niveaux en 3 chapitres, quota puis sortie, 3 vies, étoiles, progression enregistrée
- [x] Gadgets spéciaux (caisse mystère) : bouclier, foreuse, aimant, téléporteur ; bouton Gadget, touche G ; bots
- [x] Créatures : chasseur, taupe
- [x] Personnalisation : 6 chapeaux débloqués par les étoiles, vus en ligne
- [x] `tests/sim_check.gd` (189 vérifications), `tests/adventure_check.gd`, `tests/phase8_shots.gd`, `net_check` en Survie
- [x] Version 0.8.0 (code 8)
- [ ] Déployer le serveur en protocole 6 (Gaël)
- [ ] Essai par Gaël : modes, Aventure (niveaux 3, 7, 8, 9, 12 non réussis par le bot), chapeaux
- [ ] Graphismes définitifs des nouveautés (dessinées en code pour l'instant), effets sonores
