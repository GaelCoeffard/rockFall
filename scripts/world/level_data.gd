class_name LevelData
extends RefCounted
## Chargement des niveaux JSON de data/levels (format décrit dans docs/LEVEL_FORMAT.md).


## -> {name, rows: PackedStringArray} ou {} si le fichier est illisible.
static func load_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("Niveau introuvable : %s" % path)
		return {}
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or not data.has("rows"):
		push_error("Niveau invalide : %s" % path)
		return {}
	var rules := {}
	var raw: Variant = data.get("rules", {})
	if typeof(raw) == TYPE_DICTIONARY:
		for k: String in raw:
			if k in RULE_KEYS:
				rules[k] = int(raw[k])
	return {"name": str(data.get("name", path.get_file())), "rows": PackedStringArray(data["rows"]), "rules": rules,
		"series": str(data.get("series", "")), "series_name": str(data.get("series_name", "")),
		"series_index": int(data.get("series_index", 0)), "difficulty": int(data.get("difficulty", 0)),
		"description": str(data.get("description", "")),
		# Aventure (phase 8) : quota, durée en secondes, butin des 3 étoiles, vies, conseil affiché.
		"quota": int(data.get("quota", 0)), "time_s": int(data.get("time_s", 0)), "bonus": int(data.get("bonus", 0)),
		"lives": int(data.get("lives", 0)), "hint": str(data.get("hint", "")), "chapter": str(data.get("chapter", ""))}


## Réglages de simulation qu'un niveau peut changer (champ « rules » du JSON, voir docs/LEVEL_FORMAT.md).
const RULE_KEYS := ["magma_check_ticks", "magma_grow_percent", "magma_fast_ticks", "magma_fast_percent",
	"magma_max_cells", "creature_move_ticks", "start_supports", "start_dynamite"]

## Niveaux prédéfinis : data/levels/series/<série>_<difficulté 1 à 5>.json (tools/build_series.gd).
const SERIES_DIR := "res://data/levels/series"

## Grotte générée : « gen:<préréglage> » (standard, small, large ; voir LevelGenerator). La graine de la
## partie choisit la grotte : même graine, même grotte, sur le serveur comme sur chaque téléphone.
const GEN_PREFIX := "gen:"

static var _cache_key := ""
static var _cache := {}


static func is_generated(level: String) -> bool:
	return level.begins_with(GEN_PREFIX)


## Grottes générées proposées dans les menus, dans l'ordre.
static func generated_levels() -> Array:
	return LevelGenerator.PRESET_ORDER.map(func(k: String) -> String: return GEN_PREFIX + k)


## Nom affiché d'un niveau (fichier ou grotte générée).
static func level_name(level: String) -> String:
	if is_generated(level):
		return str(LevelGenerator.params_for(level.substr(GEN_PREFIX.length())).name)
	return str(load_json(level).get("name", level.get_file()))


## Grotte générée (gardée en mémoire : la même est demandée deux fois en ligne). -> comme generate().
static func generated(level: String, seed_value: int) -> Dictionary:
	var key := "%s#%d" % [level, seed_value]
	if key != _cache_key:
		_cache = LevelGenerator.generate_preset(level.substr(GEN_PREFIX.length()), seed_value)
		_cache_key = key
	return _cache


## Lignes et nom du niveau (fichier, ou grotte générée avec la graine). -> {name, rows} ou {}.
static func load_level(level: String, seed_value: int = 1) -> Dictionary:
	if is_generated(level):
		var g := generated(level, seed_value)
		return {"name": g.name, "rows": g.rows, "rules": {}}
	return load_json(level)


## Réglages de GameSimulation pour une partie sur ce niveau : ceux du niveau (« rules »), la durée et le mode
## (phase 8 : mode_id, quota ; en Aventure, quota, butin des étoiles et vies viennent du niveau).
static func sim_options(level: String, seed_value: int, duration_ticks: int, mode := "rush", quota := 0) -> Dictionary:
	var data := load_level(level, seed_value)
	var out: Dictionary = data.get("rules", {}).duplicate()
	out["duration_ticks"] = duration_ticks
	out["mode_id"] = mode
	out["quota"] = quota
	if mode == "adventure":
		out["quota"] = int(data.get("quota", 0))
		out["bonus"] = int(data.get("bonus", 0))
		out["lives"] = int(data.get("lives", 0))
	return out


# --- Aventure solo (phase 8) ----------------------------------------------------------------------

## Niveaux de l'Aventure : data/levels/adventure/original-*.json (les niveaux de Gaël), dans l'ordre.
const ADVENTURE_DIR := "res://data/levels/adventure"
## Niveaux du Tutoriel (07/12, ex-Aventure 01 à 16) : data/levels/tutorial/NN.json (tools/build_adventure.gd).
const TUTORIAL_DIR := "res://data/levels/tutorial"


static func adventure_files() -> Array:
	return ordered_files(ADVENTURE_DIR, "adventure")


static func tutorial_files() -> Array:
	return ordered_files(TUTORIAL_DIR, "tutorial")


## Ordre de l'Aventure et du Tutoriel (12/12), réglé dans l'éditeur sur PC (LevelOrder) :
## {"adventure": [fichiers], "tutorial": [fichiers], "moves": [[parcours, fichier, parcours, fichier], ...]}.
## « moves » garde les niveaux passés d'un parcours à l'autre : Adventure y fait suivre les étoiles des joueurs.
## Fichier absent : ordre alphabétique. Le « _ » l'écarte des grottes (menu_entries) ; il part à l'export.
const ORDER_FILE := "res://data/levels/_order.json"
static var _order: Variant = null


static func order_data() -> Dictionary:
	if _order == null:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ORDER_FILE)) \
			if FileAccess.file_exists(ORDER_FILE) else null
		_order = parsed if parsed is Dictionary else {}
	return _order


## Après une écriture de ORDER_FILE.
static func forget_order() -> void:
	_order = null


## Fichiers d'un parcours dans l'ordre de ORDER_FILE ; un fichier qui n'y est pas encore (niveau ajouté) se
## range juste après son voisin alphabétique (original-1-002b après original-1-002).
static func ordered_files(dir_path: String, key: String) -> Array:
	var files := json_files(dir_path)
	var listed: Variant = order_data().get(key, [])
	if not listed is Array or (listed as Array).is_empty():
		return files
	var left := {}
	for f: String in files:
		left[f.get_file()] = f
	var out := []
	for name: Variant in listed:
		if left.has(str(name)):
			out.append(left[str(name)])
			left.erase(str(name))
	for f: String in files:
		var name := f.get_file()
		if not left.has(name):
			continue
		var at := 0
		var best := ""
		for i in out.size():
			var other: String = (out[i] as String).get_file()
			if other < name and other > best:
				best = other
				at = i + 1
		out.insert(at, f)
	return out


## Fichiers .json d'un dossier de res:// (aussi après export : suffixe .remap), triés.
static func json_files(dir_path: String) -> Array:
	var out := []
	var dir := DirAccess.open(dir_path)
	if dir != null:
		for f in dir.get_files():
			var file := f.trim_suffix(".remap")
			if file.ends_with(".json"):
				out.append(dir_path.path_join(file))
	out.sort()
	return out


static func load_world(path: String, seed_value: int = 1) -> GridWorld:
	var level := load_level(path, seed_value)
	return GridWorld.from_rows(level["rows"]) if not level.is_empty() else null


## Fichiers des niveaux prédéfinis, triés.
static func series_files() -> Array:
	var out := []
	var dir := DirAccess.open(SERIES_DIR)
	if dir != null:
		for f in dir.get_files():
			var file := f.trim_suffix(".remap")
			if file.ends_with(".json"):
				out.append(SERIES_DIR.path_join(file))
	out.sort()
	return out


## Séries de niveaux prédéfinis, dans l'ordre : [{id, name, description}].
static func series_list() -> Array:
	var found := {}
	for path in series_files():
		var info := split_series(path)
		if info.is_empty() or found.has(info[0]):
			continue
		var data := load_json(path)
		found[info[0]] = {"id": info[0], "name": data.series_name if data.series_name != "" else info[0],
			"description": data.description, "index": data.series_index}
	var out := found.values()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.index < b.index)
	return out


static func series_path(id: String, difficulty: int) -> String:
	return SERIES_DIR.path_join("%s_%d.json" % [id, clampi(difficulty, 1, 5)])


## [série, difficulté] si path est un niveau prédéfini, sinon [].
static func split_series(path: String) -> Array:
	if not path.begins_with(SERIES_DIR + "/"):
		return []
	var base := path.get_file().get_basename()
	var cut := base.rfind("_")
	if cut < 0:
		return []
	return [base.substr(0, cut), int(base.substr(cut + 1))]


# --- Menus ------------------------------------------------------------------------------------------

## Textes de DIFFICULTIES, pour l'outil d'extraction : traduits par le sélecteur.
static func _i18n() -> void:
	Lang.mark("1 · Facile")
	Lang.mark("5 · Extrême")


const DIFFICULTIES := [["1 · Facile", 1], ["2", 2], ["3", 3], ["4", 4], ["5 · Extrême", 5]]


## Choix « Grotte » des menus : [[texte, valeur]] ; valeur = « gen:… », « series:<id> » ou chemin d'un fichier
## de data/levels (sauf ceux qui commencent par « _ », réservés aux tests). with_user : ajoute les grottes
## multijoueur créées avec l'éditeur (user://levels, hors ligne seulement : le serveur ne les a pas).
static func menu_entries(with_user := false) -> Array:
	var out := generated_levels().map(func(l: String) -> Array: return [level_name(l), l])
	for s: Dictionary in series_list():
		out.append([s.name, "series:" + str(s.id)])
	var files := []
	var dir := DirAccess.open("res://data/levels")
	if dir != null:
		for f in dir.get_files():
			var file := f.trim_suffix(".remap")
			if file.ends_with(".json") and not file.begins_with("_"):
				files.append("res://data/levels/" + file)
	files.sort()
	for path in files:
		out.append([level_name(path), path])
	if with_user:
		for path: String in UserLevels.files():
			var data := load_json(path)
			if not data.is_empty() and not UserLevels.is_adventure(Array(data.rows)):
				out.append(["★ " + str(data.name), path])
	return out


## Valeur de menu correspondant au niveau level (pour un niveau prédéfini : sa série).
static func entry_of(level: String) -> String:
	var info := split_series(level)
	return "series:" + str(info[0]) if not info.is_empty() else level


## Niveau à jouer pour une valeur de menu et une difficulté (utilisée seulement pour une série).
static func resolve(entry: String, difficulty: int) -> String:
	return series_path(entry.substr(7), difficulty) if entry.begins_with("series:") else entry
