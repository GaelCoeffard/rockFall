# Rapport de fin de phase 4 — Réseau

*29 novembre 2026*

## Résumé

On peut créer un salon, le rejoindre avec son code à 4 lettres, y ajouter des bots, choisir la grotte et la durée,
puis jouer une Ruée en ligne à 4. Le serveur dédié, repris de VoltRiders, est le seul juge ; chaque téléphone
rejoue la partie à partir des commandes qu'il diffuse. Le tout fonctionne en local (serveur et joueurs sur la même
machine). Le serveur n'est pas encore déployé sur le VPS.

## Fichiers

Créés : `scripts/net/net.gd` (autoload `Net`), `net_frame.gd`, `room_match.gd`, `net_session.gd`,
`remote_controller.gd`, `scripts/ui/lobby_menu.gd`, `scripts/ui/advanced_menu.gd`, `tests/net_check.gd`,
`tools/deploy_server.ps1`, `tools/server_install.sh`, ce rapport.

Modifiés : `project.godot` (autoload `Net`, version 0.4.0), `game_simulation.gd` (départ d'un joueur, instantanés),
`miner.gd`, `creature.gd`, `charge.gd`, `spawn_system.gd`, `miner_input.gd` (bit « nouvel appui »),
`local_controller.gd` (`take_raw_input`), `game_screen.gd` (mode en ligne), `main.gd`, `main_menu.gd`, `ui_kit.gd`,
`tests/ui_smoke.gd`, README et docs.

## Lancer et tester

- Serveur local : `Godot_v4.7.2-stable_win64_console.exe --headless --path . -- --server`, puis dans le jeu
  *Options avancées* → adresse du PC.
- Test automatique : voir l'en-tête de `tests/net_check.gd`.

## Tests effectués

- `net_check.gd`, 1 serveur + 3 joueurs (pilotés par des bots côté téléphone) + 1 bot Difficile joué par le serveur,
  partie de 1 minute, **10 % des paquets perdus** :
  - les deux joueurs restés jusqu'au bout finissent avec exactement le même état (même empreinte, même classement) ;
  - un joueur quitte la partie au tick 200 : son départ est appliqué au même tick partout, son butin retombe ;
  - un joueur fausse volontairement sa copie au tick 300 : l'écart est détecté au tick 320 et corrigé par instantané ;
  - après la fin, le serveur ferme la partie et les joueurs reviennent au salon.
- `sim_check.gd` : 142 vérifications OK. `ui_smoke.gd` : menu, salon, partie, résultats.
- **Non effectué** : serveur sur le VPS, partie entre téléphones sur un vrai réseau.

## Décisions prises sans validation préalable

1. La pression courte (un appui = exactement une case) est résolue par le serveur : le téléphone signale chaque
   nouvel appui, le serveur garantit le pas. Sinon, avec le retard du réseau, un appui court faisait parfois 2 cases.
2. Pas de prédiction locale : le mineur bouge quand le serveur a validé le tick (retard ≈ ping + 50 à 100 ms),
   comme dans VoltRiders. À réévaluer après essai sur téléphone.
3. Un joueur qui quitte une partie disparaît (son butin retombe en cristaux) et reste au classement, marqué « parti ».
   Il n'est pas remplacé par un bot.
4. Le serveur ferme la partie 5 s après la fin ; les joueurs reviennent au salon avec le bouton « Salon ».
5. Partie possible seul dans un salon (avec ou sans bots). Pas de statistiques de joueur pour l'instant.
6. *Options avancées* permet de choisir un autre serveur (vide = `rockfall.coeffard.com`).

## Problèmes connus

- Le serveur officiel n'existe pas encore : il faut créer l'entrée DNS et lancer `tools/deploy_server.ps1`.
- Le retard des commandes en ligne peut gêner pour esquiver un rocher ; à mesurer sur téléphone.

## Prochaines étapes

Déploiement et essai en ligne, puis phase 5 : génération procédurale des grottes.

## Correction après essai (29/11, retour de Gaël) : le mineur continuait sur sa lancée en ligne

Mesuré avec `tests/net_latency.gd` (ping simulé de 80 ms) : 400 ms entre l'appui et le mouvement à l'écran,
et 1,25 case de trop en moyenne après avoir relâché. Causes et corrections :
1. **ENet jetait une partie des commandes** du téléphone (régulation de débit déclenchée par les variations de
   ping) : le serveur gardait l'ancienne direction. Régulation désactivée des deux côtés.
2. Le serveur mettait les commandes en file (jusqu'à 150 ms de retard) : il applique maintenant à chaque tick
   tout ce qui est arrivé, sans file.
3. Le téléphone n'envoyait qu'une commande toutes les 50 ms : un appui ou un relâchement part maintenant à l'image.
4. Réserve de ticks réduite côté téléphone (2 au lieu de 4).
5. **Prédiction locale** : le mineur du joueur obéit à l'écran sans attendre le serveur (voir `ARCHITECTURE.md`).
6. Corrigé au passage : l'historique des commandes pouvait être modifié après envoi dans les tests avec retard.

Résultat, ping simulé de 0 à 200 ms : le mineur réagit en 7 ms, chaque appui court fait exactement une case,
et il s'arrête exactement là où il était à l'écran au moment du relâchement (0 case de trop sur 8 essais à chaque
ping). Il reste parfois un petit recul d'une fraction de case quand on relâche pile au début d'un pas.
`Net.PROTOCOL_VERSION` passe à 2 : **il faut redéployer le serveur** (`tools/deploy_server.ps1`).

## Correction après essai (29/11, retour de Gaël) : animation saccadée en ligne

Mesuré avec `tests/net_latency.gd` (vitesse du mineur à l'écran, image par image) : 27 % des images irrégulières
en ligne. Causes et corrections :
1. **Décalage d'un tick dans l'interpolation** des mineurs et des créatures (`WorldRenderer`) : à chaque case, le
   mineur sautait d'un quart de case puis s'arrêtait 50 ms. Le défaut existait aussi hors ligne, moins visible ;
   la prédiction en ligne l'accentuait.
2. L'affichage en ligne avançait au rythme d'arrivée des paquets. Il suit maintenant une horloge locale régulière,
   recalée en douceur sur le serveur.

Résultat : 0 % d'images irrégulières, avec un ping simulé de 30, 80 ou 200 ms, irrégulier (± 10 à 50 ms).
