extends SceneTree
## Captures de la scène test de la direction artistique (phase 6).
## godot --path . --script res://tests/art_shot.gd -- <dossier de sortie>   (avec fenêtre : rendu GPU)

var _out := "user://"
var _slice: Node
var _frame := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	root.size = Vector2i(720, 1280)
	_slice = load("res://scenes/tests/art_slice.tscn").instantiate()
	root.add_child(_slice)


func _process(_delta: float) -> bool:
	_frame += 1
	var screen = _slice.get_child(0) if _slice.get_child_count() > 0 else null
	if screen == null:
		return false
	var c: LocalController = screen.controller
	match _frame:
		30: _shot("art_slice_1.png")
		35: c.set_touch_dir(Cell.Dir.DOWN)
		60: c.set_touch_dir(Cell.Dir.RIGHT)
		75: _shot("art_slice_2.png")
		90: c.set_touch_dir(Cell.Dir.NONE)
		95: c.queue_action(MinerInput.Action.DYNAMITE)
		100: c.set_touch_dir(Cell.Dir.LEFT)
		130: c.set_touch_dir(Cell.Dir.NONE)
		150: _shot("art_slice_fuse.png")
		185: _shot("art_slice_explosion.png")
		260:
			_shot("art_slice_3.png")
			quit(0)
	return false


func _shot(file: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(file))
	print("capture : ", _out.path_join(file))
