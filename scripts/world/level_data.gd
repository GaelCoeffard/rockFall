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
	return {"name": str(data.get("name", path.get_file())), "rows": PackedStringArray(data["rows"])}


static func load_world(path: String) -> GridWorld:
	var level := load_json(path)
	return GridWorld.from_rows(level["rows"]) if not level.is_empty() else null
