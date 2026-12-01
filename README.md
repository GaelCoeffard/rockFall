# RockFall

Mineurs, rochers et cristaux dans une grotte en coupe : 1 à 4 joueurs, humains ou bots, hors ligne ou en ligne.
Godot 4.7.2, GDScript typé, Android (portrait, renderer Mobile) et Windows.
**État : phase 8 (extensions), version 0.8.0.** Ruée vers les cristaux, Course à l'extraction, Survie et Expédition
coopérative, hors ligne contre des bots ou en ligne à 4 dans un salon à code ; Aventure solo en 15 niveaux ;
gadgets spéciaux, chasseur et taupe ; chapeaux à débloquer.
Voir `docs/ROADMAP.md`.

## Jouer

- Clavier : flèches ou ZQSD / WASD. Appui court = une case, maintien = déplacement continu.
  **Espace** : creuser devant / retirer un support, **E** : poser un support, **F** : poser une dynamite,
  **G** : gadget spécial, **R** : recommencer, **Échap** : retour au menu.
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
Résultat attendu : `RESULT OK — 189 vérifications` (code de sortie 0, environ 20 s).

Parties entre bots sans affichage (scores moyens par niveau, temps de calcul par tick) :
```
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/bot_match.gd -- 4 5
```

Grottes générées (validité, équité, déterminisme, temps de calcul ; `RESULT OK` attendu) :
```
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/gen_check.gd -- 60
```
Enregistrer une grotte générée en JSON : voir `docs/LEVEL_FORMAT.md` (`tools/generate_level.gd`).
`bot_match.gd` accepte une grotte en 3e argument, par exemple `-- 4 5 gen:standard`.

Niveaux prédéfinis (validité, stabilité, partie entre bots sur chacun des 40 niveaux ; `RESULT OK` attendu) :
```
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/series_check.gd
```
Regénérer les niveaux prédéfinis : `--script res://tools/build_series.gd` (voir `docs/LEVEL_FORMAT.md`).

Scène test de la direction artistique (phase 6) : ouvrir `scenes/tests/art_slice.tscn` dans l'éditeur et
lancer la scène (F6). Captures : `--path . --script res://tests/art_shot.gd -- <dossier>`.

Aventure (contrôle des 15 niveaux, puis un bot Difficile sur chacun ; `RESULT OK` attendu) :
```
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/adventure_check.gd
```
Regénérer les niveaux de l'Aventure : `--script res://tools/build_adventure.gd`. Captures de la phase 8 (avec
fenêtre) : `--path . --script res://tests/phase8_shots.gd -- <dossier>`.

Captures du menu, de l'écran Hors ligne et d'une partie contre 3 bots (avec fenêtre) :
```
Godot_v4.7.2-stable_win64_console.exe --path . --script res://tests/ui_smoke.gd -- <dossier>
```

## Jouer en ligne

- Serveur officiel : `rockfall.coeffard.com`, port UDP 7780. Déploiement depuis ce dossier :
  `powershell -ExecutionPolicy Bypass -File tools\deploy_server.ps1` (hôte SSH `OVH-Godot`, comme VoltRiders).
- Serveur sur ce PC, pour essayer : `Godot_v4.7.2-stable_win64_console.exe --headless --path . -- --server`
  (option `--port=7780`), puis dans le jeu *Options avancées* → adresse du PC (par exemple `192.168.1.20`).
- Test réseau automatique (un serveur et trois joueurs, 10 % de perte), voir l'en-tête de `tests/net_check.gd`.
- Mesure du délai des commandes avec un ping simulé : voir l'en-tête de `tests/net_latency.gd`.
  Les deux fichiers `<code>.host.log` et `<code>.guest.log` doivent être identiques.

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
