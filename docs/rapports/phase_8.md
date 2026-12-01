# Rapport de fin de phase 8 — Extensions

*1er décembre 2026 · version 0.8.0 (code 8) · protocole réseau 6*

## Résumé

Les quatre extensions prévues par le CdC (§10, §11, §12, §24) sont jouables :

- **Trois nouveaux modes**, hors ligne et en ligne : Course à l'extraction (premier à sécuriser le quota), Survie
  (la grotte s'effondre par secousses, 3 vies, dernier debout), Expédition coopérative (quota d'équipe).
- **Aventure solo** : 15 niveaux dessinés à la main en 3 chapitres, quota de cristaux puis sortie, 3 vies, 1 à 3
  étoiles, niveaux débloqués un à un. Le bouton du menu principal est actif.
- **Gadgets spéciaux** dans des caisses mystère : bouclier, foreuse, aimant, téléporteur (bouton Gadget, touche G).
- **Créatures** : le chasseur, qui poursuit les mineurs dans les galeries, et la taupe, inoffensive mais qui creuse.
- **Personnalisation** : 6 chapeaux, débloqués par les étoiles de l'Aventure, visibles en ligne.

Règles détaillées : `docs/GAME_DESIGN.md` (sections phase 8). La simulation de base n'a pas changé de nature : les
modes s'appuient sur l'architecture prévue (`GameMode`), sans état propre, donc le rejeu en ligne fonctionne
pour tous.

## Fichiers

Créés : `scripts/game_modes/extraction_race_mode.gd`, `survival_mode.gd`, `expedition_mode.gd`,
`adventure_mode.gd`, `scripts/core/adventure.gd`, `scripts/rendering/looks.gd`, `gadget_art.gd`,
`scripts/ui/adventure_menu.gd`, `looks_menu.gd`, `star_row.gd`, `tools/build_adventure.gd`,
`data/levels/adventure/01.json` à `15.json`, `tests/adventure_check.gd`, `tests/phase8_shots.gd`, ce rapport.

Modifiés : `cell.gd` (sortie, caisse mystère, chasseur, taupe, gadgets), `grid_world.gd` (caractères `X ? h m`),
`miner.gd` (gadget porté, bouclier, élimination), `miner_input.gd` (action Gadget, bit 6), `game_simulation.gd`
(mode, quota, vies, sortie ouverte, dans le hash et les instantanés), `game_mode.gd`, `crystal_rush_mode.gd`,
`spawn_system.gd` (vies limitées), `movement_system.gd` (sortie fermée), `gadget_system.gd` (gadgets spéciaux),
`creature_system.gd` (chasseur, taupe), `level_data.gd` (champs de l'Aventure, mode dans `sim_options`),
`level_generator.gd` (une caisse mystère par quart), `bot_controller.gd` (sortie, gadgets), `game_config.gd`,
`net.gd` (mode et quota du salon, chapeaux, protocole 6), `net_frame.gd`, `room_match.gd`, `world_renderer.gd`,
`hud_bar.gd` (ligne d'objectif, « éliminé », correction de l'étiquette P1 en solo), `game_screen.gd` (bouton
Gadget, secousse de la caméra, résultats par mode, fin de niveau d'Aventure), `action_button.gd`,
`local_controller.gd` (touche G), `main.gd`, `main_menu.gd`, `offline_menu.gd`, `lobby_menu.gd` (défilement),
`tests/sim_check.gd`, `tests/net_check.gd` (RF_MODE), `project.godot`, `export_presets.cfg`, docs.

## Lancer et tester

- Jouer : *Hors ligne* → *Mode* ; *Aventure solo* ; *Mon mineur* ; en ligne, l'hôte choisit le mode dans le salon.
- `tests/sim_check.gd` : **189 vérifications, RESULT OK** (39 nouvelles : modes, sortie, étoiles, gadgets,
  créatures, codage de l'action Gadget, déterminisme d'une Survie entre bots avec chasseur, taupe et caisse).
- `tests/adventure_check.gd` : RESULT OK, 15 niveaux valables ; le bot Difficile en réussit 11 (voir plus bas).
- `tests/gen_check.gd -- 30` : RESULT OK avec les caisses mystère.
- `tests/series_check.gd`, `tests/touch_check.gd` (20 vérifications) : RESULT OK.
- `tests/net_check.gd` en Survie (`RF_MODE=survival`, 10 % de perte) : récits du host et du guest identiques,
  écart forcé détecté et corrigé par instantané.
- `tests/phase8_shots.gd` : captures des nouveaux écrans (préférences du joueur rétablies à la fin).

## Problèmes connus et tests non faits

- **Serveur** : le protocole passe à 6. Il faut redéployer le serveur (`tools/deploy_server.ps1`), sinon
  l'application 0.8.0 refusera de s'y connecter (message « Version incompatible »).
- **Aventure** : le bot ne réussit pas les niveaux 3 (pousser des rochers dans des trous), 7 (étais), 8 (dynamite),
  9 (écraser le papillon) et 12 (caisses mystère), qui demandent ces gestes. Ils sont valides (contrôles de
  construction) mais n'ont été finis par personne : à essayer en priorité, la difficulté est à régler à l'essai.
- Les nouveautés sont **dessinées en code** (caisse mystère, sortie, taupe, icônes des gadgets, chapeaux) ; le
  chasseur réutilise le golem teinté de bleu. À remplacer par des planches si Gaël en fournit.
- Pas d'essai sur téléphone ni en ligne réel ; pas d'effets sonores pour les nouveautés.

## Décisions prises sans validation préalable

Marquées **(défaut)** dans `GAME_DESIGN.md`. Les principales : 3 vies en Survie et en Aventure ; secousse toutes les
6 s (2 rochers + 2 par minute) ; quota d'Expédition à 45 % des cristaux à 4 ; quotas de Course 30 à 120 ; mort en
Aventure = retour au départ tant qu'il reste des vies ; étoiles (sortie, sans mourir, tout le butin) ; un seul gadget
spécial porté, téléporteur plus rare ; taupe inoffensive ; chasseur limité aux galeries vides ; nouvelles
créatures absentes des grottes générées ; chapeaux par-dessus le casque, couleurs P1–P4 inchangées ; ancien
« bandana » remplacé par une hélice, plus lisible sur le casque.

## Prochaines étapes

1. Déployer le serveur 0.8.0, essai sur téléphone (modes, Aventure, bouton Gadget en multitouch).
2. Régler la difficulté des niveaux d'Aventure d'après l'essai.
3. Planches graphiques et effets sonores des nouveautés.
4. Pistes : sabotage par les bots (CdC §14), chapitre 4 de l'Aventure, éditeur de niveaux.
