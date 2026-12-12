class_name Adventure
extends RefCounted
## Progression du solo (phase 8), enregistrée sur l'appareil (user://prefs.cfg) : meilleures étoiles par niveau
## (nom de fichier -> 0..3), une liste par parcours. Un niveau s'ouvre quand le précédent du même parcours est réussi.
## Parcours (07/12) : « adventure » = les niveaux de Gaël (data/levels/adventure, clé « adventure ») ;
## « tutorial » = les 16 niveaux d'apprentissage (data/levels/tutorial, clé « tutorial »).
## Les chapeaux (Looks) se débloquent avec les étoiles des deux parcours réunis.

const ADVENTURE := "adventure"
const TUTORIAL := "tutorial"
const TRACKS := [TUTORIAL, ADVENTURE]
static var TITLES := {ADVENTURE: Lang.mark("Aventure"), TUTORIAL: Lang.mark("Tutoriel")}   ## traduits à l'affichage


static func levels(track := ADVENTURE) -> Array:
	return LevelData.tutorial_files() if track == TUTORIAL else LevelData.adventure_files()


## Parcours d'un niveau, d'après son dossier.
static func track_of(path: String) -> String:
	return TUTORIAL if path.begins_with(LevelData.TUTORIAL_DIR) else ADVENTURE


static func _progress(track: String) -> Dictionary:
	_migrate()
	_apply_moves()
	var d: Variant = Prefs.get_value(track, {})
	return d if d is Dictionary else {}


## Anciennes progressions : 03/12, « Le mur des alchimistes » s'insère en 15 (l'ancien 15 devient le 16) ;
## 07/12, les niveaux NN.json passent de l'Aventure au Tutoriel (leurs étoiles suivent).
static func _migrate() -> void:
	var layout := int(Prefs.get_value("adventure_layout", 1))
	if layout >= 3:
		return
	var d: Variant = Prefs.get_value(ADVENTURE, {})
	if not d is Dictionary:
		d = {}
	if layout < 2 and d.has("15.json"):
		d["16.json"] = d["15.json"]
		d.erase("15.json")
	var tuto: Variant = Prefs.get_value(TUTORIAL, {})
	if not tuto is Dictionary:
		tuto = {}
	var re := RegEx.create_from_string("^\\d+\\.json$")
	for key: String in d.keys():
		if re.search(key) != null:
			tuto[key] = maxi(int(tuto.get(key, 0)), int(d[key]))
			d.erase(key)
	Prefs.set_value(ADVENTURE, d)
	Prefs.set_value(TUTORIAL, tuto)
	Prefs.set_value("adventure_layout", 3)


## Niveaux passés d'un parcours à l'autre (ou renommés) dans l'éditeur (12/12, LevelData.ORDER_FILE « moves ») :
## leurs étoiles suivent, une seule fois par déplacement (Prefs « level_moves » = déplacements déjà appliqués).
static func _apply_moves() -> void:
	var moves: Variant = LevelData.order_data().get("moves", [])
	if not moves is Array:
		return
	var done := int(Prefs.get_value("level_moves", 0))
	if done >= (moves as Array).size():
		return
	var prog := {}
	for t: String in TRACKS:
		var d: Variant = Prefs.get_value(t, {})
		prog[t] = d if d is Dictionary else {}
	for i in range(done, (moves as Array).size()):
		var m: Variant = moves[i]
		if not m is Array or (m as Array).size() < 4 or not prog.has(str(m[0])) or not prog.has(str(m[2])):
			continue
		var from: Dictionary = prog[str(m[0])]
		var to: Dictionary = prog[str(m[2])]
		if from.has(str(m[1])):
			var n := int(from[str(m[1])])
			from.erase(str(m[1]))
			to[str(m[3])] = maxi(int(to.get(str(m[3]), 0)), n)
	for t: String in TRACKS:
		Prefs.set_value(t, prog[t])
	Prefs.set_value("level_moves", (moves as Array).size())


static func stars(path: String) -> int:
	return int(_progress(track_of(path)).get(path.get_file(), 0))


## Étoiles gagnées : d'un parcours, ou des deux (track vide).
static func total_stars(track := "") -> int:
	var total := 0
	for t: String in ([track] if track != "" else TRACKS):
		for v in _progress(t).values():
			total += int(v)
	return total


## Niveaux terminés (au moins 1 étoile) : d'un parcours, ou des deux (track vide).
static func levels_done(track := "") -> int:
	var n := 0
	for t: String in ([track] if track != "" else TRACKS):
		for v in _progress(t).values():
			n += int(int(v) > 0)
	return n


static func max_stars(track := "") -> int:
	var total := 0
	for t: String in ([track] if track != "" else TRACKS):
		total += levels(t).size() * 3
	return total


## Niveau jouable : le premier, celui qui suit un niveau réussi, ou un niveau déjà réussi
## (09/12 : un niveau inséré plus tard dans la liste ne reverrouille pas les suivants déjà finis).
static func is_open(index: int, track := ADVENTURE) -> bool:
	var list := levels(track)
	if index < 0 or index >= list.size():
		return false
	return index == 0 or stars(list[index]) > 0 or stars(list[index - 1]) > 0


## Garde le meilleur résultat. Renvoie true si c'est un nouveau record.
static func record(path: String, n: int) -> bool:
	var track := track_of(path)
	var d := _progress(track)
	var key := path.get_file()
	if n <= int(d.get(key, 0)):
		return false
	d[key] = n
	Prefs.set_value(track, d)
	return true
