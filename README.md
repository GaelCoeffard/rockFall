# RockFall

Mineurs, rochers et cristaux dans une grotte en coupe : 1 à 4 joueurs, humains ou bots, hors ligne ou en ligne.
Godot 4.7.2, GDScript typé, Android (portrait, renderer Mobile) et Windows.
**État : phase 0 (socle du projet).** Voir `docs/ROADMAP.md`.

## Lancer

- Éditeur : ouvrir le dossier avec `C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe`, puis F5.
- Ligne de commande : `Godot_v4.7.2-stable_win64_console.exe --path .`

## Tests

```
Godot_v4.7.2-stable_win64_console.exe --headless --path . --import
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/sim_check.gd
```
Résultat attendu : `RESULT OK` (code de sortie 0).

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

## Réglages

Tous dans `scripts/core/game_config.gd` (`GameConfig`). Les durées de la simulation sont en ticks (20 par seconde).
