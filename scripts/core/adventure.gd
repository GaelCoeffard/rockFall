class_name Adventure
extends RefCounted
## Progression de l'Aventure solo (phase 8), enregistrée sur l'appareil (user://prefs.cfg, clé « adventure ») :
## meilleures étoiles par niveau (nom de fichier -> 0..3). Un niveau s'ouvre quand le précédent est réussi.


static func levels() -> Array:
	return LevelData.adventure_files()


static func _progress() -> Dictionary:
	var d: Variant = Prefs.get_value("adventure", {})
	if not d is Dictionary:
		return {}
	if int(Prefs.get_value("adventure_layout", 1)) < 2:
		# 03/12 : « Le mur des alchimistes » s'insère en 15 ; l'ancien dernier niveau (15) devient le 16.
		if d.has("15.json"):
			d["16.json"] = d["15.json"]
			d.erase("15.json")
			Prefs.set_value("adventure", d)
		Prefs.set_value("adventure_layout", 2)
	return d


static func stars(path: String) -> int:
	return int(_progress().get(path.get_file(), 0))


static func total_stars() -> int:
	var total := 0
	for v in _progress().values():
		total += int(v)
	return total


static func max_stars() -> int:
	return levels().size() * 3


## Niveau jouable : le premier, ou celui qui suit un niveau réussi.
static func is_open(index: int) -> bool:
	var list := levels()
	return index == 0 or (index > 0 and index < list.size() and stars(list[index - 1]) > 0)


## Garde le meilleur résultat. Renvoie true si c'est un nouveau record.
static func record(path: String, n: int) -> bool:
	var d := _progress()
	var key := path.get_file()
	if n <= int(d.get(key, 0)):
		return false
	d[key] = n
	Prefs.set_value("adventure", d)
	return true
