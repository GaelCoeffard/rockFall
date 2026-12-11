extends SceneTree
## Annuler / rétablir de l'éditeur : tuiles, réglages (une étape par champ), taille, raccourcis clavier,
## historique gardé pendant « Tester ».   godot --headless --path . --script res://tests/editor_undo_check.gd
## RESULT OK si tout passe.

var _fails: Array[String] = []
var _frame := 0
var _ed: EditorScreen
var _draft_backup := ""


func _initialize() -> void:
	if FileAccess.file_exists(UserLevels.DRAFT):
		_draft_backup = FileAccess.get_file_as_string(UserLevels.DRAFT)
	_ed = EditorScreen.new()
	_ed.source = {"data": UserLevels.blank(20, 13, true), "path": ""}
	root.add_child(_ed)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)
		print("ÉCHEC : ", what)


func _key(code: Key, shift := false) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.ctrl_pressed = true
	k.shift_pressed = shift
	k.pressed = true
	root.push_input(k)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 3:
		var ed := _ed
		var rows0 := ed.canvas.rows.duplicate()
		_expect(ed._undo_button.disabled and ed._redo_button.disabled, "boutons grisés au départ")
		# Tuile : comme un trait du crayon.
		var before := ed.canvas.rows.duplicate()
		ed.canvas.put(Vector2i(3, 3), "r")
		ed.canvas.edited.emit(before)
		_expect(not ed._undo_button.disabled, "annuler actif")
		# Réglages : nom tapé lettre par lettre = une seule étape ; quota = une autre.
		ed._open_settings()
		for t in ["A", "Ab", "Abc"]:
			ed.data["name"] = t
			ed._setting_changed("name")
		ed.data["quota"] = 10
		ed._setting_changed("quota")
		ed.data["quota"] = 15
		ed._setting_changed("quota")
		ed._close_settings()
		ed.resize_grid(25, 15)
		_expect(ed.canvas.grid_size() == Vector2i(25, 15), "taille changée")
		ed.undo()
		_expect(ed.canvas.grid_size() == Vector2i(20, 13), "annuler la taille")
		ed.undo()
		_expect(int(ed.data.get("quota", 0)) == 0 and str(ed.data.name) == "Abc", "annuler le quota (%s)" % [ed.data])
		ed.undo()
		_expect(str(ed.data.name) != "Abc" and ed.canvas.rows[3][3] == "r", "annuler le nom d'un coup")
		_key(KEY_Z)
		_expect(ed.canvas.rows == rows0, "Ctrl+Z annule la tuile")
		_expect(ed._undo_button.disabled, "plus rien à annuler")
		_key(KEY_Y)
		_expect(ed.canvas.rows[3][3] == "r", "Ctrl+Y rétablit la tuile")
		_key(KEY_Z, true)
		_expect(str(ed.data.name) == "Abc", "Ctrl+Maj+Z rétablit le nom")
		# Undo avec la fenêtre des réglages ouverte : reconstruite avec les bonnes valeurs.
		ed._open_settings()
		ed.undo()
		_expect(ed._settings != null and str(ed.data.name) != "Abc", "annuler, réglages ouverts")
		ed.redo()
		ed._close_settings()
		# Nouvelle modif : vide « rétablir ».
		before = ed.canvas.rows.duplicate()
		ed.canvas.put(Vector2i(4, 4), "#")
		ed.canvas.edited.emit(before)
		_expect(ed._redo.is_empty() and ed._redo_button.disabled, "nouvelle modif vide rétablir")
		# Tester puis retour : l'historique suit.
		var n := ed._undo.size()
		ed._kept = {"path": ed.path, "undo": ed._undo.duplicate(), "redo": ed._redo.duplicate()}
		ed.queue_free()
		_ed = EditorScreen.new()
		_ed.source = {"draft": true}
		root.add_child(_ed)
	elif _frame == 6:
		_expect(_ed._undo.size() == 3, "historique gardé après Tester (%d)" % _ed._undo.size())
		_ed.undo()
		_expect(_ed.canvas.rows[4][4] != "#", "annuler après Tester")
		if _draft_backup != "":
			var f := FileAccess.open(UserLevels.DRAFT, FileAccess.WRITE)
			f.store_string(_draft_backup)
		else:
			UserLevels.clear_draft()
		print("RESULT OK" if _fails.is_empty() else "RESULT ÉCHEC (%d)" % _fails.size())
		quit(0 if _fails.is_empty() else 1)
	return false
