# RockFall — Architecture

Reprend l'architecture de VoltRiders (voir son README) adaptée à une grille. Détail et justification :
`docs/PLAN_DE_DEVELOPPEMENT.md` §3.

```
Contrôleurs (local, bot, réseau) --MinerInput--> GameSimulation (tick fixe 20 Hz) --état + événements--> rendu / HUD / audio
```

## Principes

1. La simulation est faite de `RefCounted`, sans nœud ni affichage. Elle ne dépend que des commandes `MinerInput` : même code, même résultat sur le téléphone et sur le serveur.
2. Logique entière uniquement (pas de `float`), générateur `DetRng` à graine, ordre de traitement stable.
3. Les bots sont des contrôleurs comme les autres ; ils lisent l'état et produisent des commandes.
4. L'affichage lit l'état, interpole entre deux ticks et réagit aux événements (`GameSimulation.events`) ; il ne modifie jamais la simulation.
5. Rendu 2D : provisoire (formes dessinées en code) jusqu'à la phase 6, puis `TileMapLayer` + sprites + éclairage 2D.

## Fichiers

| Fichier | Rôle |
|---|---|
| `scripts/core/game_config.gd` | `GameConfig` : tous les réglages (en ticks pour la simulation) |
| `scripts/core/det_rng.gd` | `DetRng` : aléatoire déterministe (xorshift32) |
| `scripts/core/game_session.gd` | `GameSession` : boucle à pas fixe, demande une commande à chaque contrôleur, `alpha` d'interpolation |
| `scripts/world/grid_world.gd` | `GridWorld` : couches de la grille (terrain, objet, état, minuteur, structure), chargement depuis le texte, hash |
| `scripts/world/level_data.gd` | `LevelData` : lecture des niveaux JSON (`docs/LEVEL_FORMAT.md`) |
| `scripts/simulation/cell.gd` | `Cell` : codes des couches, directions, valeurs des cristaux |
| `scripts/simulation/miner.gd`, `miner_input.gd` | État d'un mineur ; commande d'un tick (1 octet, prête pour le réseau) |
| `scripts/simulation/game_simulation.gd` | `GameSimulation` : orchestre le tick, événements, `state_hash()` |
| `scripts/simulation/movement_system.gd` | Déplacements, creusement, collecte, poussée |
| `scripts/simulation/gravity_system.gd` | Chute, délai de grâce, roulement |
| `scripts/simulation/spawn_system.gd` | Mort, réapparition, invulnérabilité |
| `scripts/simulation/loot_system.gd` | Collecte, sécurisation et redistribution du butin |
| `scripts/simulation/creature.gd`, `charge.gd` | État d'une créature ; charge de dynamite |
| `scripts/gadgets/gadget_system.gd` | Interaction, supports, dynamite, explosions en chaîne, caisses |
| `scripts/entities/creature_system.gd` | Scarabée et papillon : déplacement, contact, écrasement |
| `scripts/game_modes/game_mode.gd`, `crystal_rush_mode.gd` | Règles du mode : chronomètre, fin, classement |
| `scripts/input/miner_controller.gd`, `local_controller.gd` | Contrôleurs ; joueur local (clavier, pression courte / maintien) |
| `scripts/input/touch_pad.gd`, `action_button.gd` | Pavé directionnel et boutons d'action tactiles |
| `scripts/rendering/world_renderer.gd` | Rendu provisoire, interpolation, petits effets |
| `scripts/ai/pathfinder.gd` | `Pathfinder` : chemin le moins cher sur une carte de coûts (Dijkstra, tas binaire) |
| `scripts/ai/bot_controller.gd` | `BotController` : bots Facile / Normal / Difficile, mêmes `MinerInput` qu'un humain |
| `scripts/core/prefs.gd` | `Prefs` : pseudo et derniers réglages, dans `user://prefs.cfg` |
| `scripts/ui/game_screen.gd` | Écran de jeu : assemble session, contrôleurs (humain, bots), rendu, caméra sur P1, HUD, résultats |
| `scripts/ui/main_menu.gd`, `offline_menu.gd`, `ui_kit.gd` | Menu principal et écran Hors ligne provisoires, construits en code |
| `scripts/main.gd` | Enchaîne les écrans (menu → Hors ligne → partie → menu) |

## Ordre d'un tick (`GameSimulation.step`)

1. `MovementSystem` : commandes des mineurs, priorité tournante (`tick % nombre de mineurs`) ; pour chacun, l'action (`GadgetSystem.use`) puis le déplacement (creuser, collecter, pousser, ramasser, sécuriser)
2. `GadgetSystem.step` : mèches, explosions et réactions en chaîne
3. `GravitySystem` : balayage bas → haut, gauche → droite, un déplacement par objet et par tick (`GridWorld.moved_tick`) ; écrase mineurs et créatures
4. `CreatureSystem` : déplacements, contact avec les mineurs
5. `SpawnSystem` : réapparition, fin d'invulnérabilité
6. `GameMode.step` : chronomètre et fin de partie (`CrystalRushMode`)

Cycle d'un objet soumis à la gravité : `IDLE` → `PENDING_FALL` / `PENDING_ROLL_*` (délai de grâce) → `FALLING` → `IDLE`.

## Bots

Un `BotController` est un contrôleur comme un autre : à chaque tick il lit la simulation et renvoie un `MinerInput`,
sans jamais modifier le monde. Il recalcule sa cible à intervalle régulier (8 à 30 ticks selon le niveau), à
l'arrivée ou s'il est bloqué : il construit une carte de coûts (terre plus chère que le vide, rochers et murs
infranchissables, cases sous un objet, colonnes de chute, abords des créatures et des dynamites plus chères),
lance un seul Dijkstra depuis sa case, puis choisit la meilleure cible atteignable. Son hasard vient de son propre
`DetRng` : sur le serveur (phase 4), les bots joueront exactement comme hors ligne. Coût mesuré : environ 1,8 ms
par tick pour 4 bots sur une grotte 32 × 40 (tick de 50 ms).

## Réseau (phase 4)

Serveur dédié Godot headless (ENet/UDP, port 7780, `rockfall.coeffard.com`), seul juge. Les téléphones envoient leurs
commandes, le serveur diffuse à chaque tick les commandes appliquées (`NetFrame`) et un hash de l'état ; chaque
téléphone rejoue la partie sur sa copie de la simulation, et reçoit un instantané complet en cas d'écart.
Fichiers à reprendre de VoltRiders : `net.gd`, `room_match.gd`, `net_frame.gd`, `net_session.gd`, `remote_controller.gd`,
`tools/deploy_server.ps1`, `tools/server_install.sh`.

## Autoloads

Aucun pour l'instant. Prévus : `Net` (phase 4), `Music` (phase 6).
