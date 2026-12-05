# Rapport : niveaux prédéfinis et magma

## Livré

- **Magma** (`~`, `MagmaSystem`) : se propage dans la terre et le vide, tue les créatures (les mineurs le bloquent, 05/12) qu'il
  recouvre, refroidit en émeraudes s'il est enfermé, durcit en rochers au-delà d'une taille maximale, détruit
  par la dynamite. Tirages via `DetRng` : identique en ligne (net_check sur Coulée 5 avec 10 % de pertes).
- **Règles par niveau** (`rules`) : réglages du magma, des créatures et des gadgets de départ.
- **8 séries originales × 5 difficultés** (40 niveaux, `data/levels/series/`), générées et validées par
  `tools/build_series.gd`.
- **Menus** : une entrée par série et un sélecteur de difficulté, hors ligne (mémorisé) et dans le salon.
- **Protocole réseau 5** : redéployer le serveur.

## Choix

Les niveaux de référence fournis ont servi uniquement d'inspiration de style (structures, rythme, mécaniques,
progression de la difficulté). Aucun plan, ordre ou nom n'est repris, pour que RockFall reste un jeu original.
Chaque niveau est symétrique en 4 quarts, car le jeu est une course à 4 et chaque joueur doit avoir la même grotte.

## Tests

| Test | Résultat |
|---|---|
| sim_check | OK, 150 vérifications (8 nouvelles sur le magma) |
| series_check | OK, 40 niveaux valides et stables, les bots marquent partout |
| gen_check | OK |
| net_check (Coulée 5, 10 % de pertes) | états identiques |
| ui_smoke (Coulée 5) | OK |

## Mesures sur la Coulée (sans joueur)

Difficulté 1 : le magma refroidit vers 96 s. Difficultés 2 à 5 : il durcit entre 96 et 147 s.

## Limites connues

- Le Coffre 3 : les bots marquent peu, car ils n'utilisent pas la dynamite pour ouvrir le coffre.
- Le bot Difficile n'est pas plus fort que le Normal (déjà noté en phase 4).
