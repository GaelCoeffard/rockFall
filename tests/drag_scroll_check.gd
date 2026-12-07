extends SceneTree
## Défilement au doigt dans le profil : un glissé qui part d'une vignette fait défiler sans la choisir ;
## un simple toucher la choisit toujours.
##   godot --path . --script res://tests/drag_scroll_check.gd
## Les préférences du joueur (user://prefs.cfg) sont remises comme avant à la fin.

var _main: Node
var _frame := 0
var _prefs := PackedByteArray()
var _fails := 0
var _tile: Control
var _y0 := 0


func _initialize() -> void:
	if FileAccess.file_exists(Prefs.PATH):
		_prefs = FileAccess.get_file_as_bytes(Prefs.PATH)
	Prefs.set_value("costume", 3)   # valeur brute : un toucher sur « Mineur » la remet à 0
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		30:
			_main.show_profile("miner")
		40:
			_tile = _find_tile("Mineur")
			var p := _tile.get_global_rect().get_center()
			_y0 = _main.current._scroll.scroll_vertical
			_motion(p, 0)
			_mouse(p, true)
		41:
			var p := _tile.get_global_rect().get_center()
			for i in 10:
				_motion(p + Vector2(0, -12.0 * (i + 1)))
		42:
			var p := _tile.get_global_rect().get_center()
			_mouse(p + Vector2(0, -120), false)
		44:
			var dy: int = _main.current._scroll.scroll_vertical - _y0
			_check("le glissé fait défiler (%d px)" % dy, dy > 60)
			_check("le glissé ne choisit pas la vignette", int(Prefs.get_value("costume", 0)) == 3)
			_tile = _find_tile("Mineur")
			var p := _tile.get_global_rect().get_center()
			_motion(p, 0)
			_mouse(p, true)
		45:
			_mouse(_tile.get_global_rect().get_center(), false)
		48:
			_check("un toucher choisit la vignette", int(Prefs.get_value("costume", 3)) == 0)
			print("défilement au doigt : %d échec(s)" % _fails)
			_restore()
			quit(1 if _fails > 0 else 0)
	return false


func _find_tile(caption: String) -> Control:
	for n in _main.current.find_children("*", "Button", true, false):
		for l in n.get_children():
			if l is Label and (l as Label).text == caption:
				return n
	push_error("vignette introuvable : " + caption)
	return null


func _mouse(p: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func _motion(p: Vector2, mask := MOUSE_BUTTON_MASK_LEFT) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.button_mask = mask
	root.push_input(e, true)


func _check(what: String, ok: bool) -> void:
	if not ok:
		_fails += 1
		push_error("ÉCHEC : " + what)
	else:
		print("ok : ", what)


func _restore() -> void:
	if _prefs.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Prefs.PATH))
	else:
		var f := FileAccess.open(Prefs.PATH, FileAccess.WRITE)
		f.store_buffer(_prefs)
