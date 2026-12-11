class_name Lang
extends RefCounted
## Langue du jeu (11/12) : le français est la langue source, l'anglais vient de locale/en.po (gettext).
##
## - Les textes restent écrits en français dans le code et servent de clé : Lang.t("Retour").
##   Avec des valeurs, on traduit le gabarit avant de le remplir : Lang.t("Cristaux : %d / %d") % [a, b].
## - Pluriels : Lang.tn("%d vie", "%d vies", n) % n (le .po gère les règles de chaque langue).
## - Même mot, deux sens : un contexte en 2e argument, Lang.t("Mineur", "tenue").
## - Listes constantes : les textes sont marqués par Lang.mark() (ne traduit rien, sert à l'extraction)
##   et traduits à l'affichage.
## - Textes des niveaux (noms, conseils, chapitres) : Lang.level(), qui traduit chaque morceau séparé par « · ».
## - Après un ajout de textes : godot --headless --path . --script res://tools/i18n_extract.gd
##   met à jour locale/rockfall.pot et locale/en.po (entrées vides à traduire).
## Le serveur dédié n'appelle jamais set_language : il reste en français (journaux seulement).

const LANGUAGES := [["fr", "Français"], ["en", "English"]]   ## nom de chaque langue dans sa propre langue
const SOURCE := "fr"

static var _split := RegEx.create_from_string("^(.*\\S)\\s+([0-9]+|[IVX]+)$")


## Traduit un texte de l'interface (texte français = clé). context : pour distinguer deux sens.
static func t(text: String, context := "") -> String:
	return String(TranslationServer.translate(text, context))


## Traduit selon le nombre : singular / plural sont les formes françaises (« %d vie », « %d vies »).
static func tn(singular: String, plural: String, n: int, context := "") -> String:
	if is_source():
		return singular if n <= 1 else plural   # en français, 0 est singulier
	return String(TranslationServer.translate_plural(singular, plural, n, context))


## Marque un texte à traduire plus tard (listes constantes) : ne change rien.
static func mark(text: String) -> String:
	return text


## Texte venant d'un fichier de niveau : chaque morceau séparé par « · » est traduit à part ;
## « Difficulté 3 » ou « Original III » : seul le mot est traduit, le numéro est gardé.
## Les niveaux créés par le joueur ne sont pas dans le .po et restent tels quels.
static func level(text: String) -> String:
	if text == "" or is_source():
		return text
	var whole := t(text)
	if whole != text:
		return whole
	var parts := text.split(" · ")
	for i in parts.size():
		parts[i] = _level_part(parts[i])
	return " · ".join(parts)


static func _level_part(part: String) -> String:
	var whole := t(part)
	if whole != part:
		return whole
	var m := _split.search(part)
	if m != null:
		var word := m.get_string(1)
		var low := word.to_lower()
		if low == "difficulté":
			return t("Difficulté %s") % m.get_string(2)
		return "%s %s" % [t(word), m.get_string(2)]
	return part


## Nom de joueur à afficher : les bots s'appellent « Bot Facile », « Bot Normal »… (nom fixé par le serveur
## ou la partie hors ligne, en français) ; seul le niveau du bot est traduit.
static func player(name: String) -> String:
	if name.begins_with("Bot ") and not is_source():
		var rest := name.substr(4)
		var digits := ""
		while rest.length() > 0 and rest.right(1).is_valid_int():   # doublon : « Bot Normal 2 »
			digits = rest.right(1) + digits
			rest = rest.left(rest.length() - 1)
		return "Bot " + t(rest.strip_edges()) + (" " + digits if digits != "" else "")
	return name


## Morceaux à mettre dans le .pot pour un texte de niveau (même découpage que level()).
static func level_keys(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for part in text.split(" · "):
		var m := _split.search(part)
		if m != null:
			out.append("Difficulté %s" if m.get_string(1).to_lower() == "difficulté" else m.get_string(1))
		elif not part.is_valid_int() and part.strip_edges() != "":
			out.append(part)
	return out


## Langue choisie : réglage « language » (vide = celle du système, si elle est prise en charge).
static func current() -> String:
	var chosen := str(Settings.get_value("language"))
	if chosen != "":
		return chosen
	return system()


static func system() -> String:
	var sys := OS.get_locale_language()
	for l: Array in LANGUAGES:
		if l[0] == sys:
			return sys
	return "en"   # langue inconnue : l'anglais est le plus souvent compris


static func is_source() -> bool:
	return TranslationServer.get_locale().begins_with(SOURCE)


## Applique la langue au moteur (appelé par Settings.apply).
static func apply() -> void:
	var code := current()
	if not TranslationServer.get_locale().begins_with(code):
		TranslationServer.set_locale(code)


## Date courte au format de la langue (profil : date d'un succès).
static func date(d: Dictionary) -> String:
	if is_source():
		return "%02d/%02d/%d" % [d.day, d.month, d.year]
	return "%02d/%02d/%d" % [d.month, d.day, d.year]
