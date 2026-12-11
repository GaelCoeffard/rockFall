class_name EditorArt
extends RefCounted
## Dessin d'une case de l'éditeur de niveaux à partir de son caractère (docs/LEVEL_FORMAT.md), avec les images
## du jeu (ArtSet, GadgetArt) : utilisé par la grille (LevelCanvas) et la palette (EditorPalette).

## Palette, dans l'ordre affiché : [caractère, nom] (nom traduit par item_name, voir _i18n).
const ITEMS := [
	[":", "Terre"], [".", "Vide"], ["#", "Mur"], ["%", "Mur fissuré"], ["M", "Mur magique"], ["~", "Magma"], ["O", "Rocher"],
	["H", "Étai en bois"], ["E", "Extraction"], ["X", "Sortie (Aventure)"],
	["s", "Saphir (1)"], ["e", "Émeraude (3)"], ["a", "Améthyste (5)"], ["r", "Rubis (10)"],
	["g", "Cristal solaire (25)"], ["S", "Caisse d'étais"], ["D", "Caisse de dynamite"], ["?", "Caisse mystère"],
	["B", "Caisse bouclier"], ["F", "Caisse foreuse"], ["A", "Caisse aimant"], ["T", "Caisse téléporteur"],
	["b", "Scarabée"], ["f", "Papillon de cristal"], ["h", "Chasseur"], ["m", "Taupe (dans la terre)"],
	["1", "Départ P1"], ["2", "Départ P2"], ["3", "Départ P3"], ["4", "Départ P4"],
]

const S := 64.0   ## taille de référence d'une case


static func item_name(ch: String) -> String:
	for it: Array in ITEMS:
		if it[0] == ch:
			return Lang.t(it[1])
	return ch


## Dessine la case ch dans le carré r (coordonnées de ci). cell : position dans la grotte (fond de grotte varié).
static func draw_cell(ci: CanvasItem, ch: String, r: Rect2, cell := Vector2i.ZERO) -> void:
	var art := ArtSet.get_set()
	var c := r.get_center()
	var s := r.size.x
	match ch:
		"#":
			ci.draw_texture_rect_region(art.wall_16, r, ArtSet.region16(art.wall_16, cell, ArtSet.WALL_CELLS))
			return
		"%":
			GadgetArt.cracked_wall(ci, art, r, cell)
			return
		"~":
			ci.draw_texture_rect_region(art.magma, r, ArtSet.region(0))
			return
		"M":
			# Éditeur : vignette fixe aux étincelles bien visibles, pour le distinguer d'un mur standard.
			GadgetArt.magic_wall(ci, art, r, cell, 5)
			return
	# Fond de grotte, puis la tuile ou l'objet.
	var cs := art.cave_bg_16.get_width() / 16.0
	ci.draw_texture_rect_region(art.cave_bg_16, r, Rect2(posmod(cell.x, 16) * cs, posmod(cell.y, 16) * cs, cs, cs))
	match ch:
		":", "m":
			_sprite(ci, art.dirt, ArtSet.region((cell.x * 7 + cell.y * 13) & 1), c, s * 1.12)
			if ch == "m":
				GadgetArt.mole(ci, c, s * 0.9, Cell.Dir.RIGHT)
		"E":
			_sprite(ci, art.extraction, ArtSet.region(0), c, s * 1.04)
		"X":
			GadgetArt.exit_door(ci, r, false, art)
		"O":
			_sprite(ci, art.rock, ArtSet.region(0), c, s)
		"s", "e", "a", "r", "g":
			var o: int = {"s": Cell.Obj.SAPPHIRE, "e": Cell.Obj.EMERALD, "a": Cell.Obj.AMETHYST, "r": Cell.Obj.RUBY,
				"g": Cell.Obj.SUN_CRYSTAL}[ch]
			_sprite(ci, art.crystals[o], ArtSet.region(0), c, s * 0.92)
		"H":
			_sprite(ci, art.support, ArtSet.region(0), c, s * 1.05)
		"S":
			_sprite(ci, art.crate_support, ArtSet.region(0), c, s * 1.05)
		"D":
			_sprite(ci, art.crate_dynamite, ArtSet.region(0), c, s * 1.05)
		"?":
			GadgetArt.crate(ci, c, s * 1.05)
		"B", "F", "A", "T":
			GadgetArt.crate(ci, c, s * 1.05, Cell.fixed_gadget(GridWorld.CHARS[ch][1]))
		"b":
			_sprite(ci, art.beetle, ArtSet.region(0, ArtSet.dir_row(Cell.Dir.LEFT)), c, s * 1.05)
		"f":
			_sprite(ci, art.butterfly, ArtSet.region(0, ArtSet.dir_row(Cell.Dir.LEFT)), c, s * 1.05)
		"h":
			_sprite(ci, art.golem, ArtSet.region(0, ArtSet.dir_row(Cell.Dir.LEFT)), c, s * 1.2, Color(0.55, 0.75, 1.25))
		"1", "2", "3", "4":
			var slot := int(ch) - 1
			MinerSkins.draw(ci, MinerSkins.texture(slot), 0, 0, c - Vector2(0, s * 0.08), s * 1.2)
			var font := UiKit.bold()
			var fs := int(s * 0.34)
			var pos := r.position + Vector2(s * 0.06, s * 0.34)
			ci.draw_string_outline(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(s * 0.08)), Color.BLACK)
			ci.draw_string(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, GameConfig.PLAYER_COLORS[slot])


static func _sprite(ci: CanvasItem, tex: Texture2D, frame: Rect2, center: Vector2, size: float, tint := Color.WHITE) -> void:
	ci.draw_texture_rect_region(tex, Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size)), frame, tint)


## Noms de la palette (ITEMS), pour l'outil d'extraction (tools/i18n_extract.gd).
static func _i18n() -> void:
	Lang.mark("Terre")
	Lang.mark("Vide")
	Lang.mark("Mur")
	Lang.mark("Mur fissuré")
	Lang.mark("Mur magique")
	Lang.mark("Magma")
	Lang.mark("Rocher")
	Lang.mark("Étai en bois")
	Lang.mark("Extraction")
	Lang.mark("Sortie (Aventure)")
	Lang.mark("Saphir (1)")
	Lang.mark("Émeraude (3)")
	Lang.mark("Améthyste (5)")
	Lang.mark("Rubis (10)")
	Lang.mark("Cristal solaire (25)")
	Lang.mark("Caisse d'étais")
	Lang.mark("Caisse de dynamite")
	Lang.mark("Caisse mystère")
	Lang.mark("Caisse bouclier")
	Lang.mark("Caisse foreuse")
	Lang.mark("Caisse aimant")
	Lang.mark("Caisse téléporteur")
	Lang.mark("Scarabée")
	Lang.mark("Papillon de cristal")
	Lang.mark("Chasseur")
	Lang.mark("Taupe (dans la terre)")
	Lang.mark("Départ P1")
	Lang.mark("Départ P2")
	Lang.mark("Départ P3")
	Lang.mark("Départ P4")
