class_name LevelOrder
extends RefCounted
## Réorganisation des niveaux du jeu depuis l'éditeur (12/12, PC, jeu lancé depuis l'éditeur Godot) : ordre de
## l'Aventure et du Tutoriel, et passage d'un niveau de l'un à l'autre. Tout est écrit dans LevelData.ORDER_FILE ;
## un changement de parcours déplace aussi le fichier dans l'autre dossier et s'inscrit dans « moves », pour que
## les étoiles déjà gagnées suivent le niveau (Adventure._apply_moves). Les noms de fichiers ne changent pas
## (sauf doublon dans le dossier d'arrivée) : les tenues « original-<d>-… » et les succès restent justes.

const TRACKS := [Adventure.ADVENTURE, Adventure.TUTORIAL]


static func dir_of(track: String) -> String:
	return LevelData.TUTORIAL_DIR if track == Adventure.TUTORIAL else LevelData.ADVENTURE_DIR


## Listes actuelles : {parcours: [chemins]}.
static func lists() -> Dictionary:
	var out := {}
	for t: String in TRACKS:
		out[t] = Adventure.levels(t)
	return out


## Déplace path à la position index (0 = premier) de son parcours. Renvoie false si rien n'a changé.
static func move_to(path: String, index: int) -> bool:
	var all := lists()
	var track := Adventure.track_of(path)
	var list: Array = all[track]
	var from := list.find(path)
	if from < 0:
		return false
	index = clampi(index, 0, list.size() - 1)
	if index == from:
		return false
	list.remove_at(from)
	list.insert(index, path)
	return _save(all, []) == OK


## Fait passer path dans l'autre parcours, à la fin de la liste (ou à index). Renvoie le nouveau chemin, ""
## en cas d'échec.
static func change_track(path: String, index := -1) -> String:
	var all := lists()
	var from_track := Adventure.track_of(path)
	var to_track: String = Adventure.ADVENTURE if from_track == Adventure.TUTORIAL else Adventure.TUTORIAL
	if not (all[from_track] as Array).has(path):
		return ""
	var target := free_name(dir_of(to_track), path.get_file())
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(target))
	if err != OK:
		push_error("Déplacement impossible : %s -> %s (%s)" % [path, target, error_string(err)])
		return ""
	(all[from_track] as Array).erase(path)
	var dest: Array = all[to_track]
	dest.insert(clampi(index, 0, dest.size()) if index >= 0 else dest.size(), target)
	if _save(all, [[from_track, path.get_file(), to_track, target.get_file()]]) != OK:
		return ""
	for key in ["editor_template", "editor_chosen"]:
		if str(Prefs.get_value(key, "")) == path:
			Prefs.set_value(key, target)
	return target


## Nom libre dans dir : file, sinon file avec un suffixe b, c… (comme original-1-002b.json).
static func free_name(dir: String, file: String) -> String:
	var base := file.get_basename()
	var target := dir.path_join(file)
	var suffix := "b".unicode_at(0)
	while FileAccess.file_exists(target):
		target = dir.path_join("%s%c.json" % [base, suffix])
		suffix += 1
	return target


## Un niveau vient d'être ajouté au parcours de path (Ajouter à l'Aventure) : il se place à la fin.
static func append(path: String) -> void:
	if LevelData.order_data().is_empty():
		return   # pas encore d'ordre enregistré : l'ordre alphabétique place déjà les nouveaux fichiers
	var all := lists()
	var list: Array = all[Adventure.track_of(path)]
	list.erase(path)
	list.append(path)
	_save(all, [])


static func _save(all: Dictionary, new_moves: Array) -> int:
	var old := LevelData.order_data()
	var moves: Array = (old.get("moves", []) as Array).duplicate() if old.get("moves", []) is Array else []
	moves.append_array(new_moves)
	var out := {}
	for t: String in TRACKS:
		out[t] = (all[t] as Array).map(func(p: String) -> String: return p.get_file())
	out["moves"] = moves
	var f := FileAccess.open(LevelData.ORDER_FILE, FileAccess.WRITE)
	if f == null:
		push_error("Écriture impossible : %s" % LevelData.ORDER_FILE)
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(out, "\t", false))
	f.close()
	LevelData.forget_order()
	return OK
