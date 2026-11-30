extends SceneTree
## Icônes de l'application (phase 7), composées à partir des sprites du jeu : mineur bleu de face devant un saphir,
## sur la roche de la grotte. Écrit assets/icon/ :
## - icon.png (512) : icône du projet et icône Android classique ;
## - icon_foreground.png et icon_background.png (432) : icône adaptative Android (le premier plan reste dans le
##   cercle central de 264 px, le reste peut être rogné par le lanceur).
## godot --headless --path . --script res://tools/art/make_icon.gd

const FRAME := 128


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/icon"))
	var bg := _background(512)
	var fg := _foreground(512, 1.0)
	var icon := bg.duplicate() as Image
	icon.blend_rect(fg, Rect2i(0, 0, 512, 512), Vector2i.ZERO)
	_round_corners(icon, 96)
	icon.save_png("res://assets/icon/icon.png")
	_background(432).save_png("res://assets/icon/icon_background.png")
	_foreground(432, 0.62).save_png("res://assets/icon/icon_foreground.png")
	print("icônes écrites dans res://assets/icon/")
	quit()


func _frame(path: String) -> Image:
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(path))
	sheet.convert(Image.FORMAT_RGBA8)
	return sheet.get_region(Rect2i(0, 0, FRAME, FRAME))


## Roche de la grotte en mosaïque, assombrie vers les bords, avec une lueur chaude au centre.
func _background(size: int) -> Image:
	var tile := Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/cave_bg.png"))
	tile.convert(Image.FORMAT_RGBA8)
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var c := tile.get_pixel(x % tile.get_width(), y % tile.get_height())
			var d := Vector2(x, y).distance_to(Vector2(size, size) * 0.5) / (size * 0.5)
			var glow := clampf(1.0 - d, 0.0, 1.0)
			c = c.lerp(Color(1.0, 0.62, 0.25), glow * glow * 0.45)
			c = c.darkened(clampf(d - 0.55, 0.0, 1.0) * 0.6)
			c.a = 1.0
			img.set_pixel(x, y, c)
	return img


## Mineur bleu (première vignette, de face) et saphir, centrés ; scale réduit pour l'icône adaptative.
func _foreground(size: int, scale: float) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var miner := _frame("res://assets/sprites/miner_blue.png")
	var gem := _frame("res://assets/sprites/crystal_sapphire.png")
	var m := int(size * 0.78 * scale)
	miner.resize(m, m, Image.INTERPOLATE_LANCZOS)
	var g := int(size * 0.36 * scale)
	gem.resize(g, g, Image.INTERPOLATE_LANCZOS)
	var center := Vector2i(size, size) / 2
	img.blend_rect(gem, Rect2i(0, 0, g, g), center + Vector2i(int(m * 0.12), int(m * 0.08)))
	img.blend_rect(miner, Rect2i(0, 0, m, m), center - Vector2i(int(m * 0.58), int(m * 0.52)))
	return img


func _round_corners(img: Image, r: int) -> void:
	var s := img.get_width()
	for y in s:
		for x in s:
			var cx := clampi(x, r, s - 1 - r)
			var cy := clampi(y, r, s - 1 - r)
			var d := Vector2(x - cx, y - cy).length()
			if d > r:
				var c := img.get_pixel(x, y)
				c.a = clampf(1.0 - (d - r), 0.0, 1.0)
				img.set_pixel(x, y, c)
