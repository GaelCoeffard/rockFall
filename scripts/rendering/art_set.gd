class_name ArtSet
extends RefCounted
## Textures de la direction artistique (phase 6), chargées une fois.
## Planches dans assets/sprites : vignettes de 128 px, une animation par ligne ;
## produites par tools/art/art_cut.py, art_build.py et art_extra.py à partir des planches de Gaël.
## Cristaux : saphir tiré de la planche générale, les 4 autres de la planche « gemmes ».

const FRAME := 128
const DIR := "res://assets/sprites/"
const MINER_COLORS := ["blue", "red", "green", "yellow"]   ## P1..P4, même ordre que GameConfig.PLAYER_COLORS
const CRYSTALS := {
	Cell.Obj.SAPPHIRE: "sapphire", Cell.Obj.EMERALD: "emerald", Cell.Obj.AMETHYST: "amethyst",
	Cell.Obj.RUBY: "ruby", Cell.Obj.SUN_CRYSTAL: "sun",
}

static var _cache: ArtSet

var miners: Array[Texture2D] = []
var crystals := {}            ## Cell.Obj -> Texture2D (4 vignettes)
var beetle: Texture2D
var golem: Texture2D          ## monstre alternatif : remplace le scarabée dans les grottes à magma
var butterfly: Texture2D
var rock: Texture2D
var dirt: Texture2D           ## 0-1 : terre entière, 2-3 : destruction
var support: Texture2D        ## 0 : support, 1-3 : destruction
var dynamite: Texture2D       ## mèche, 4 vignettes
var explosion: Texture2D      ## 8 vignettes
var extraction: Texture2D     ## pulsation, 4 vignettes
var magma: Texture2D          ## bouillonnement, 16 vignettes
var wall: Texture2D
var wall_cracked: Texture2D
var cave_bg: Texture2D
var cave_bg_16: Texture2D     ## fond raccordable couvrant 16 x 16 cases (planche de Gaël)
const WALL_CELLS := 8         ## les textures de murs couvrent 8 x 8 cases (2 à 3 rangées de briques par case)
var wall_16: Texture2D        ## mur raccordable couvrant WALL_CELLS x WALL_CELLS cases (texture de Gaël)
var wall_cracked_16: Texture2D   ## le même mur, fissuré (même découpe : les briques se raccordent)
var crate_support: Texture2D
var crate_dynamite: Texture2D
var magic_sparkle: Texture2D  ## étincelles du mur magique en sommeil, 16 vignettes (planche de Gaël, tools/art/magic_sparkle.py)
var magic_active: Texture2D   ## étincelles du mur magique actif, 16 vignettes (idem)
var exit_closed: Texture2D    ## sortie de l'Aventure fermée, 16 vignettes en boucle (planche de Gaël, tools/art/exit_door.py)
var exit_open: Texture2D      ## sortie ouverte, 16 vignettes en boucle (idem)


static func get_set() -> ArtSet:
	if _cache == null:
		_cache = ArtSet.new()
		_cache._load()
	return _cache


func _load() -> void:
	for c: String in MINER_COLORS:
		miners.append(load(DIR + "miner_%s.png" % c))
	for o: int in CRYSTALS:
		crystals[o] = load(DIR + "crystal_%s.png" % CRYSTALS[o])
	beetle = load(DIR + "beetle.png")
	golem = load(DIR + "golem.png")
	cave_bg_16 = load(DIR + "cave_bg_16.png")
	wall_16 = load(DIR + "wall_16.png")
	wall_cracked_16 = load(DIR + "wall_cracked_16.png")
	butterfly = load(DIR + "butterfly.png")
	rock = load(DIR + "rock.png")
	dirt = load(DIR + "dirt.png")
	support = load(DIR + "support.png")
	dynamite = load(DIR + "dynamite.png")
	explosion = load(DIR + "explosion.png")
	extraction = load(DIR + "extraction.png")
	magma = load(DIR + "magma.png")
	wall = load(DIR + "wall.png")
	wall_cracked = load(DIR + "wall_cracked.png")
	cave_bg = load(DIR + "cave_bg.png")
	crate_support = load(DIR + "crate_support.png")
	crate_dynamite = load(DIR + "crate_dynamite.png")
	magic_sparkle = load(DIR + "magic_sparkle.png")
	magic_active = load(DIR + "magic_active.png")
	exit_closed = load(DIR + "exit_closed.png")
	exit_open = load(DIR + "exit_open.png")


## Région de la case cell dans une texture raccordable couvrant n x n cases (fond de grotte : 16, murs : WALL_CELLS).
static func region16(tex: Texture2D, cell: Vector2i, n := 16) -> Rect2:
	var cs := tex.get_width() / float(n)
	return Rect2(posmod(cell.x, n) * cs, posmod(cell.y, n) * cs, cs, cs)


## Région d'une vignette (colonne, ligne) dans une planche.
static func region(col: int, row := 0) -> Rect2:
	return Rect2(col * FRAME, row * FRAME, FRAME, FRAME)


## Ligne d'une planche « 4 directions » : bas, gauche, droite, haut.
static func dir_row(dir: int) -> int:
	match dir:
		Cell.Dir.LEFT:
			return 1
		Cell.Dir.RIGHT:
			return 2
		Cell.Dir.UP:
			return 3
	return 0
