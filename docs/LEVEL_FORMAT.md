# Format des niveaux (JSON)

Fichiers dans `data/levels/`. Chargés par `LevelData.load_json()` puis `GridWorld.from_rows()`.

```json
{
  "name": "Grotte de démonstration",
  "version": 1,
  "rows": [
	"##########",
	"#1.:::O:E#",
    "##########"
  ]
}
```

- `rows` : une chaîne par rangée, de haut en bas, toutes de la même longueur. La grotte doit être entourée de murs.
- `version` : version du format (1).

| Caractère | Case |
|---|---|
| `.` | vide |
| `:` | terre |
| `#` | mur indestructible |
| `%` | mur fissuré (détruit par la dynamite) |
| `~` | magma (se propage, voir GAME_DESIGN.md) |
| `E` | point d'extraction |
| `O` | rocher (sur une case vide) |
| `s` `e` `a` `r` `g` | saphir (1), émeraude (3), améthyste (5), rubis (10), cristal solaire (25) |
| `H` | support en bois |
| `S` | caisse de supports à ramasser |
| `D` | caisse de dynamite à ramasser |
| `b` | scarabée (part vers la gauche) |
| `f` | papillon de cristal (part vers la gauche) |
| `1` `2` `3` `4` | départ de P1 à P4 (case vide) |
| `?` | caisse mystère : gadget spécial (phase 8) |
| `B` `F` `A` `T` | caisse à gadget imposé : bouclier, foreuse, aimant, téléporteur (toujours ce gadget) |
| `h` | chasseur (phase 8, sur une case vide) |
| `m` | taupe (phase 8, posée dans la terre) |
| `X` | sortie de l'Aventure (phase 8), fermée jusqu'au quota |
| `M` | mur magique (voir GAME_DESIGN.md) |

Règles de conception : un objet posé au départ doit être stable (rien de vide dessous, pas de roulement possible),
sinon il tombe dès le début. Le test `sim_check.gd` vérifie que la grotte de démonstration est stable.
Les mêmes caractères servent aux scénarios de test.

## Grottes générées

Les menus proposent aussi des grottes générées à partir de la graine de la partie (`LevelGenerator`, phase 5).
Leur identifiant remplace le chemin du fichier : `gen:standard` (40 × 40, 3 extractions), `gen:small` (30 × 30,
2 extractions), `gen:large` (50 × 50, 4 extractions). Même graine, même grotte : en ligne, seule la graine
circule, chaque téléphone et le serveur calculent la même grotte.

Une grotte générée s'enregistre au format ci-dessus, pour la garder ou la retoucher :
```
godot --headless --path . --script res://tools/generate_level.gd -- standard 1234 data/levels/ma_grotte.json
```
Le fichier porte en plus `"generator": {"preset": "standard", "seed": 1234}` (champ informatif, ignoré au chargement).

### Paramètres (`LevelGenerator.DEFAULTS`, remplacés par préréglage dans `LevelGenerator.PRESETS`)

| Paramètre | Standard | Rôle |
|---|---:|---|
| `width`, `height` | 40, 40 | taille, murs du pourtour compris |
| `extractions` | 3 | 2 (haut et bas), 3 (+ centre) ou 4 (haut, bas, gauche, droite) |
| `start_inset` | 3 | distance des départs aux bords (départs en miroir dans les 4 coins) |
| `rock_density` | 13 | % de la terre changée en rochers |
| `rich_rock_density`, `rich_radius` | 38, 3 | zones riches : densité de rochers et demi-côté |
| `rich_crystals` | 5 | cristaux précieux (améthyste, rubis, cristal solaire) par zone riche |
| `crystals_per_quadrant` | 9 | cristaux ordinaires par quart (surtout saphirs et émeraudes) |
| `galleries`, `gallery_length` | 8, 14 | galeries vides creusées au départ |
| `rooms` | 3 | salles vides |
| `walls`, `cracked_walls` | 6, 40 | segments de mur intérieur, et % de murs fissurés |
| `support_crates`, `dynamite_crates` | 1, 1 | caisses de gadgets par quart |
| `beetles`, `butterflies` | 2, 1 | créatures |
| `max_attempts` | 40 | grottes essayées avant d'abandonner (jamais atteint dans les tests) |

### Contrôles (`LevelValidator`)

Une grotte est refusée, puis regénérée avec une graine dérivée, si l'un de ces contrôles échoue :
- pourtour fermé, nombre d'extractions attendu ;
- départs sûrs : case libre, aucun objet juste au-dessus, aucun rocher dans les 8 cases autour ;
- créatures à 8 cases au moins de chaque départ, et sans galerie ouverte qui les y mène ;
- rien ne tombe ni ne roule au départ ;
- depuis chaque départ, une extraction accessible en creusant (sans pousser de rocher), à une distance comparable
  à celle des autres départs (5 cases ou 35 % d'écart au plus), et par un second chemin si on bouche le premier ;
- butin : chaque cristal compte pour le départ le plus proche ; le moins bien doté a au moins 60 % du mieux doté,
  et 70 % de la valeur au moins est accessible sans pousser de rocher ;
- les cristaux précieux (10 et plus) ont plus de rochers autour d'eux que les cristaux ordinaires.

Les mêmes contrôles s'appliquent à une grotte manuelle :
`LevelValidator.validate(LevelData.load_json(chemin).rows, {"full": true})`.

## Règles propres à un niveau (`rules`)

Champ facultatif : options de simulation remplacées pour ce niveau seulement. Seules les clés de
`LevelData.RULE_KEYS` sont prises en compte (les autres sont ignorées) :
`magma_check_ticks`, `magma_grow_percent`, `magma_fast_ticks`, `magma_fast_percent`, `magma_max_cells`,
`creature_move_ticks`, `start_supports`, `start_dynamite`. `LevelData.sim_options()` les fusionne avec la durée
de la partie ; serveur et clients appliquent les mêmes.

```json
"rules": {"magma_grow_percent": 2, "magma_fast_percent": 5, "magma_max_cells": 240}
```

## Séries de niveaux prédéfinis

Fichiers `data/levels/series/<série>_<difficulté>.json` (difficulté 1 à 5), 40 × 24, produits par
`tools/build_series.gd`. Champs en plus de `rows` :

| Champ | Exemple |
|---|---|
| `name` | « Les Strates · difficulté 3 » |
| `series`, `series_name`, `series_index` | `strates`, « Les Strates », 0 (ordre du menu) |
| `difficulty` | 3 |
| `description` | une phrase affichée dans le menu |
| `rules` | voir ci-dessus |

Le menu montre une entrée par série (`series:<id>`) et un sélecteur de difficulté ; `LevelData.resolve()` donne
le fichier. Chaque niveau est dessiné sur le quart haut-gauche puis reporté en miroir sur les 4 quarts, avec un
départ par coin : les 4 joueurs ont exactement la même grotte.

Regénérer les 40 niveaux (et les valider en mode `handmade`) :
```
godot --headless --path . --script res://tools/build_series.gd
```
Mode `handmade` du validateur : les murs fissurés comptent comme passables (dynamite), 50 % du butin
accessible suffit, la règle de danger au départ est ignorée, et le second chemin vers une extraction peut
être jusqu'à 3 fois plus long. Le magma doit être à plus de 7 cases (Manhattan) de tout départ.

## Niveaux de l'Aventure (phase 8)

Fichiers `data/levels/adventure/NN.json`, produits et contrôlés par `tools/build_adventure.gd` (les plans sont dans
ce script). Champs en plus de `rows` et `rules` :

| Champ | Rôle |
|---|---|
| `chapter` | titre du chapitre (regroupement dans le menu) |
| `quota` | butin qui ouvre la sortie `X` |
| `time_s` | durée en secondes |
| `bonus` | butin de la 3e étoile (calculé : tous les cristaux, papillons compris) |
| `lives` | vies (facultatif, 3 par défaut) |
| `hint` | conseil affiché dans le menu |

Contrôles : un départ, au moins une sortie, pourtour fermé, quota inférieur au butin, sortie et cristaux du quota
accessibles en creusant (un rocher ou un mur fissuré compte comme franchissable), rien qui tombe pendant 5 s sans
commande. `tests/adventure_check.gd` refait ces contrôles et fait jouer un bot Difficile (11 niveaux sur 15
réussis : le bot ne pose ni étai ni dynamite et ne pousse pas exprès les rochers).

## Éditeur de niveaux (intégré au jeu)

Menu principal → **Éditeur**. Fonctionne à la souris (PC) et au doigt (Android).

- **Mes niveaux** : niveaux enregistrés sur l'appareil, dans `user://levels/*.json` (sur PC, le bouton « Dossier »
  l'ouvre). Modifier, Jouer, Supprimer (deux appuis). Nouveau niveau : type (Aventure ou multijoueur), taille, ou
  copie d'un niveau du jeu (Aventure, séries, grottes de `data/levels`).
- **Grille** : un doigt applique l'outil, deux doigts déplacent et zooment. Souris : clic gauche = outil,
  clic droit = gomme (case vide), molette = zoom, clic molette = déplacer. Outils : crayon, rectangle, remplir
  (zone de cases identiques), pipette, déplacer ; annuler / rétablir (Ctrl+Z, Ctrl+Y), cadrer.
  Un départ (1 à 4) est unique : le poser ailleurs déplace l'ancien.
- **Palette** : tous les caractères du tableau ci-dessus, dessinés avec les images du jeu.
- **Réglages** : nom, conseil, quota (0 = tous les cristaux), vies (0 = 3), durée, étais et dynamite au départ
  (`rules.start_supports`, `rules.start_dynamite`), taille (le coin haut-gauche est gardé), murs sur le pourtour,
  vérification complète.
- **Contrôles** (`LevelCheck.editor`, sous la grille) : erreurs (pas de départ, sortie inaccessible, quota trop
  haut, ni sortie ni extraction) et avertissements (pourtour ouvert, départs ignorés, objets qui tombent au départ).
- **Tester** (F5) : joue tout de suite le niveau en cours, sans l'enregistrer : Aventure s'il y a une sortie `X`
  (aucune étoile enregistrée), sinon une Ruée avec un bot Normal sur chacun des autres départs. Le retour (bouton
  de fin, Échap, retour Android) rouvre l'éditeur. Le niveau en cours est gardé dans `user://editor_draft.json`
  à chaque modification : après une fermeture de l'application, « Reprendre » le rouvre.
- **Enregistrer** (Ctrl+S) : même format que les niveaux du jeu (`bonus` est recalculé). Les grottes multijoueur
  (sans `X`) apparaissent aussi dans le menu Hors ligne, précédées de « ★ » (pas en ligne : le serveur ne les a pas).

### Niveaux officiels

Quand le jeu est lancé depuis l'éditeur Godot (F5), l'éditeur passe en mode développeur
(`UserLevels.official_allowed()`) : « Modifier l'original » ouvre directement le fichier de `data/levels` choisi
dans « Copier », « Enregistrer » le réécrit, et les réglages ont en plus le chapitre et « Ajouter à l'Aventure »
(prochain `data/levels/adventure/NN.json`). Attention : `tools/build_adventure.gd` réécrit les 15 niveaux de
l'Aventure à partir des plans qu'il contient ; une fois un niveau retouché dans l'éditeur, ne relancez plus ce
script (ou recopiez-y le niveau). `tests/adventure_check.gd` contrôle les fichiers eux-mêmes, quelle que soit leur
origine. Test de l'éditeur : `godot --path . --script res://tests/editor_check.gd` (avec fenêtre).
