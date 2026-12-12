class_name UserLevels
extends RefCounted
## Niveaux créés avec l'éditeur, enregistrés sur l'appareil (user://levels/*.json), au même format que les niveaux
## du jeu (docs/LEVEL_FORMAT.md). Un niveau avec une sortie X se joue comme l'Aventure (quota, temps, vies) ;
## sans sortie, c'est une grotte multijoueur (extractions E), proposée aussi dans le menu Hors ligne.
## Le brouillon (user://editor_draft.json) garde le niveau en cours d'édition : il sert au bouton « Tester » et
## survit à une fermeture de l'application.

const DIR := "user://levels"
const DRAFT := "user://editor_draft.json"

## Tailles proposées pour un nouveau niveau : [libellé, largeur, hauteur].
const SIZES := [["Petit 20 × 13", 20, 13], ["Moyen 30 × 18", 30, 18], ["Série 40 × 24", 40, 24],
	["Grand 40 × 40", 40, 40]]
const MIN_SIZE := 6
const MAX_SIZE := 80


static func files() -> Array:
	var out := []
	var dir := DirAccess.open(DIR)
	if dir != null:
		for f in dir.get_files():
			if f.ends_with(".json"):
				out.append(DIR.path_join(f))
	out.sort_custom(func(a: String, b: String) -> bool:
		return FileAccess.get_modified_time(a) > FileAccess.get_modified_time(b))
	return out


## Niveaux officiels (data/levels, res://) modifiables : seulement quand le jeu est lancé depuis l'éditeur
## Godot (ailleurs, res:// est en lecture seule).
static func official_allowed() -> bool:
	return OS.has_feature("editor")


## Prochain fichier de l'Aventure : data/levels/adventure/NN.json.
static func next_adventure_path() -> String:
	var n := LevelData.adventure_files().size() + 1
	while FileAccess.file_exists(LevelData.ADVENTURE_DIR.path_join("%02d.json" % n)):
		n += 1
	return LevelData.ADVENTURE_DIR.path_join("%02d.json" % n)


static func is_user_level(path: String) -> bool:
	return path.begins_with(DIR + "/") or path == DRAFT


## Lit le fichier tel quel (tous les champs, pour les garder à l'enregistrement). {} si illisible.
static func read(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {}
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or not data.has("rows"):
		return {}
	var d: Dictionary = data
	d["rows"] = Array(d["rows"]).map(func(r: Variant) -> String: return str(r))
	return d


## Grotte vide : pourtour de murs, terre, départ en haut à gauche ; sortie en bas à droite pour l'Aventure,
## sinon une extraction au centre.
static func blank(width: int, height: int, adventure: bool) -> Dictionary:
	var rows := []
	for y in height:
		var row := ""
		for x in width:
			row += "#" if x == 0 or y == 0 or x == width - 1 or y == height - 1 else ":"
		rows.append(row)
	rows[1] = rows[1].substr(0, 1) + "1" + rows[1].substr(2)
	if adventure:
		rows[height - 2] = rows[height - 2].substr(0, width - 2) + "X" + rows[height - 2].substr(width - 1)
	else:
		@warning_ignore("integer_division")
		var cy := height / 2
		@warning_ignore("integer_division")
		var cx := width / 2
		rows[cy] = rows[cy].substr(0, cx) + "E" + rows[cy].substr(cx + 1)
	return {"name": Lang.t("Ma grotte"), "version": 1, "quota": 0, "time_s": 150, "lives": 0, "hint": "", "rules": {},
		"rows": rows}


static func is_adventure(rows: Array) -> bool:
	for r: String in rows:
		if r.contains("X"):
			return true
	return false


## Enregistre data (rows, name…) dans path ; complète « version » et « bonus » (butin des 3 étoiles : tout le
## butin du niveau, sauf seuil choisi dans l'éditeur, voir EditorScreen.level()).
## Renvoie OK ou un code d'erreur.
static func write(path: String, data: Dictionary) -> int:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var out := data.duplicate(true)
	out["version"] = 1
	var world := GridWorld.from_rows(PackedStringArray(out.rows))
	if world != null and int(out.get("bonus", 0)) <= 0:
		out["bonus"] = LevelCheck.value(world)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(out, " ", false))
	f.close()
	return OK


## Nouveau chemin libre pour un niveau nommé name : user://levels/<nom simplifié>[_2…].json
static func new_path(name: String) -> String:
	var slug := ""
	for ch in name.to_lower().strip_edges():
		var plain := _plain(ch)
		if (plain >= "a" and plain <= "z") or (plain >= "0" and plain <= "9"):
			slug += plain
		elif not slug.ends_with("_") and slug != "":
			slug += "_"
	slug = slug.trim_suffix("_").left(32)
	if slug == "":
		slug = "niveau"
	var path := DIR.path_join(slug + ".json")
	var n := 2
	while FileAccess.file_exists(path):
		path = DIR.path_join("%s_%d.json" % [slug, n])
		n += 1
	return path


static func _plain(ch: String) -> String:
	const ACCENTS := {"à": "a", "â": "a", "ä": "a", "é": "e", "è": "e", "ê": "e", "ë": "e", "î": "i", "ï": "i",
		"ô": "o", "ö": "o", "ù": "u", "û": "u", "ü": "u", "ç": "c", "œ": "oe", "æ": "ae"}
	return ACCENTS.get(ch, ch)


static func delete(path: String) -> void:
	DirAccess.remove_absolute(path)


# --- Brouillon ---------------------------------------------------------------------------------------------

## Brouillon : le niveau, plus « _path » (fichier d'origine, "" si jamais enregistré) et « _dirty ».
static func save_draft(data: Dictionary, path: String, dirty: bool) -> void:
	var d := data.duplicate(true)
	d["_path"] = path
	d["_dirty"] = dirty
	write(DRAFT, d)


static func load_draft() -> Dictionary:
	return read(DRAFT) if FileAccess.file_exists(DRAFT) else {}


static func clear_draft() -> void:
	if FileAccess.file_exists(DRAFT):
		DirAccess.remove_absolute(DRAFT)


# --- Parties ------------------------------------------------------------------------------------------------

## Skin imposé pour tester un niveau depuis l'éditeur (PC), -1 : celui du profil. Voir EditorScreen._skin_settings().
static func test_look() -> int:
	return int(Prefs.get_value("editor_test_look", -1))


## Configuration de GameScreen pour jouer le niveau path. back : « edit » (retour dans l'éditeur, brouillon) ou
## « list » (retour à la liste « Mes niveaux »). Aventure s'il y a une sortie (sans enregistrer d'étoiles), sinon
## une Ruée avec un bot Normal sur chacun des autres départs.
static func play_config(path: String, back: String) -> Dictionary:
	var data := LevelData.load_json(path)
	var rows: PackedStringArray = data.get("rows", PackedStringArray())
	var nick := str(Prefs.get_value("name", Lang.t("Mineur")))
	# Test depuis l'éditeur sur PC : skin choisi dans les réglages (tous, même bloqués), porté aussi par les bots.
	var forced := test_look() if back == "edit" and OS.has_feature("pc") else -1
	var players := [{"id": 1, "name": nick if nick != "" else Lang.t("Mineur"), "bot": -1,
		"look": forced if forced >= 0 else MinerSkins.selected()}]
	var adventure := is_adventure(Array(rows))
	if not adventure:
		var world := GridWorld.from_rows(rows)
		for i in range(1, world.spawns.size() if world != null else 1):
			var bot := {"id": -(i + 1), "name": "Bot %s" % BotController.LEVEL_NAMES[1], "bot": 1}
			if forced >= 0:
				bot["look"] = forced
			players.append(bot)
	var secs := int(data.get("time_s", 0))
	if secs <= 0:
		secs = 150 if adventure else 300
	return {
		"level": path,
		"mode": "adventure" if adventure else "rush",
		"duration_ticks": maxi(30, secs) * GameConfig.TICK_RATE,
		"seed": int(Time.get_unix_time_from_system()) & 0x7FFFFFFF,
		"players": players,
		"editor": back,
	}


## Libellés de SIZES, pour l'outil d'extraction (tools/i18n_extract.gd) : traduits par le sélecteur.
static func _i18n() -> void:
	Lang.mark("Petit 20 × 13")
	Lang.mark("Moyen 30 × 18")
	Lang.mark("Série 40 × 24")
	Lang.mark("Grand 40 × 40")
