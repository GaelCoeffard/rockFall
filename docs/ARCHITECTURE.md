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
| `scripts/world/level_data.gd` | `LevelData` : lecture des niveaux JSON (`docs/LEVEL_FORMAT.md`) et des grottes générées (`gen:…`) |
| `scripts/generation/level_generator.gd` | `LevelGenerator` : grotte procédurale à partir d'une graine, préréglages |
| `scripts/generation/level_validator.gd` | `LevelValidator` : contraintes du CdC §13 (départs, extractions, équité, stabilité) |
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
| `scripts/simulation/magma_system.gd` | Magma : propagation (tirage DetRng), victimes, refroidissement en émeraudes, durcissement en rochers |
| `scripts/game_modes/game_mode.gd`, `crystal_rush_mode.gd` | Règles du mode : chronomètre, fin, classement ; `GameMode.create(id)` |
| `scripts/game_modes/extraction_race_mode.gd`, `survival_mode.gd`, `expedition_mode.gd`, `adventure_mode.gd` | Phase 8 : Course, Survie (secousses), Expédition, Aventure (sortie, étoiles) |
| `scripts/core/adventure.gd` | Progression de l'Aventure (étoiles par niveau, dans `user://prefs.cfg`) |
| `scripts/rendering/looks.gd`, `gadget_art.gd` | Chapeaux (personnalisation) ; dessins en code des gadgets, de la caisse mystère, de la sortie, de la taupe |
| `scripts/ui/adventure_menu.gd`, `looks_menu.gd`, `star_row.gd` | Écrans Aventure et « Mon mineur », étoiles |
| `scripts/input/miner_controller.gd`, `local_controller.gd` | Contrôleurs ; joueur local (clavier, pression courte / maintien) |
| `scripts/input/touch_pad.gd`, `action_button.gd` | Pavé directionnel et boutons d'action tactiles |
| `scripts/rendering/world_renderer.gd` | Rendu provisoire, interpolation, petits effets |
| `scripts/ai/pathfinder.gd` | `Pathfinder` : chemin le moins cher sur une carte de coûts (Dijkstra, tas binaire) |
| `scripts/ai/bot_controller.gd` | `BotController` : bots Facile / Normal / Difficile, mêmes `MinerInput` qu'un humain |
| `scripts/core/prefs.gd` | `Prefs` : pseudo et derniers réglages, dans `user://prefs.cfg` |
| `scripts/ui/game_screen.gd` | Écran de jeu : assemble session, contrôleurs (humain, bots), rendu, caméra sur P1, HUD, résultats |
| `scripts/ui/main_menu.gd`, `offline_menu.gd`, `ui_kit.gd` | Menu principal et écran Hors ligne provisoires, construits en code |
| `scripts/rendering/art_set.gd` | Textures de la direction artistique (`assets/sprites`, vignettes de 128 px) |
| `scripts/rendering/light_rig.gd` | Éclairage 2D : ambiance (`CanvasModulate`), lampes des casques, lueurs des cristaux, du magma et des extractions |
| `scripts/ui/hud_bar.gd` | Bandeau du haut : butin, score sécurisé, chronomètre, cartes du classement |
| `scripts/main.gd` | Enchaîne les écrans (menu → Hors ligne → partie → menu) |

## Ordre d'un tick (`GameSimulation.step`)

1. `MovementSystem` : commandes des mineurs, priorité tournante (`tick % nombre de mineurs`) ; pour chacun, l'action (`GadgetSystem.use`) puis le déplacement (creuser, collecter, pousser, ramasser, sécuriser)
2. `GadgetSystem.step` : mèches, explosions et réactions en chaîne
3. `GravitySystem` : balayage bas → haut, gauche → droite, un déplacement par objet et par tick (`GridWorld.moved_tick`) ; écrase mineurs et créatures
4. `CreatureSystem` : déplacements, contact avec les mineurs
5. `MagmaSystem` : tous les `magma_check_ticks`, propagation, victimes, refroidissement ou durcissement
   puis `MagicWallSystem.step` : fin d'activité des murs magiques (ils deviennent des murs standard). Le passage
   d'un objet à travers un mur magique est fait par `GravitySystem` (`MagicWallSystem.pass_through`) ; l'état
   commun des murs magiques est `GameSimulation.magic_wall_end`, inclus dans l'instantané et l'empreinte.
6. `SpawnSystem` : réapparition, fin d'invulnérabilité
7. `GameMode.step` : règles du mode (secousses de la Survie, ouverture de la sortie de l'Aventure), fin de partie

## Modes de jeu (phase 8)

Le mode vient des options de la simulation (`mode_id`, `quota`, `lives`, `bonus`, remplies par
`LevelData.sim_options`) : `GameMode.create(mode_id)` puis `mode.setup(sim)` (valeurs par défaut du mode). Un mode
ne garde aucun état propre : tout ce qu'il décide se lit dans la simulation (mineurs `out`/`out_tick`, `exit_open`,
tick), qui est déjà dans le hash et les instantanés. Le rejeu en ligne marche donc sans changement pour tous les
modes. Vies limitées (`lives` > 0) : `SpawnSystem.kill` élimine le mineur à sa dernière vie.
L'écran lit `mode.objective_text()` (ligne sous le bandeau) et `mode.result()` (titre, sous-titre, étoiles).

## Gadgets spéciaux (phase 8)

Action `MinerInput.Action.SPECIAL` (= 4) : le bit 6 de l'octet de commande porte le bit fort de l'action. La caisse
mystère tire le gadget avec `sim.rng` au moment du ramassage (même tirage partout). `Miner.special` (porté),
`Miner.shield` (ticks de bouclier, qui fixe aussi `invulnerable`).

Cycle d'un objet soumis à la gravité : `IDLE` → `PENDING_FALL` / `PENDING_ROLL_*` (délai de grâce) → `FALLING` → `IDLE`.

## Bots

Un `BotController` est un contrôleur comme un autre : à chaque tick il lit la simulation et renvoie un `MinerInput`,
sans jamais modifier le monde. Il recalcule sa cible à intervalle régulier (8 à 30 ticks selon le niveau), à
l'arrivée ou s'il est bloqué : il construit une carte de coûts (terre plus chère que le vide, rochers et murs
infranchissables, cases sous un objet, colonnes de chute, abords des créatures et des dynamites plus chères),
lance un seul Dijkstra depuis sa case, puis choisit la meilleure cible atteignable. Son hasard vient de son propre
`DetRng` : sur le serveur (phase 4), les bots joueront exactement comme hors ligne. Coût mesuré : environ 1,8 ms
par tick pour 4 bots sur une grotte 32 × 40 (tick de 50 ms).

## Génération des grottes

`LevelGenerator` (`scripts/generation/`) produit une grotte au format texte des niveaux manuels, avec `DetRng` et
des entiers uniquement : même graine, même grotte sur toutes les machines. `LevelData.load_world(niveau, graine)`
reconnaît les identifiants `gen:<préréglage>` et garde la dernière grotte en mémoire (en ligne, le téléphone en
construit deux copies). La graine est celle de la partie (`config.seed`, `RoomMatch.settings.seed`) ; hors ligne,
« Rejouer » garde la grotte et « Nouvelle grotte » change de graine.

Équité par construction : départs dans les 4 coins en miroir, extractions à égale distance, cristaux ordinaires,
caisses et zones riches placés dans le quart de P1 puis reportés en miroir (rochers, galeries et murs restent
tirés au hasard). `LevelValidator` vérifie ensuite les contraintes du CdC §13 (voir `docs/LEVEL_FORMAT.md`) ;
une grotte refusée est regénérée avec une graine dérivée (`LevelGenerator._mix`). Environ 20 ms par essai sur PC,
2 essais en moyenne. `tests/gen_check.gd` contrôle validité, déterminisme et stabilité (avec la vraie simulation).

## Réseau

Serveur dédié Godot headless (ENet/UDP, port 7780, `rockfall.coeffard.com`), seul juge, repris de VoltRiders.

| Fichier | Rôle |
|---|---|
| `scripts/net/net.gd` | Autoload `Net` : client et serveur, vérification de version (`PROTOCOL_VERSION`), salons, RPC |
| `scripts/net/room_match.gd` | Serveur : partie d'un salon, 20 ticks/s, contrôleurs (joueurs distants, bots), historique |
| `scripts/net/remote_controller.gd` | Serveur : commandes reçues d'un téléphone, pression courte, rafales |
| `scripts/net/net_frame.gd` | Format d'un tick : 1 octet de commande par mineur, départs, empreinte |
| `scripts/net/net_session.gd` | Téléphone : envoie la commande, rejoue les ticks reçus, corrige par instantané |

Déroulement d'un tick en ligne :
1. Le téléphone envoie sa commande brute (`LocalController.take_raw_input`, 1 octet, avec un bit « nouvel appui »)
   dès qu'elle change, et au moins une fois par tick, avec le tick où sa prédiction l'applique (« tick visé ») ;
   chaque paquet répète les 8 dernières.
2. Le serveur applique chaque commande à son tick visé (elle attend jusqu'à 10 ticks s'il le faut ; en retard,
   elle part au tick suivant). À chaque tick, il prend toutes les commandes dont le tick est venu (la plus récente
   fixe la direction, aucun appui ni action n'est perdu), résout la pression courte avec l'état exact du mineur
   (`RemoteController`), demande leur commande aux bots, applique les départs, fait avancer `GameSimulation`, et
   diffuse le tick (les 5 derniers dans chaque paquet). Le paquet de chaque joueur se termine par un accusé :
   numéro de sa dernière commande appliquée, de la dernière reçue, et tick de réception de celle-ci.
3. Le téléphone rejoue les ticks dans l'ordre sur sa copie confirmée (`NetSession.confirmed`) dès leur arrivée ;
   un tick manquant est redemandé.
4. **Prédiction** : l'écran montre une autre copie (`NetSession.sim`), recalculée depuis la copie confirmée à chaque
   tick reçu et à chaque nouvelle commande, et avancée jusqu'au tick où le serveur appliquera la commande envoyée
   maintenant (dernier tick reçu + ping + 1 + une marge égale au pire retard d'arrivée mesuré sur les 3 dernières
   secondes). Seules les commandes que l'accusé ne donne pas encore pour appliquées y sont rejouées. Comme le
   serveur applique les commandes au tick même où la prédiction les a placées, l'écran n'a presque jamais rien à
   recaler. Le mineur du joueur réagit donc immédiatement ; les autres mineurs y gardent leur dernière direction
   connue.
   Le temps affiché suit une horloge locale régulière (`NetSession.clock`), à peine accélérée ou ralentie
   (±12 % au plus) pour rester calée sur ce tick visé : l'animation ne dépend pas du rythme d'arrivée des paquets.
5. Une fois par seconde, le tick porte une empreinte de l'état (32 bits du MD5 de `state_hash`). En cas d'écart,
   le téléphone demande un instantané (`GameSimulation.export_state`, quelques Ko) et le charge.

Les ids des joueurs humains sont les ids réseau (> 0), ceux des bots sont négatifs. Toute modification des règles
partagées ou des RPC impose d'incrémenter `Net.PROTOCOL_VERSION` et de redéployer le serveur.

Régulation ENet désactivée (`Net._no_throttle`) : sinon ENet jette des paquets « non fiables » dès que le ping
varie, et des commandes se perdaient par rafales.

## Autoloads

`Net` (réseau). Prévu : `Music` (phase 6).

## Niveaux prédéfinis

- `LevelData` : `series_list()`, `series_files()`, `menu_entries()` (grottes générées, puis une entrée
  `series:<id>` par série, puis les autres fichiers), `resolve(entrée, difficulté)` donne le chemin du niveau,
  `sim_options(niveau, graine, durée)` ajoute les `rules` du niveau aux options de la simulation.
- `tools/build_series.gd` dessine les 8 séries (quart haut-gauche, miroir, tassement) et les valide.
- `tests/series_check.gd` : validateur, 5 s sans commande (rien ne bouge, personne ne meurt), puis une partie
  entre bots par niveau.
- En ligne : le chemin du niveau circule, les `rules` sont lues des deux côtés ; protocole 5.
