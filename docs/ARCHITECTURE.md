# RockFall — Architecture

Reprend l'architecture de VoltRiders (voir son README) adaptée à une grille. Détail et justification :
`docs/PLAN_DE_DEVELOPPEMENT.md` §3.

```
Contrôleurs (local, bot, réseau) --MinerInput--> GameSimulation (tick fixe 20 Hz) --état + événements--> rendu / HUD / audio
```

## Principes

1. La simulation (`scripts/simulation/`, `scripts/world/`…) est faite de `RefCounted`, sans nœud ni affichage. Elle ne dépend que des commandes `MinerInput` : même code, même résultat sur le téléphone et sur le serveur.
2. Logique entière uniquement (pas de `float`), générateur pseudo-aléatoire maison à graine, ordre de traitement stable.
3. Les bots sont des contrôleurs comme les autres ; ils lisent l'état et produisent des commandes.
4. L'affichage lit l'état, interpole entre deux ticks et réagit aux événements ; il ne modifie jamais la simulation.
5. Rendu 2D : `TileMapLayer` (terrain sets) pour le terrain, sprites réutilisés pour les objets mobiles, éclairage 2D.

## Ordre d'un tick

1. Commandes (priorité tournante entre joueurs)
2. Déplacements et actions des mineurs
3. Gadgets (mèches)
4. Explosions et réactions en chaîne
5. Gravité et roulement (bas → haut, gauche → droite, un déplacement par objet et par tick)
6. Créatures
7. Morts et redistribution du butin
8. Extraction, réapparition, invulnérabilité
9. Règles du mode

## Réseau (phase 4)

Serveur dédié Godot headless (ENet/UDP, port 7780, `rockfall.coeffard.com`), seul juge. Les téléphones envoient leurs
commandes, le serveur diffuse à chaque tick les commandes appliquées (`NetFrame`) et un hash de l'état ; chaque
téléphone rejoue la partie sur sa copie de la simulation, et reçoit un instantané complet en cas d'écart.
Fichiers repris de VoltRiders : `net.gd`, `room_match.gd`, `net_frame.gd`, `net_session.gd`, `remote_controller.gd`,
`tools/deploy_server.ps1`, `tools/server_install.sh`.

## Autoloads

Aucun en phase 0. Prévus : `Net` (phase 4), `Music` (phase 6).
