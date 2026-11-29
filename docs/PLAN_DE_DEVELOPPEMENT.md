# RockFall — Plan de développement

*Version 2 — 29 novembre 2026. Établi à partir du cahier des charges (CdC), de la maquette graphique (inspiration) et de l'analyse de BlockFight, HyperRoll et VoltRiders.*

**Changements de la v2** : rendu tranché (2D peinte + éclairage 2D), architecture réseau et outillage alignés sur VoltRiders, Godot 4.7.2 confirmé, maquette traitée comme une inspiration et non une spécification.

Ce document répond à la §25 du CdC : analyse, architecture proposée, ambiguïtés et risques, décisions à valider, découpage de la phase 1. Il reprend les 8 phases de la §24 en leur ajoutant des jalons, des critères de sortie et des priorités. **Aucune ligne de code n'est écrite avant validation de l'architecture (§5 de ce document).**

---

## 1. Synthèse

- **Jeu** : mineurs sur une grille 2D en coupe verticale ; creuser, collecter, pousser des rochers, utiliser l'environnement (éboulements, supports, dynamite, créatures) contre les adversaires. Jeu original : aucun nom, personnage ni asset de Boulder Dash.
- **Cible** : Android en priorité (portrait, renderer Mobile, 60 FPS milieu de gamme), Windows pour le développement.
- **Moteur** : Godot 4.7.2, GDScript typé ; serveur dédié Godot headless sur VPS Ubuntu.
- **Joueurs** : 1 à 4, humains ou bots ; tout fonctionne hors ligne en solo ou contre des bots.
- **Mode prioritaire** : *Ruée vers les cristaux* (5 min, grotte 40×40, butin transporté / sécurisé, 2 à 4 extractions, vies illimitées).
- **Principe directeur** : une seule simulation déterministe, indépendante du rendu, partagée par le hors-ligne, le serveur et les tests.

## 2. La maquette, source d'inspiration

La maquette donne le ton graphique (cartoon chaleureux, terre orange en relief, rochers gris facettés, cristaux lumineux, galeries sombres, mineurs à casque lumineux) et une idée de l'interface (bandeau chrono + cartes joueurs en haut, joystick à gauche, boutons gadgets avec compteur à droite). Elle n'est **pas** une spécification : en cas d'écart, le CdC prime (pas de cœurs ni de quota en Ruée, bouton Interaction présent, largeur de caméra réglable).

---

## 3. Architecture technique proposée

### 3.1 Rendu : 2D peinte avec éclairage 2D (décidé)

**Recommandation : 2D.** C'est à la fois le plus simple à gérer et ce qui donnera le plus beau résultat pour un développeur seul.

- **Le plus simple** : chaque élément est une image dans un atlas. Changer un visuel revient à remplacer un PNG, sans modèle, matériau ni réglage d'éclairage 3D. Le terrain est un `TileMapLayer` avec *terrain sets* (auto-raccords) : les bords de terre se dessinent tout seuls après chaque creusement. Les objets mobiles (rochers, cristaux, mineurs, créatures) sont des sprites réutilisés (pool).
- **Le plus beau** : le style de la maquette est une illustration peinte ; la 2D le reproduit fidèlement, alors que la 3D demanderait un gros travail de modélisation et de shading pour s'en approcher. Le relief et l'ambiance viennent de trois effets peu coûteux : un `CanvasModulate` qui assombrit la grotte, quelques `PointLight2D` (lampes des casques, cristaux rares, sortie) avec des *normal maps* sur la terre et les rochers pour un vrai relief éclairé, et des halos additifs pour les autres cristaux.
- **Performances Android** : la 2D se regroupe en très peu d'appels de dessin ; seules les cases modifiées sont mises à jour.
- **Production des images** :
  - Décor (terre, murs, briques, fond de galerie) et cristaux : images 2D peintes (générées puis retouchées), comme les fonds de tes jeux précédents.
  - Mineurs, créatures, rochers et gadgets animés : modèles 3D rendus en planches de sprites par un outil dérivé de `tools/bake_sprites.gd` de BlockFight (4 couleurs de casque obtenues par teinte d'un seul sprite). Si les modèles 3D sont trop longs à obtenir, sprites 2D dessinés à la place.
- **Plan B** : la simulation ignore tout du rendu ; une vue 3D pourrait remplacer `WorldRenderer` plus tard sans toucher aux règles.

### 3.2 Simulation déterministe

Même principe que `MatchSim` de VoltRiders : un `RefCounted` sans nœud, piloté uniquement par des commandes, qui tourne à l'identique sur le téléphone et sur le serveur.

- **Tick logique fixe** : 20 Hz (50 ms), configurable dans `GameConfig`. Le mineur avance d'une case tous les 4 ticks (5 cases/s). Les rochers tombent d'une case par tick de gravité (cadence configurable, par ex. tous les 2 ticks). Une `GameSession` (comme celle de VoltRiders) fait avancer la simulation à pas fixe et fournit l'`alpha` d'interpolation au rendu.
- **Aucune physique Godot**, aucun `float` dans la logique : entiers uniquement, générateur pseudo-aléatoire maison (PCG32 ou xorshift) initialisé par la graine de la partie. La grille étant entière, il n'y a même pas d'écart d'arrondi entre appareils, contrairement à VoltRiders.
- **Grille** : un tableau `PackedByteArray` par couche, indexé `y * width + x` : terrain, objet physique, structure/gadget, effets temporaires ; les entités mobiles (mineurs, créatures) sont dans une liste à part avec leur case.
- **États explicites** des objets physiques : `IDLE`, `PENDING_FALL` (délai de grâce après disparition du soutien), `FALLING`, `ROLLING`.
- **Commande d'un tick** (`MinerInput`, sur le modèle de `RiderInput`) : direction maintenue (0–4) + action (aucune, interaction, support, dynamite), encodée sur 1 octet.
- **Ordre de tick stable** :
  1. Application des commandes (priorité tournante entre joueurs à chaque tick, pour l'équité)
  2. Déplacements et actions des joueurs (creuser, pousser, collecter, poser/retirer un support)
  3. Gadgets (comptes à rebours de dynamite)
  4. Explosions et réactions en chaîne
  5. Gravité et roulement (balayage de bas en haut, gauche à droite ; un objet ne bouge qu'une fois par tick)
  6. Créatures
  7. Collisions mortelles, mort, redistribution du butin
  8. Extraction, réapparition, invulnérabilité
  9. Règles du mode (chrono, fin de partie)
- **Événements** (`events`, comme dans `MatchSim`) : `dig`, `rock_fell`, `crystal_collected`, `player_died`, `explosion`… consommés par le rendu, l'audio et le comptage des statistiques.
- **Reproductibilité** : `état + commandes ⇒ même résultat`. Un hash de l'état par tick sert aux tests et à la détection de désynchronisation. Les parties peuvent être rejouées depuis la graine et les commandes.

### 3.3 Composants

Les noms reprennent la §19 du CdC, regroupés pour éviter la surarchitecture, et suivent les conventions de VoltRiders :

| Couche | Composants | Équivalent VoltRiders |
|---|---|---|
| Données | `GameConfig` (constantes), `LevelData` (JSON), `CellType`, `MinerInput` | `config.gd`, `rider_input.gd` |
| Simulation (`RefCounted`, sans nœud) | `GameSimulation`, `GridWorld`, `MovementSystem`, `GravitySystem`, `GadgetSystem` (+ explosions), `CreatureSystem`, `LootSystem` (+ réapparition), `GameMode` → `CrystalRushMode` | `match_sim.gd`, `occupancy_grid.gd` |
| Boucle | `GameSession` (pas fixe, interpolation) | `game_session.gd` |
| Contrôleurs | `MinerController` → `LocalController`, `BotController` (A* pondéré), `RemoteController` | `scripts/control/` |
| Génération | `LevelGenerator`, `LevelValidator` | `track_generator.gd` (HyperRoll) |
| Rendu | `WorldRenderer`, `EntityViews`, `FxPlayer`, `HudController` | `scripts/view/` |
| Réseau | `Net` (autoload client **et** serveur), `RoomMatch`, `NetFrame`, `NetSession` | `scripts/net/` |
| Profil | code joueur, statistiques, succès | `scripts/profile/` (repris tel quel) |
| Interface | menus construits en code, kit d'UI commun | `scripts/ui/` |

Règles : la simulation émet des événements sans jamais appeler le rendu ; l'affichage lit l'état et interpole. Autoloads : `Net` et `Music` (comme VoltRiders), éventuellement `Sound`. Arborescence conforme à la §19.

### 3.4 Multijoueur : architecture de VoltRiders

RockFall reprend l'architecture réseau de **VoltRiders**, qui est la plus proche (simulation partagée, interactions fortes entre joueurs, bots joués par le serveur). BlockFight et HyperRoll laissent chaque téléphone simuler sa partie, ce qui ne convient pas ici : les mineurs partagent la même grotte et s'y piègent mutuellement.

- **Serveur dédié Godot** headless sur le VPS OVH, ENet/UDP, **port 7780** (7777 BlockFight, 7778 HyperRoll, 7779 VoltRiders), domaine `rockfall.coeffard.com`. Le serveur est **seul juge** de la partie.
- Chaque téléphone envoie sa `MinerInput` à chaque tick (20/s) en répétant ses 8 dernières commandes : un paquet perdu ne fait pas perdre un déplacement.
- Le serveur (`RoomMatch`) fait tourner `GameSimulation` (bots compris) et diffuse à chaque tick un `NetFrame` : la commande appliquée à chaque mineur, les morts décidées par le serveur et, régulièrement, le hash de l'état. Chaque paquet répète les 5 derniers ticks ; le téléphone redemande les ticks manquants (historique côté serveur).
- Chaque téléphone rejoue les ticks sur sa copie de la simulation (mode *replica*, `NetSession`) : l'affichage est identique au hors-ligne. En cas d'écart de hash, le serveur envoie un **instantané complet** de la grille (nouveau par rapport à VoltRiders, utile car la grotte change beaucoup).
- Salons privés à **code de 4 lettres**, places P1–P4 dans l'ordre d'arrivée, l'hôte ajoute/retire les bots et règle la partie, changement d'hôte s'il part, `PROTOCOL_VERSION` vérifié à la connexion.
- **Profil, statistiques et succès** repris de VoltRiders/BlockFight : le serveur compte en ligne, le téléphone compte hors ligne puis envoie à la connexion suivante.
- Ressenti : à 5 cases/s, un aller-retour de 30–80 ms est peu visible. Si besoin, prédiction du seul mineur local ensuite.
- Volume : environ 10 octets par tick et par joueur, soit quelques centaines d'octets par seconde.
- **Déploiement** : `tools/deploy_server.ps1` + `tools/server_install.sh` adaptés de VoltRiders (export preset Linux, hôte SSH `OVH-Godot`, `/opt/games/rockfall`, profils dans `/var/lib/games/rockfall`, service systemd `rockfall`, utilisateur `godot-server`, UDP 7780 ouvert dans `ufw` et le pare-feu OVH, enregistrement DNS A `rockfall`).

### 3.5 Tests

Comme dans VoltRiders, des scripts de test headless sans dépendance externe :

- `tests/sim_check.gd` : tests unitaires et **tests de scénario** (mini-grille en texte ASCII, suite de commandes, état attendu après N ticks), couvrant la liste de la §23.
- Test de **déterminisme** : deux exécutions avec la même graine et les mêmes commandes donnent le même hash à chaque tick.
- `tests/net_check.gd` : serveur local + deux « téléphones » pilotés par des bots, avec perte de paquets simulée ; les deux récits de partie doivent être identiques.
- `tests/ui_smoke.gd` : lance menu et partie, prend des captures.
- Lancement : `Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/sim_check.gd`.

---

## 4. Phases, jalons et priorités

Chaque phase se termine par une version exécutable, un rapport de fin de phase (§25 du CdC) et la mise à jour de README.md, ARCHITECTURE.md, GAME_DESIGN.md et ROADMAP.md. Durées indicatives pour un développeur indépendant assisté par IA, à temps partiel.

Priorités : **P0** indispensable au jeu, **P1** nécessaire à la sortie, **P2** après validation du jeu principal.

| # | Phase | Priorité | Jalon (critère de sortie) | Durée indicative |
|---|---|---|---|---|
| 0 | Cadrage et socle | P0 | Projet Godot 4.7.2 créé dans `rockFall`, kit d'UI / profil / musique repris de VoltRiders, `sim_check.gd` qui tourne en headless, export Android de test installé sur un téléphone | 2–4 jours |
| 1 | Prototype de simulation | P0 | **J1 « Ça creuse, ça tombe »** : grotte fixe jouable au clavier et au tactile basique, toutes les règles de la grille testées | 2–3 semaines |
| 2 | Gameplay principal | P0 | **J2 « Une partie complète en solo »** : Ruée de 5 min avec butin, extractions, supports, dynamite, scarabée et papillon, écran de résultats | 2–3 semaines |
| 3 | Multijoueur local simulé | P0 | **J3 « Ruée hors ligne contre 3 bots »** : 4 mineurs, conflits résolus, bots 3 niveaux, classement | 2–3 semaines |
| 4 | Réseau | P0 | **J4 « Partie en ligne à 4 »** : serveur sur VPS, salons par code, déconnexions, tests multiclients | 2–3 semaines |
| 5 | Génération procédurale | P1 | **J5 « Grottes infinies »** : générateur à graine, validateur, format JSON documenté | 1–2 semaines |
| 6 | Direction artistique | P1 | **J6 « Ressemble à la maquette »** : assets définitifs, animations, particules, interface, audio | 4–6 semaines |
| 7 | Finalisation Android | P1 | **J7 « Release candidate »** : tactile final, résolutions, 60 FPS mesurés, réglages, export signé, tests sur appareils réels | 2 semaines |
| 8 | Extensions | P2 | Aventure solo, autres modes, gadgets et créatures supplémentaires, personnalisation | selon validation |

### Ajustements proposés à l'ordre de la §24

1. **Phase 0 ajoutée** : vérifier dès le départ la chaîne Godot → APK → téléphone et le lancement headless des tests. C'est peu coûteux et cela évite une mauvaise surprise en phase 7.
2. **Contrôles tactiles minimalistes dès la phase 1** (pavé directionnel provisoire) : le jeu cible Android en priorité, le ressenti des déplacements case par case doit être validé au doigt tôt.
3. **Graphismes provisoires mais lisibles** dès la phase 1 (formes et couleurs distinctes, palette des joueurs) ; la phase 6 reste la phase des assets définitifs. Une **tranche verticale artistique** (une scène de 10×10 au rendu final : terre, rocher, 2 cristaux, un mineur, éclairage 2D) peut être produite en parallèle de la phase 3 pour fixer le style tôt.
4. La génération procédurale (phase 5) peut, si besoin, passer avant le réseau : elle est indépendante et rend les tests des bots plus riches. L'ordre du CdC est conservé par défaut.

### Détail des phases

**Phase 1 — Prototype de simulation** (découpage fin au §7)
Grille et couches, chargement d'une grotte de démonstration JSON fixe, déplacement case par case avec interpolation, maintien / pression courte, creusement, collecte, poussée horizontale, gravité avec délai de grâce, roulement déterministe, mort par rocher en chute, réapparition avec invulnérabilité, caméra de base, rendu provisoire, tests.

**Phase 2 — Gameplay principal**
`CrystalRushMode` : butin transporté / sécurisé, extractions, redistribution du butin à la mort sans duplication, chronomètre, fin de partie et départage. Support en bois (pose atomique, retrait, destruction), dynamite (3×3, chaînes, éboulements secondaires), gadgets ramassables, scarabée (suivi de mur), papillon de cristal (transformation en cristaux). HUD fonctionnel, écran de résultats.

**Phase 3 — Multijoueur local simulé**
4 mineurs, résolution des conflits simultanés (même case visée, poussée d'un même rocher, mineurs face à face), règle anti-blocage. `BotController` : A* pondéré, recalcul sur événement, niveaux Facile / Normal / Difficile. Classement en direct, écran *Hors ligne* (mode, grotte, bots, durée), menu principal provisoire.

**Phase 4 — Réseau**
Adaptation de `net.gd`, `room_match.gd`, `net_frame.gd`, `net_session.gd` et `remote_controller.gd` de VoltRiders : commandes par tick, `NetFrame`, hash + instantanés, salons à code, bots serveur, déconnexions. Écrans salon et options avancées repris de VoltRiders. Déploiement sur le VPS (port 7780, DNS `rockfall`), `net_check.gd` avec perte de paquets. Comme la base existe déjà, cette phase devrait être plus courte que prévu (2–3 semaines).

**Phase 5 — Génération procédurale**
`LevelGenerator` paramétrable par graine, `LevelValidator` (départs sûrs et équitables, extraction accessible par joueur, chemins alternatifs, zones riches plus dangereuses), rejet et regénération, format JSON documenté dans `docs/`.

**Phase 6 — Direction artistique**
Atlas de tuiles avec *terrain sets* et *normal maps*, éclairage 2D (lampes des casques, cristaux), outil de rendu de sprites dérivé de `bake_sprites.gd`, rochers et cristaux (forme distincte par type), mineurs animés aux 4 couleurs, créatures, effets (poussière, éclat de collecte, éboulement, explosion), interface conforme à la maquette, musique et effets sonores, bus Music / SFX / UI.

**Phase 7 — Finalisation Android**
Contrôles tactiles finaux et multitouch, tailles réglables, vibrations, adaptation des résolutions et zones sûres (encoches), profilage et option 30 FPS, réglages complets, export signé, tests sur au moins deux téléphones de gamme différente.

---

## 5. Décisions

| # | Décision | État |
|---|---|---|
| D1 | Rendu 2D peint + `TileMapLayer` + éclairage 2D, sprites animés rendus depuis la 3D | **Recommandé**, à confirmer |
| D2 | Tick fixe 20 Hz, mineur à 1 case / 4 ticks | Proposé |
| D3 | Architecture réseau de VoltRiders (serveur autoritaire, commandes par tick, réplique), port 7780 | **Aligné** |
| D4 | Godot 4.7.2 (`C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe`), même version pour le serveur | **Validé** |
| D5 | Tests en scripts headless maison, comme VoltRiders (pas de GUT) | Aligné |
| D6 | Phase 0, tactile minimal en phase 1, tranche verticale artistique en parallèle de la phase 3 | Proposé |
| D7 | Dépôt Git pour `rockFall` (comme les autres jeux) | Proposé |

## 6. Ambiguïtés à lever

1. **Sortie ou extractions ?** La §9 dit « sortir du niveau avant la fin du temps », mais le score se sécurise aux points d'extraction. Proposition : en Ruée, pas d'obligation de sortie ; les extractions suffisent. La sortie à quota est propre à l'Aventure.
2. **Mineur sous un rocher** : un mineur qui creuse sous un rocher immobile le retient-il tant qu'il reste dessous ? Proposition : oui, le rocher ne commence sa chute (après le délai de grâce) que lorsque la case se libère.
3. **Gravité des cristaux** : proposition : oui pour les cristaux « libres » (redistribués, papillon), non pour ceux posés dans la terre.
4. **Deux mineurs visant la même case au même tick** : priorité tournante par tick (équitable et déterministe).
5. **Poussée simultanée** d'un même rocher par deux mineurs opposés : aucun ne pousse.
6. **Dynamite** : élimine aussi le poseur (comme la bombe de VoltRiders) ? Cristaux pris dans l'explosion laissés sur place ?
7. **Départage** : « temps auquel le score final a été atteint » — le plus tôt gagne, à confirmer.
8. **Largeur de caméra** : 13 cases au CdC ; proposition de 9 à 11 par défaut pour la lisibilité au doigt, réglable.

## 7. Risques principaux

| Risque | Impact | Parade |
|---|---|---|
| Désynchronisation réseau | Élevé | Déterminisme strict (entiers, PRNG maison, ordre stable), hash par tick, instantanés |
| Ressenti des déplacements au tactile | Élevé | Tactile dès la phase 1, tests sur téléphone à chaque jalon |
| Règles de grille ambiguës (cas limites) | Moyen | Tests de scénarios ASCII, GAME_DESIGN.md comme référence |
| Bots trop coûteux sur Android | Moyen | Recalcul A* sur événement, budget par tick, grille 40×40 |
| Production d'assets (temps) | Moyen | Choix 2D, tranche verticale précoce, atlas mutualisés |
| Ressemblance avec Boulder Dash | Moyen | Nom, personnages, créatures et visuels originaux ; ne réutiliser aucun asset ni niveau |
| Grotte très modifiée → désynchronisation plus coûteuse à corriger que dans VoltRiders | Moyen | Hash périodique + instantané complet de la grille |

---

## 8. Découpage de la phase 1 (prêt à démarrer après validation)

| Étape | Contenu | Tests |
|---|---|---|
| 1.1 | Projet Godot 4.7.2 dans `rockFall`, arborescence §19, `GameConfig` (vitesses, délais), réglages portrait / Mobile, preset Android repris de VoltRiders | `sim_check.gd` tourne en headless |
| 1.2 | `GridWorld` : couches, accès, sérialisation, hash ; chargement de `data/levels/demo_01.json` | lecture/écriture, hash stable |
| 1.3 | `MinerInput`, `GameSession`, `GameSimulation` (tick fixe, ordre stable, événements), PRNG à graine | déterminisme sur 1 000 ticks |
| 1.4 | `MovementSystem` : 4 directions, creuser, collecter, murs, poussée horizontale d'un seul rocher | creusement, collecte, poussée (cas valides et refusés) |
| 1.5 | `GravitySystem` : états, délai de grâce, chute, roulement avec priorité déterministe, pas de double déplacement | chute, roulement, mineur sous rocher immobile |
| 1.6 | Mort par rocher en chute, réapparition après délai, invulnérabilité | collision mortelle, réapparition |
| 1.7 | `WorldRenderer` provisoire (formes colorées), interpolation, caméra bornée | — |
| 1.8 | `InputController` : clavier (flèches, ZQSD/WASD, Espace) et pavé tactile provisoire ; maintien / pression courte | conversion entrées → commandes |
| 1.9 | Export Android de test, rapport de fin de phase, documentation | essai sur téléphone |

## 9. Documents à maintenir dans le dépôt

`README.md` (lancement, tests, réseau, déploiement, comme celui de VoltRiders), `ARCHITECTURE.md` (couches, ordre de tick, réseau), `GAME_DESIGN.md` (règles exactes, réponses aux ambiguïtés du §6), `ROADMAP.md` (phases et état des jalons).
