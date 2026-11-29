# Rapport de fin de phase 5 — Génération procédurale

*29 novembre 2026*

## Résumé

Les menus Hors ligne et salon proposent maintenant des grottes générées à partir de la graine de la partie, en
trois tailles : petite (30 × 30), standard (40 × 40) et grande (50 × 50). Chaque grotte est contrôlée avant de
jouer : départs sûrs et comparables, extraction accessible par au moins deux chemins depuis chaque départ, butin
réparti équitablement, cristaux précieux placés dans des zones plus dangereuses, et rien qui tombe au départ.
Une grotte refusée est regénérée. En ligne, seule la graine circule. Une grotte générée s'enregistre au format
JSON des niveaux manuels.

## Fichiers

Créés : `scripts/generation/level_generator.gd`, `scripts/generation/level_validator.gd`, `tests/gen_check.gd`,
`tools/generate_level.gd`, ce rapport.

Modifiés : `level_data.gd` (identifiants `gen:…`, nom des niveaux, mémoire de la dernière grotte),
`game_screen.gd` (grotte choisie par la graine de base, nom de la grotte et bouton « Nouvelle grotte » dans les
résultats), `offline_menu.gd` (grottes générées en tête, choix mémorisé, niveaux de test cachés), `lobby_menu.gd`,
`net.gd` (grottes générées en tête de liste et par défaut dans un nouveau salon, `PROTOCOL_VERSION` 4),
`room_match.gd`, `tests/bot_match.gd` (grotte en argument), `tests/ui_smoke.gd` (idem), `project.godot`
(version 0.5.0), README et docs (`LEVEL_FORMAT.md` : identifiants, paramètres et contrôles ; `ARCHITECTURE.md`,
`GAME_DESIGN.md`, `ROADMAP.md`).

## Lancer et tester

- Jouer : *Hors ligne* → *Grotte* : « Grotte aléatoire » (choix par défaut), « Petite… » ou « Grande… ».
- `tests/gen_check.gd -- 60` : 60 grottes par taille ; `RESULT OK` attendu.
- `tools/generate_level.gd -- standard 1234 data/levels/ma_grotte.json` : affiche et enregistre une grotte.
- `tests/bot_match.gd -- 4 5 gen:standard` : parties entre bots sur des grottes générées.

## Tests effectués

| Test | Résultat |
|---|---|
| `gen_check.gd`, 50 grottes par taille | toutes valides ; même graine = même grotte ; la vraie simulation confirme que rien ne bouge et que personne ne meurt pendant 5 s |
| Essais par grotte (moyenne / pire) | standard 2,1 / 7, petite 3,4 / 12, grande 1,2 / 4 |
| Temps de génération sur PC (moyenne / pire) | 40 à 50 ms / 165 ms (environ 20 ms par essai) |
| `bot_match.gd -- 4 3 gen:standard` | parties complètes ; scores moyens Facile 55, Normal 64, Difficile 45 |
| `net_check.gd` (grotte standard générée, 10 % de perte) | serveur, hôte et invité identiques ; écart forcé corrigé |
| `sim_check.gd` | `RESULT OK — 142 vérifications` |
| `ui_smoke.gd` sur grotte générée | partie et résultats affichés (nom de la grotte, « Nouvelle grotte ») |

## Problèmes connus

- La petite grotte est souvent refusée une ou plusieurs fois (butin ou distances inéquitables : les rochers
  pèsent plus sur de courtes distances). Sans effet visible, la génération reste sous 0,2 s sur PC ; sur un
  téléphone lent, compter jusqu'à environ 0,5 s au lancement.
- Les cristaux placés en miroir se voient parfois deux à deux de part et d'autre du milieu de la grotte.
- La grotte de démonstration ne passerait pas le validateur (un rocher contre le départ de P4, butin inégal).
  Elle reste proposée telle quelle.
- Comme sur la grotte de démonstration, le bot Difficile ne fait pas mieux que le Normal (réglage des bots à revoir).

## Décisions prises sans validation préalable

- Trois tailles de grotte, la standard par défaut dans les menus et dans un nouveau salon.
- Équité par placement en miroir des cristaux, caisses et zones riches (voir `GAME_DESIGN.md`).
- Les 4 départs sont toujours générés, même à moins de 4 joueurs.
- Seuils du validateur (`LevelValidator`) : distances aux extractions à 5 cases ou 35 % près, butin du départ le
  moins bien doté au moins 60 % du mieux doté.

## Prochaines étapes

- **Redéployer le serveur** (`tools\deploy_server.ps1`, protocole 4) et réinstaller l'APK.
- Essai de quelques grottes par Gaël : taille, densité de rochers, nombre de cristaux et de créatures se règlent
  dans `LevelGenerator.PRESETS`.
- Phase 6 : direction artistique.
