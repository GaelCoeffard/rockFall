class_name MinerSkins
extends RefCounted
## Mineur en calques (06/12) : corps nu + costume + casque, sur une même grille de 4 x 4 cases de 128 x 160
## (lignes : face, gauche, droite, dos ; 4 images de marche ; 32 px de marge en haut pour le casque).
## Le costume et le casque sont recolorés à la couleur du joueur par un masque noir et blanc
## (shaders/miner_skin.gdshader). Chaque combinaison (couleur, costume, casque) est assemblée une seule
## fois dans un SubViewport, puis gardée en cache.
## Planches produites par /mnt/project-files/art/calques_mineur/outils (alignement sur les planches de Gaël).

const W := 128
const H := 160
const DIR := "res://assets/sprites/miner/"

## Catalogue. L'indice sert d'identifiant (c'est lui qui voyagera sur le réseau).
## Costume : planche + masque de couleur + recoloration par place (tints, voir TINTS).
## Couvre-chef : planche + masque + corps à utiliser dessous (cheveux coupés à sa forme) ;
## hats : les chapeaux de la phase 8 (Looks) se posent dessus.
const COSTUMES := [
	{"id": "mineur", "name": "Bleu de mineur", "texture": "suit.png", "mask": "suit_mask.png", "tints": TINTS},
	{"id": "aventurier", "name": "Aventurier", "texture": "aventurier_suit.png", "mask": "aventurier_suit_mask.png",
		"tints": TINTS_BROWN},
	{"id": "viking", "name": "Viking", "texture": "viking_suit.png", "mask": "viking_suit_mask.png", "tints": TINTS},
	{"id": "chevalier", "name": "Chevalier", "texture": "chevalier_suit.png", "mask": "chevalier_suit_mask.png",
		"tints": TINTS},
]
const HELMETS := [
	{"id": "casque", "name": "Casque à lampe", "texture": "helmet.png", "mask": "helmet_mask.png",
		"body": "body.png", "hats": true},
	{"id": "fedora", "name": "Chapeau d'aventurier", "texture": "aventurier_hat.png",
		"mask": "aventurier_hat_mask.png", "body": "aventurier_body.png", "hats": false},
	{"id": "cornes", "name": "Casque à cornes", "texture": "viking_hat.png", "mask": "viking_hat_mask.png",
		"body": "viking_body.png", "hats": false},
	{"id": "heaume", "name": "Heaume à plumet", "texture": "chevalier_hat.png", "mask": "chevalier_hat_mask.png",
		"body": "chevalier_body.png", "hats": false},
]
## Tenues proposées dans « Mon mineur » (costume + couvre-chef). Choix gardé dans Prefs « skin ».
const SKINS := [
	{"name": "Mineur", "costume": 0, "helmet": 0},
	{"name": "Aventurier", "costume": 1, "helmet": 1},
	{"name": "Viking", "costume": 2, "helmet": 2},
	{"name": "Chevalier", "costume": 3, "helmet": 3},
]
const NO_HELMET := -1   ## tête nue : corps avec la coiffure d'origine
const NO_COSTUME := -1

## Recoloration par place (P1..P4, ordre de GameConfig.PLAYER_COLORS) : teinte, saturation, valeur a + v * b.
## Les planches sont dessinées en bleu : P1 garde les couleurs d'origine. Réglages validés par Gaël le 06/12.
const TINTS := [
	Vector4(-1.0, 1.0, 0.0, 1.0),
	Vector4(4.0 / 360.0, 1.15, 0.12, 1.2),
	Vector4(112.0 / 360.0, 0.95, 0.05, 1.0),
	Vector4(44.0 / 360.0, 1.15, 0.5, 0.75),
]
## Pour une zone brune (veste de l'aventurier) : bleu, rouge, vert, jaune.
const TINTS_BROWN := [
	Vector4(220.0 / 360.0, 1.0, 0.06, 1.25),
	Vector4(2.0 / 360.0, 1.1, 0.05, 1.2),
	Vector4(112.0 / 360.0, 0.95, 0.04, 1.15),
	Vector4(48.0 / 360.0, 1.2, 0.22, 1.5),
]

## Correspondance avec l'ancienne vignette carrée de 128 px : le personnage y mesurait 115 px (pieds à
## y = 121) ; il mesure 131 px ici (pieds à y = 151, casque à y = 20). BASE_SCALE donne la même hauteur que
## l'ancien ; SCALE l'agrandit (07/12 : un peu plus grand, demandé par Gaël). Les pieds restent en place.
const BASE_SCALE := 0.88
const SCALE := 1.0
const HELMET_TOP := 20.0
const OLD_FEET := 121.0
const NEW_FEET := 151.0

static var _cache := {}
static var _shader: Shader
## Tenue de chaque mineur de la partie en cours (id du mineur -> indice de SKINS), rempli par GameScreen.
static var by_miner := {}


## Tenue choisie par le joueur local.
static func selected() -> int:
	return clampi(int(Prefs.get_value("skin", 0)), 0, SKINS.size() - 1)


## Planche de la tenue skin pour la place slot.
static func skin_texture(slot: int, skin := 0) -> Texture2D:
	var k: Dictionary = SKINS[clampi(skin, 0, SKINS.size() - 1)]
	return texture(slot, int(k.costume), int(k.helmet))


## Planche du mineur id dans la partie en cours.
static func miner_texture(slot: int, id: int) -> Texture2D:
	return skin_texture(slot, int(by_miner.get(id, 0)))


## Les chapeaux de la phase 8 vont-ils sur cette tenue ?
static func allows_hats(skin: int) -> bool:
	var k: Dictionary = SKINS[clampi(skin, 0, SKINS.size() - 1)]
	return bool(HELMETS[int(k.helmet)].hats)


## Planche assemblée pour la place slot (couleur), le costume et le casque donnés.
static func texture(slot: int, costume := 0, helmet := 0) -> Texture2D:
	var key := "%d:%d:%d" % [posmod(slot, TINTS.size()), costume, helmet]
	if _cache.has(key):
		return _cache[key]
	var tex := _bake(posmod(slot, TINTS.size()), costume, helmet)
	_cache[key] = tex
	return tex


static func _bake(slot: int, costume: int, helmet: int) -> Texture2D:
	if _shader == null:
		_shader = load("res://shaders/miner_skin.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	var bare := helmet < 0 or helmet >= HELMETS.size()
	var body: Texture2D = load(DIR + ("body_bare.png" if bare else str(HELMETS[helmet].body)))
	mat.set_shader_parameter("body", body)
	var has_suit := costume >= 0 and costume < COSTUMES.size()
	mat.set_shader_parameter("tint", COSTUMES[costume].tints[slot] if has_suit else TINTS[0])
	mat.set_shader_parameter("has_suit", has_suit)
	if has_suit:
		mat.set_shader_parameter("suit", load(DIR + COSTUMES[costume].texture))
		mat.set_shader_parameter("suit_mask", load(DIR + COSTUMES[costume].mask))
	mat.set_shader_parameter("has_helmet", not bare)
	if not bare:
		mat.set_shader_parameter("helmet", load(DIR + HELMETS[helmet].texture))
		mat.set_shader_parameter("helmet_mask", load(DIR + HELMETS[helmet].mask))
	var vp := SubViewport.new()
	vp.size = Vector2i(body.get_width(), body.get_height())
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var rect := ColorRect.new()
	rect.size = Vector2(vp.size)
	rect.material = mat
	vp.add_child(rect)
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return body
	tree.root.add_child.call_deferred(vp)
	return vp.get_texture()


## Dessine l'image (col, row) dans le carré (center, size) où l'on dessinait l'ancienne vignette de 128 px.
static func draw(ci: CanvasItem, tex: Texture2D, col: int, row: int, center: Vector2, size: float,
		mod := Color.WHITE) -> void:
	ci.draw_texture_rect_region(tex, dest_rect(center, size), Rect2(col * W, row * H, W, H), mod)


## Rectangle de destination d'une case de 128 x 160 pour l'ancien carré (center, size).
static func dest_rect(center: Vector2, size: float) -> Rect2:
	var u := size / 128.0
	var k := u * SCALE
	var top := center.y - size * 0.5 + OLD_FEET * u - NEW_FEET * k
	return Rect2(center.x - W * k * 0.5, top, W * k, H * k)


## Remontée du haut du casque (et donc des chapeaux) due à l'agrandissement, pour un carré de size pixels.
static func hat_lift(size: float) -> float:
	return (NEW_FEET - HELMET_TOP) * (SCALE - BASE_SCALE) * size / 128.0


## Équivalent, dans la case (col, row) de la nouvelle planche, d'une région de l'ancienne vignette 128 px
## (bustes du HUD et des menus, cadrés comme avant : BASE_SCALE).
static func region_from_old(old: Rect2, col := 0, row := 0) -> Rect2:
	var p := Vector2(64.0 + (old.position.x - 64.0) / BASE_SCALE, NEW_FEET + (old.position.y - OLD_FEET) / BASE_SCALE)
	return Rect2(p + Vector2(col * W, row * H), old.size / BASE_SCALE)
