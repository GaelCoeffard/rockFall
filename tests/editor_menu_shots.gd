extends SceneTree
## Menu de l'éditeur (10/12) : liste complète des niveaux du jeu, choix gardé d'une visite à l'autre.
##   godot --path . --script res://tests/editor_menu_shots.gd -- [dossier des captures]   (avec fenêtre)
## Les préférences touchées et les niveaux de test sont remis comme avant. RESULT OK si tout passe.

var _out := ""
var _main: Node
var _frame := 0
var _fails: Array[String] = []
var _prefs_backup := {}
var _made: Array[String] = []
var _target := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	for k in ["editor_template", "editor_chosen"]:
		_prefs_backup[k] = Prefs.get_value(k, "")
	for i in 14:
		var data := UserLevels.blank(20, 13, i % 2 == 0)
		data["name"] = "Test menu %02d" % i
		var p := UserLevels.new_path(str(data.name))
		UserLevels.write(p, data)
		_made.append(p)
	Prefs.set_value("editor_template", "")
	Prefs.set_value("editor_chosen", _made[11])
	root.size = Vector2i(720, 1280)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
		print("ÉCHEC : ", what)


func _shot(file: String) -> void:
	if _out != "":
		root.get_texture().get_image().save_png(_out.path_join(file))


func _process(_delta: float) -> bool:
	_frame += 1
	var cur: Node = _main.get("current")
	match _frame:
		10:
			_main.call("show_editor_menu")
		20:
			var m := cur as EditorMenu
			_expect(m._chosen == _made[11], "niveau perso retenu (%s)" % m._chosen)
			_shot("menu_1_retour.png")
			m._template_label.pressed.emit()
		26:
			var m := cur as EditorMenu
			_expect(m._picker != null, "liste ouverte")
			_shot("menu_2_liste.png")
			for b: Node in m._picker.find_children("*", "Button", true, false):
				if (b as Button).text == "Tutoriel":
					(b as Button).pressed.emit()
		30:
			_shot("menu_3_tutoriel.png")
			var m := cur as EditorMenu
			var adv := Adventure.levels(Adventure.ADVENTURE)
			_target = adv[11]
			for b: Node in m._picker.find_children("*", "Button", true, false):
				if (b as Button).text.begins_with("12 · ") and (b as Button).text.contains(LevelData.load_json(_target).name):
					(b as Button).pressed.emit()
					break
		34:
			var m := cur as EditorMenu
			_expect(m._picker == null, "liste fermée après le choix")
			_expect(m._template == _target, "Aventure 12 choisi (%s)" % m._template)
			m._step_template(1)
			_expect(m._template == Adventure.levels(Adventure.ADVENTURE)[12], "flèche : niveau suivant")
		37:
			_shot("menu_4_choisi.png")
			_main.call("show_main_menu")
		40:
			_main.call("show_editor_menu")
		46:
			var m := cur as EditorMenu
			_expect(m._template == Adventure.levels(Adventure.ADVENTURE)[12], "choix gardé au retour (%s)" % m._template)
			m._template_label.pressed.emit()
		52:
			_shot("menu_5_liste_retour.png")
			(cur as EditorMenu).go_back()
		55:
			_expect(cur is EditorMenu and (cur as EditorMenu)._picker == null, "retour : ferme la liste")
			for p in _made:
				UserLevels.delete(p)
			for k: String in _prefs_backup:
				Prefs.set_value(k, _prefs_backup[k])
			print("RESULT ", "OK" if _fails.is_empty() else "ÉCHEC (%d)" % _fails.size())
			quit(0 if _fails.is_empty() else 1)
	return false
