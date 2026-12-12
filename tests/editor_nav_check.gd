extends SceneTree
## Éditeur (12/12) : flèches ◀ ▶ vers le niveau voisin, réorganisation de l'Aventure et du Tutoriel (LevelOrder).
##   godot --path . --script res://tests/editor_nav_check.gd -- [dossier des captures]   (avec fenêtre pour les captures)
## À lancer depuis le projet (res:// modifiable). Tout est remis comme avant : _order.json, fichiers déplacés,
## préférences. RESULT OK si tout passe.

var _out := ""
var _main: Node
var _frame := 0
var _fails: Array[String] = []
var _prefs_backup := {}
var _order_backup := ""
var _had_order := false
var _made: Array[String] = []
var _moved := ""        ## chemin du niveau du Tutoriel passé dans l'Aventure (remis à la fin)
var _tuto_first := ""
var _adv: Array = []    ## Aventure avant la réorganisation par le menu
const NONE := "<absent>"
const PREF_KEYS := ["editor_template", "editor_chosen", "adventure", "tutorial", "level_moves"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	for k in PREF_KEYS:
		_prefs_backup[k] = Prefs.get_value(k, NONE)
	_had_order = FileAccess.file_exists(LevelData.ORDER_FILE)
	if _had_order:
		_order_backup = FileAccess.get_file_as_string(LevelData.ORDER_FILE)
	for i in 3:
		var data := UserLevels.blank(20, 13, true)
		data["name"] = "Test nav %d" % i
		var p := UserLevels.new_path(str(data.name))
		UserLevels.write(p, data)
		_made.append(p)
	_check_order()
	_adv = Adventure.levels(Adventure.ADVENTURE)
	root.size = Vector2i(720, 1280)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
		print("ÉCHEC : ", what)


func _shot(file: String) -> void:
	if _out != "" and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png(_out.path_join(file))


## Ordre, déplacement d'un parcours à l'autre, étoiles qui suivent.
func _check_order() -> void:
	var adv := Adventure.levels(Adventure.ADVENTURE)
	var tuto := Adventure.levels(Adventure.TUTORIAL)
	_tuto_first = tuto[0]
	if not _had_order:
		var sorted := adv.duplicate()
		sorted.sort()
		_expect(adv == sorted, "sans _order.json : ordre alphabétique")
	_expect(LevelOrder.move_to(adv[0], 4), "move_to renvoie true")
	var now := Adventure.levels(Adventure.ADVENTURE)
	_expect(now[4] == adv[0] and now[0] == adv[1] and now.size() == adv.size(), "1er niveau passé en 5e")
	_expect(FileAccess.file_exists(LevelData.ORDER_FILE), "_order.json écrit")
	_expect(not LevelOrder.move_to(now[4], 4), "même place : rien")
	LevelOrder.move_to(adv[0], 0)
	_expect(Adventure.levels(Adventure.ADVENTURE) == adv, "remis en 1er")
	# Étoiles : 3 sur le 1er niveau du Tutoriel, qui passe dans l'Aventure.
	Prefs.set_value(Adventure.TUTORIAL, {_tuto_first.get_file(): 3})
	Prefs.set_value(Adventure.ADVENTURE, {})
	_expect(Adventure.stars(_tuto_first) == 3, "étoiles avant déplacement")
	_moved = LevelOrder.change_track(_tuto_first)
	_expect(_moved != "" and _moved.begins_with(LevelData.ADVENTURE_DIR), "déplacé dans l'Aventure (%s)" % _moved)
	_expect(FileAccess.file_exists(_moved) and not FileAccess.file_exists(_tuto_first), "fichier déplacé")
	_expect(Adventure.levels(Adventure.ADVENTURE).back() == _moved, "à la fin de l'Aventure")
	_expect(Adventure.levels(Adventure.TUTORIAL).size() == tuto.size() - 1, "Tutoriel : un niveau de moins")
	_expect(Adventure.stars(_moved) == 3, "les étoiles ont suivi (%d)" % Adventure.stars(_moved))
	_expect(Adventure.track_of(_moved) == Adventure.ADVENTURE, "parcours d'après le dossier")
	# Nouveau fichier absent de _order.json : rangé après son voisin alphabétique.
	var extra: String = (adv[0] as String).get_basename() + "zz.json"
	DirAccess.copy_absolute(ProjectSettings.globalize_path(adv[0]), ProjectSettings.globalize_path(extra))
	var with_extra := Adventure.levels(Adventure.ADVENTURE)
	_expect(with_extra.find(extra) == with_extra.find(adv[0]) + 1, "nouveau fichier après son voisin")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(extra))


func _process(_delta: float) -> bool:
	_frame += 1
	var cur: Node = _main.get("current")
	var adv := _adv
	match _frame:
		10:
			_main.call("show_editor", {"path": adv[1]})
		16:
			var e := cur as EditorScreen
			_expect(e._nav_label.text.ends_with("2/%d" % adv.size()), "position 2/%d (%s)" % [adv.size(), e._nav_label.text])
			_expect(not e._nav_prev.disabled and not e._nav_next.disabled, "flèches actives")
			_shot("nav_1_editeur.png")
			e.step_level(1)
		20:
			var e := cur as EditorScreen
			_expect(e.path == adv[2], "▶ : niveau suivant (%s)" % e.path)
			_expect(str(Prefs.get_value("editor_template", "")) == adv[2], "menu : niveau retenu")
			e.dirty = true
			e.step_level(-1)
			_expect((_main.get("current") as EditorScreen) == e, "non enregistré : 1er appui sans effet")
			e.step_level(-1)
		24:
			var e := cur as EditorScreen
			_expect(e.path == adv[1], "2e appui : niveau précédent (%s)" % e.path)
			_main.call("show_editor", {"path": adv.back()})
		28:
			var e := cur as EditorScreen
			e.step_level(1)
		32:
			var e := cur as EditorScreen
			_expect(e.path == Adventure.levels(Adventure.TUTORIAL)[0], "après l'Aventure : Tutoriel (%s)" % e.path)
			_expect(e._nav_label.text.begins_with(Lang.t("Tutoriel")), "libellé Tutoriel (%s)" % e._nav_label.text)
			var mine := _made.duplicate()
			mine.sort()
			_main.call("show_editor", {"path": mine[0]})
		36:
			var e := cur as EditorScreen
			_expect(e._nav_prev.disabled or UserLevels.files().size() > 3, "Mes niveaux : position")
			var ev := InputEventKey.new()
			ev.keycode = KEY_RIGHT
			ev.alt_pressed = true
			ev.pressed = true
			Input.parse_input_event(ev)
		40:
			var e := cur as EditorScreen
			var mine := UserLevels.files()
			mine.sort()
			_expect(mine.find(e.path) >= 1, "Alt+→ dans Mes niveaux (%s)" % e.path)
			_main.call("show_editor", {"data": UserLevels.blank(20, 13, true), "path": ""})
		44:
			var e := cur as EditorScreen
			_expect(e._nav_prev.disabled and e._nav_next.disabled, "niveau neuf : flèches grisées")
			Prefs.set_value("editor_template", adv[3])
			_main.call("show_editor_menu")
		50:
			var m := cur as EditorMenu
			m._open_picker()
		54:
			var m := cur as EditorMenu
			_expect(EditorMenu.can_reorder() == (OS.has_feature("pc") and OS.has_feature("editor")), "Réorganiser : PC + éditeur")
			m._reordering = true
			m._fill_picker(-1)
		58:
			var m := cur as EditorMenu
			_shot("nav_2_reorganiser.png")
			m._reorder(adv[3], 0)
		62:
			var m := cur as EditorMenu
			_expect(Adventure.levels(Adventure.ADVENTURE)[0] == adv[3], "liste : 4e niveau passé en 1er")
			_expect(m._option_index(adv[3]) == 1, "numéros recalculés")
			_shot("nav_3_apres.png")
			m._swap_track(adv[3])
		66:
			var m := cur as EditorMenu
			var moved := Adventure.levels(Adventure.TUTORIAL).back() as String
			_expect(moved.get_file() == adv[3].get_file(), "⇄ : à la fin du Tutoriel (%s)" % moved)
			_expect(m._template == moved, "niveau choisi suivi (%s)" % m._template)
			_expect(str(Prefs.get_value("editor_template", "")) == moved, "préférence suivie")
			_shot("nav_4_tutoriel.png")
			# Remise en place des fichiers.
			LevelOrder.change_track(moved)
			LevelOrder.change_track(_moved)
		70:
			_finish()
			return true
	return false


func _finish() -> void:
	for p in _made:
		UserLevels.delete(p)
	var tuto_back := Adventure.levels(Adventure.TUTORIAL)
	_expect(FileAccess.file_exists(_tuto_first), "niveau du Tutoriel revenu (%s)" % _tuto_first)
	_expect(tuto_back.size() > 0, "Tutoriel non vide")
	if _had_order:
		var f := FileAccess.open(LevelData.ORDER_FILE, FileAccess.WRITE)
		f.store_string(_order_backup)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LevelData.ORDER_FILE))
	LevelData.forget_order()
	for k in PREF_KEYS:
		if str(_prefs_backup[k]) == NONE:
			var cfg := ConfigFile.new()
			cfg.load(Prefs.PATH)
			if cfg.has_section_key("prefs", k):
				cfg.erase_section_key("prefs", k)
				cfg.save(Prefs.PATH)
		else:
			Prefs.set_value(k, _prefs_backup[k])
	print("RESULT ", "OK" if _fails.is_empty() else "FAIL (%d)" % _fails.size())
