# RockFall

Mineurs, rochers et cristaux dans une grotte en coupe : 1 à 4 joueurs, humains ou bots, hors ligne ou en ligne.
Godot 4.7.2, GDScript typé, Android (portrait, renderer Mobile) et Windows.
**État : phase 2 (gameplay principal).** Ruée vers les cristaux de 5 minutes dans une grotte de démonstration,
en solo, avec supports, dynamite et créatures. Rendu provisoire.
Voir `docs/ROADMAP.md`.

## Jouer

- Clavier : flèches ou ZQSD / WASD. Appui court = une case, maintien = déplacement continu.
  **Espace** : creuser devant / retirer un support, **E** : poser un support, **F** : poser une dynamite, **R** : recommencer.
- Téléphone : pavé directionnel en bas à gauche ; boutons Creuser, Étai et TNT en bas à droite.
- Creuser la terre, ramasser les cristaux, pousser les rochers sur le côté, ramener le butin sur un point
  d'extraction (carré vert) avant la fin du chrono. Un rocher qui tombe, une explosion ou une créature tue :
  le butin transporté retombe en cristaux, réapparition après 3 s. Règles détaillées : `docs/GAME_DESIGN.md`.

## Lancer

- Éditeur : ouvrir le dossier avec `C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe`, puis F5.
- Ligne de commande : `Godot_v4.7.2-stable_win64_console.exe --path .`

## Tests

```
Godot_v4.7.2-stable_win64_console.exe --headless --path . --import
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/sim_check.gd
```
Résultat attendu : `RESULT OK — 133 vérifications` (code de sortie 0).

Captures de l'écran de jeu après quelques déplacements simulés (avec fenêtre) :
```
Godot_v4.7.2-stable_win64_console.exe --path . --script res://tests/ui_smoke.gd -- <dossier>
```

## Export Android

Preset « Android » repris de VoltRiders (arm64, APK signé, permission Internet, `tools/` et `tests/` exclus),
paquet `com.coeffard.rockfall`, sortie `output/android/RockFall.apk`. Les identifiants du keystore se règlent dans
l'éditeur (*Projet > Exporter*) et restent dans `.godot/export_credentials.cfg`, jamais versionnés.
Preset « Linux » pour le serveur dédié (phase 4), sortie `output/server/rockfall.x86_64`.

## Documentation

| Fichier | Contenu |
|---|---|
| `docs/PLAN_DE_DEVELOPPEMENT.md` | Plan complet : phases, jalons, architecture, décisions |
| `docs/ARCHITECTURE.md` | Couches, ordre du tick, réseau |
| `docs/GAME_DESIGN.md` | Règles exactes, y compris les choix par défaut |
| `docs/ROADMAP.md` | Phases et état des jalons |
| `docs/LEVEL_FORMAT.md` | Format JSON des niveaux |
| `docs/rapports/` | Rapports de fin de phase |

## Réglages

Tous dans `scripts/core/game_config.gd` (`GameConfig`). Les durées de la simulation sont en ticks (20 par seconde).
