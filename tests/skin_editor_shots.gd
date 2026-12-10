extends SceneTree
## Éditeur de skins (PC, 10/12) : ouverture depuis le menu de l'éditeur, choix, lecture, décalage d'une image.
##   godot --path . --script res://tests/skin_editor_shots.gd -- [dossier des captures]   (avec fenêtre)
## Les planches du projet ne sont pas touchées : les enregistrements vont dans user://skin_editor_test.
## RESULT OK si tout passe.

const SkinEditor := preload("res://scripts/editor/skin_editor.gd")
const ROOT := "user://skin_editor_test"

var _out := ""
var _main: Node
var _frame := 0
var _fails: Array[String] = []
var _ed: Control
var _before: Image
var _before_mask: Image


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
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


func _scroll(to_end: bool) -> void:
	var sc := _ed.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	sc.scroll_vertical = 100000 if to_end else 0


func _process(_delta: float) -> bool:
	_frame += 1
	var cur: Node = _main.get("current")
	match _frame:
		10:
			_main.call("show_editor_menu")
		16:
			var found := false
			for b: Node in cur.find_children("*", "Button", true, false):
				if (b as Button).text == "Skins":
					found = true
					(b as Button).pressed.emit()
			_expect(found, "bouton Skins dans le menu de l'éditeur")
		22:
			_ed = cur as Control
			_expect(_ed != null and _ed.get_script() == SkinEditor, "éditeur de skins ouvert")
			_ed.write_root = ProjectSettings.globalize_path(ROOT)
			DirAccess.make_dir_recursive_absolute(_ed.write_root)
			# Mineur, casque à lampe, face, image 1 à l'arrêt
			_ed._gender = 0
			_ed._costume = 0
			_ed._helmet = 0
			_ed._apply_combo()
			_ed._set_frame(1, true)
		30:
			_shot("skins_1_mineur_face.png")
			var f: String = _ed._files_text()
			_expect(f.contains("body.png") and f.contains("suit.png") and f.contains("helmet.png")
				and f.contains("helmet_mask.png"), "noms des planches : " + f)
			# Femme, viking, cornes, profil droit, pelure
			_ed._gender = 1
			_ed._costume = 2
			_ed._helmet = 2
			_ed._row = 2
			_ed._onion = true
			_ed._apply_combo()
			_ed._set_frame(2, true)
		38:
			_shot("skins_2_femme_viking_droite.png")
			var f: String = _ed._files_text()
			_expect(f.contains("femme/body_cornes.png") and f.contains("femme/hair_cornes.png")
				and f.contains("femme/viking_suit.png") and f.contains("femme/cornes_hat.png")
				and f.contains("femme/body_mask.png"), "planches de la femme : " + f)
			# Retouche : homme, heaume, face, image 2 -> 2 px à gauche puis 1 px vers le haut
			# copie de l'original dans le dossier de test (pour vérifier la sauvegarde), avant de le lire
			var hat := "res://assets/sprites/miner/chevalier_hat.png"
			var dst := ProjectSettings.globalize_path(ROOT).path_join(hat.trim_prefix("res://"))
			DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
			DirAccess.copy_absolute(ProjectSettings.globalize_path(hat), dst)
			DirAccess.remove_absolute(dst.get_base_dir().path_join("chevalier_hat_mask.png"))
			_ed._gender = 0
			_ed._costume = 3
			_ed._helmet = 3
			_ed._row = 0
			_ed._onion = false
			_ed._apply_combo()
			_ed._set_frame(1, true)
			_expect(_ed._layers.hat.path == hat, "heaume : " + str(_ed._layers.hat.path))
			_before = _ed.image(hat).duplicate()
			_before_mask = _ed.image(_ed._layers.hat.mask).duplicate()
			_ed.shift(Vector2i(-2, 0))
			_ed.shift(Vector2i(0, -1))
			_ed.shift(Vector2i(5, 5))
			_ed.undo_last()
		44:
			_scroll(true)
		48:
			_shot("skins_3_decalage.png")
			var hat: String = _ed._layers.hat.path
			var img: Image = _ed.image(hat)
			var mask: Image = _ed.image(_ed._layers.hat.mask)
			var other_ok := true
			for y in img.get_height():
				for x in img.get_width():
					var in_cell := x >= 128 and x < 256 and y < 160
					if not in_cell and img.get_pixel(x, y) != _before.get_pixel(x, y):
						other_ok = false
			_expect(other_ok, "seule la case (2, face) a changé")
			var cell_ok := true
			for y in range(1, 159):
				for x in range(0, 126):
					if img.get_pixel(128 + x, y - 1) != _before.get_pixel(128 + x + 2, y):
						cell_ok = false
					if mask.get_pixel(128 + x, y - 1) != _before_mask.get_pixel(128 + x + 2, y):
						cell_ok = false
			_expect(cell_ok, "case décalée de 2 px à gauche et 1 px vers le haut, masque compris")
			_ed.save_all()
			var out := ProjectSettings.globalize_path(ROOT)
			var saved := Image.load_from_file(out.path_join(hat.trim_prefix("res://")))
			_expect(saved != null and saved.get_data() == img.get_data(), "planche enregistrée")
			_expect(FileAccess.file_exists(out.path_join(str(_ed._layers.hat.mask).trim_prefix("res://"))), "masque enregistré")
			_expect(FileAccess.file_exists(out.path_join("output/skins_sauvegardes/journal.txt")), "journal")
			var backup := str(_ed._backed_up.get(hat, ""))
			var b := Image.load_from_file(backup) if backup != "" else null
			_expect(b != null and b.get_data() == _before.get_data(), "original sauvegardé (%s)" % backup)
			_expect(FileAccess.get_file_as_string(out.path_join("output/skins_sauvegardes/journal.txt")).contains("2 px à gauche"),
				"journal : décalage noté")
		50:
			# Seuil d'étoiles : tenue viking (25) -> 27, écrit dans la copie de test de miner_skins.gd
			var src := FileAccess.get_file_as_string("res://scripts/rendering/miner_skins.gd")
			var out := SkinEditor.replace_stars(src, "costume", "viking", 27)
			_expect(out.contains('"id": "viking", "name": "Viking", "texture": "viking_suit.png", "mask": "viking_suit_mask.png",\n\t\t"body_mask": "viking_body_mask.png", "tints": TINTS, "unlock": ["stars", 27], "old_unlock": ["diff", 1, 1]}'),
				"replace_stars : viking 27, old_unlock intact")
			_expect(out.length() == src.length(), "replace_stars : une seule valeur changée")
			var bonnet := SkinEditor.replace_stars(src, "helmet", "bonnet", 120)
			_expect(bonnet.contains('"noel_body.png", "tints": TINTS_RED, "solo_tint": ORIGINAL, "unlock": ["stars", 120]')
				and bonnet.contains('"noel_body_mask.png", "tints": TINTS_RED, "solo_tint": ORIGINAL, "unlock": ["stars", 100]'),
				"replace_stars : bonnet (chapeau) 120, tenue Père Noël inchangée")
			_expect(SkinEditor.replace_stars(src, "helmet", "casque", 3) == "", "casque libre : pas de seuil")
			_ed._gender = 0
			_ed._costume = 2
			_ed._helmet = 2
			_ed._apply_combo()
		51:
			var plus: Button = null
			for b: Node in _ed._unlock_box.find_children("*", "Button", true, false):
				if (b as Button).text == "+1" and plus == null:
					plus = b
			plus.pressed.emit()
			plus.pressed.emit()
			_expect(MinerSkins.unlock_of("costume", 2) == ["stars", 27], "seuil viking 27 en mémoire")
			_expect(not MinerSkins.costume_unlocked(2) or Adventure.total_stars(Adventure.ADVENTURE) >= 27, "déblocage suit le seuil")
			_ed.save_all()
			var written := FileAccess.get_file_as_string(ProjectSettings.globalize_path(ROOT).path_join("scripts/rendering/miner_skins.gd"))
			_expect(written.contains('"unlock": ["stars", 27], "old_unlock": ["diff", 1, 1]'), "seuil écrit dans miner_skins.gd")
			_scroll(false)
		53:
			_shot("skins_4_deblocage.png")
			MinerSkins.stars_override.clear()
		54:
			_ed.go_back()
		58:
			_expect(cur is EditorMenu, "retour au menu de l'éditeur")
			print("RESULT ", "OK" if _fails.is_empty() else "FAIL %s" % str(_fails))
			return true
	return false
