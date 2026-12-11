# Traduction (français / anglais)

Mise en place le 11/12/2026. Le français est la langue source : les textes restent écrits en français dans
le code et servent de clé. L'anglais est dans `locale/en.po` (format gettext, lisible avec n'importe quel
éditeur de texte ou avec Poedit).

## Dans le code

| Besoin | Écriture |
|---|---|
| Texte simple | `Lang.t("Retour")` |
| Texte avec valeurs | `Lang.t("Cristaux : %d / %d") % [a, b]` (traduire **avant** de remplir) |
| Pluriel | `Lang.tn("%d vie", "%d vies", n) % n` |
| Même mot, deux sens | `Lang.t("Mineur", "tenue")` (contexte en 2e argument) |
| Texte d'un niveau (nom, conseil, chapitre) | `Lang.level(texte)` : chaque morceau « · » est traduit, les numéros sont gardés |
| Nom de joueur (bots « Bot Facile ») | `Lang.player(nom)` |
| Date | `Lang.date(Time.get_datetime_dict_from_unix_time(t))` |
| Textes dans une constante | la constante garde le français ; on traduit à l'affichage avec `Lang.t(...)` et on recopie chaque texte dans une fonction `static func _i18n()` du même script avec `Lang.mark("…")` (jamais appelée : elle sert à l'outil d'extraction) |

Ne jamais coller des morceaux de phrase (`"Chapitre " + n`) : une phrase entière avec `%s`/`%d`.
Les textes de l'éditeur de skins (outil de développement PC), du générateur de grottes et des journaux du
serveur restent en français.

## Après un ajout de textes

```
godot --headless --path . --script res://tools/i18n_extract.gd
```

Met à jour `locale/rockfall.pot` (tous les textes) et `locale/en.po` (garde les traductions existantes,
ajoute les nouveaux textes vides, retire ceux qui ont disparu) et affiche le nombre de textes à traduire.
Les textes des niveaux livrés (`data/levels/tutorial`, `adventure`, `series`) sont ramassés aussi.

Vérifications : `tests/i18n_check.gd` (sans écran) et `tests/i18n_shots.gd` (captures de 15 écrans, en
anglais par défaut : `-- <dossier> en|fr [largeur hauteur]`).

## Langue du joueur

Réglages > Affichage > Langue. Tant que le joueur n'a rien choisi, c'est la langue du téléphone ou du PC
(français si le système est en français, anglais sinon). Le réglage « Par défaut » ne change pas la langue.

## Ajouter une langue

1. Ajouter la langue dans `Lang.LANGUAGES` et dans `LANGS` de `tools/i18n_extract.gd`, lancer l'outil :
   il crée `locale/<code>.po` à remplir.
2. Ajouter le fichier dans Projet > Paramètres > Localisation > Traductions.
3. Police : Fredoka couvre les langues d'Europe de l'Ouest ; pour le polonais, le tchèque, le turc, le
   russe ou les langues asiatiques il faut une police de secours (voir l'inventaire du 11/12).
