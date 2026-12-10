extends SceneTree
## Éditeur de niveaux : contrôles de la logique (grille, remplissage, enregistrement, contrôles, configuration
## de partie), puis parcours de l'interface avec des appuis simulés (souris émulée en tactile) et captures.
##   godot --path . --script res://tests/editor_check.gd -- [dossier des captures]   (avec fenêtre)
## Le niveau de test est supprimé à la fin ; le brouillon de l'éditeur est remis comme avant.
## RESULT OK si tout passe.

var _out := ""
var _main: Node
var _frame := 0
var _fails: Array[String] = []
var _draft_backup := ""
var _saved_path := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	if FileAccess.file_exists(UserLevels.DRAFT):
		_draft_backup = FileAccess.get_file_as_string(UserLevels.DRAFT)
	_logic()
	root.size = Vector2i(720, 1280)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
		print("ÉCHEC : ", what)


func _logic() -> void:
	var blank := UserLevels.blank(20, 13, true)
	var rows := PackedStringArray(blank.rows)
	_expect(GridWorld.from_rows(rows) != null, "grotte vide lisible")
	var check := LevelCheck.editor(rows, 0, {})
	_expect(check.errors.is_empty(), "grotte vide sans erreur (%s)" % [check.errors])
	var canvas := LevelCanvas.new()
	canvas.set_rows(rows)
	canvas.put(Vector2i(5, 5), "1")
	_expect(canvas.char_at(Vector2i(1, 1)) == ".", "départ déplacé : l'ancien devient vide")
	_expect(canvas.char_at(Vector2i(5, 5)) == "1", "départ posé")
	canvas.brush = "."
	canvas.tool = LevelCanvas.Tool.FILL
	canvas._begin_stroke(Vector2i(3, 3), ".")
	canvas._end_stroke()
	_expect(canvas.char_at(Vector2i(10, 8)) == "." and canvas.char_at(Vector2i(0, 0)) == "#", "remplissage de la terre")
	var multi := UserLevels.blank(20, 13, false)
	check = LevelCheck.editor(PackedStringArray(multi.rows), 0, {})
	_expect(check.errors.is_empty(), "grotte multijoueur sans erreur")
	var no_exit := PackedStringArray(multi.rows)
	no_exit[6] = no_exit[6].replace("E", ":")
	_expect(not LevelCheck.editor(no_exit, 0, {}).errors.is_empty(), "sans sortie ni extraction : erreur")
	var floating := PackedStringArray(blank.rows)
	floating[3] = floating[3].substr(0, 4) + "O" + floating[3].substr(5)
	floating[4] = floating[4].substr(0, 4) + "." + floating[4].substr(5)
	_expect(not LevelCheck.editor(floating, 0, {}).warnings.is_empty(), "rocher au-dessus du vide : avertissement")
	_expect(UserLevels.new_path("Été à la mine !").get_file() == "ete_a_la_mine.json", "nom de fichier simplifié")
	canvas.free()


## Position dans la fenêtre d'un point de la vue (la fenêtre peut être plus petite : mise à l'échelle).
func _win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func _tap(p: Vector2, pressed: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.position = _win(p)
	t.pressed = pressed
	Input.parse_input_event(t)


func _drag(p: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = 0
	d.position = _win(p)
	Input.parse_input_event(d)


func _click(p: Vector2) -> void:
	for pressed in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.position = _win(p)
		b.global_position = _win(p)
		b.pressed = pressed
		Input.parse_input_event(b)


func _shot(file: String) -> void:
	if _out == "":
		return
	root.get_texture().get_image().save_png(_out.path_join(file))


func _process(_delta: float) -> bool:
	_frame += 1
	var cur: Node = _main.get("current")
	match _frame:
		10:
			_main.call("show_editor_menu")
		20:
			_shot("editor_menu.png")
			_main.call("show_editor", {"data": UserLevels.blank(20, 13, true), "path": ""})
		30:
			var ed := cur as EditorScreen
			_expect(ed != null, "écran de l'éditeur ouvert")
			# Choisir le rubis dans la palette, puis tracer une ligne sur la grille.
			var pal := ed.palette
			var i := 0
			for it: Array in EditorArt.ITEMS:
				if it[0] == "r":
					break
				i += 1
			_click(pal.get_global_rect().position + pal._rect(i).get_center())
		32:
			var ed := cur as EditorScreen
			_expect(ed.canvas.brush == "r", "palette : rubis choisi (%s)" % ed.canvas.brush)
			var cv := ed.canvas
			var a := cv.get_global_rect().position + cv.origin + Vector2(3.5, 6.5) * cv.cell_px
			_tap(a, true)
		33:
			var cv := (cur as EditorScreen).canvas
			_drag(cv.get_global_rect().position + cv.origin + Vector2(9.5, 6.5) * cv.cell_px)
		34:
			var cv := (cur as EditorScreen).canvas
			_tap(cv.get_global_rect().position + cv.origin + Vector2(9.5, 6.5) * cv.cell_px, false)
		36:
			var ed := cur as EditorScreen
			_expect(ed.canvas.rows[6].substr(3, 7) == "rrrrrrr", "trait de rubis (%s)" % ed.canvas.rows[6])
			_expect(ed.dirty, "niveau modifié")
			ed.undo()
			_expect(ed.canvas.rows[6].substr(3, 7) == ":::::::", "annuler")
			ed.redo()
			_expect(ed.canvas.rows[6].substr(3, 7) == "rrrrrrr", "rétablir")
			ed.data["name"] = "Test éditeur auto"
			ed.data["quota"] = 30
			ed.save()
			_saved_path = ed.path
			_expect(FileAccess.file_exists(_saved_path), "niveau enregistré")
			var saved := LevelData.load_json(_saved_path)
			_expect(int(saved.quota) == 30 and int(saved.bonus) == 70, "quota et butin enregistrés (%d, %d)" % [saved.quota, saved.bonus])
			# Seuil des 3 étoiles choisi à la main : gardé à l'enregistrement et relu tel quel ; 0 = tout le butin.
			ed.data["bonus"] = 55
			ed.save()
			_expect(int(LevelData.load_json(_saved_path).bonus) == 55, "seuil des 3 étoiles enregistré")
			var again := EditorScreen.new()
			again.source = {"path": _saved_path}
			again._load_source()
			_expect(int(again.data.bonus) == 55, "seuil des 3 étoiles relu (%d)" % int(again.data.bonus))
			again.free()
			ed.data["bonus"] = 0
			ed.save()
			_expect(int(LevelData.load_json(_saved_path).bonus) == 70, "seuil remis sur tout le butin")
		45:
			_shot("editor_screen.png")
			(cur as EditorScreen)._open_settings()
		50:
			_shot("editor_settings.png")
			(cur as EditorScreen)._close_settings()
			(cur as EditorScreen)._test()
		80:
			# Pas de type GameScreen ici : il dépend de l'autoload Net, absent à la compilation d'un --script.
			var g: Variant = cur
			_expect(g.has_method("from_editor") and g.adventure() and g.from_editor(), "test du niveau en Aventure")
			_shot("editor_test.png")
			g.editor_requested.emit()
		90:
			var ed := cur as EditorScreen
			_expect(ed != null and ed.path == _saved_path, "retour dans l'éditeur sur le même niveau")
			_expect(ed != null and ed.canvas.rows[6].substr(3, 7) == "rrrrrrr", "grille gardée après le test")
			ed._on_back()
		95:
			_expect(cur is EditorMenu, "retour à « Mes niveaux »")
			_shot("editor_menu_2.png")
		100:
			if _saved_path != "":
				UserLevels.delete(_saved_path)
			if _draft_backup != "":
				var f := FileAccess.open(UserLevels.DRAFT, FileAccess.WRITE)
				f.store_string(_draft_backup)
			else:
				UserLevels.clear_draft()
			print("RESULT ", "OK" if _fails.is_empty() else "ÉCHEC (%d)" % _fails.size())
			quit(0 if _fails.is_empty() else 1)
	return false
