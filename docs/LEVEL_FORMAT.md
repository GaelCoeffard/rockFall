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
| `E` | point d'extraction |
| `O` | rocher (sur une case vide) |
| `s` `e` `a` `r` `g` | saphir (1), émeraude (3), améthyste (5), rubis (10), cristal solaire (25) |
| `H` | support en bois |
| `S` | caisse de supports à ramasser |
| `D` | caisse de dynamite à ramasser |
| `b` | scarabée (part vers la gauche) |
| `f` | papillon de cristal (part vers la gauche) |
| `1` `2` `3` `4` | départ de P1 à P4 (case vide) |

Règles de conception : un objet posé au départ doit être stable (rien de vide dessous, pas de roulement possible),
sinon il tombe dès le début. Le test `sim_check.gd` vérifie que la grotte de démonstration est stable.
Les mêmes caractères servent aux scénarios de test.
