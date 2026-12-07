extends SceneTree
## Captures du mineur en calques (MinerSkins) : 4 couleurs x 4 directions x 4 images, à côté de l'ancien.
## godot --path . --rendering-driver opengl3 --script res://tests/miner_skin_shots.gd -- <dossier>

var _out := "user://"
var _frame := 0
var _c: Control
var _skin := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	root.size = Vector2i(1280, 1100)
	_c = Control.new()
	_c.size = Vector2(1280, 1100)
	_c.draw.connect(_draw)
	root.add_child(_c)


func _draw() -> void:
	_c.draw_rect(Rect2(Vector2.ZERO, _c.size), Color(0.22, 0.2, 0.24))
	var s := 76.0
	for slot in 4:
		for row in 4:
			for f in 4:
				var center := Vector2(60 + (row * 4 + f) * 72, 110 + slot * 230)
				_c.draw_rect(Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s)), Color(1, 1, 1, 0.06), false)
				MinerSkins.draw(_c, MinerSkins.skin_texture(slot, _skin), f, row, center, s * 1.2)
		# ancien mineur, même carré, pour comparer la taille
		var old: Texture2D = ArtSet.get_set().miners[slot]
		_c.draw_texture_rect_region(old, Rect2(Vector2(1200, 110 + slot * 230) - Vector2(s, s) * 0.6, Vector2(s, s) * 1.2),
			ArtSet.region(0, 0))
		Looks.draw(_c, 3, Vector2(60, 110 + slot * 230) + Vector2(0, -s * 0.6 - MinerSkins.hat_lift(s * 1.2)), s)


func _process(_delta: float) -> bool:
	_frame += 1
	_c.queue_redraw()
	if _frame % 10 == 0:
		var names := ["", "_aventurier", "_viking", "_chevalier"]
		root.get_texture().get_image().save_png(_out.path_join("miner_skins%s.png" % names[_skin]))
		_skin += 1
		if _skin >= names.size():
			quit(0)
	return false
