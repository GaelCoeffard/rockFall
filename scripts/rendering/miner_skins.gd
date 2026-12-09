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

## Catalogue. L'indice sert d'identifiant ; la tenue d'un joueur voyage sous la forme d'un code
## costume * 8 + couvre-chef (champ « look » des joueurs, voir code()).
## Costume : planche + masque de couleur + recoloration par place (tints, voir TINTS) ; body_mask : masque du
## corps de base (noir sous le menton) pour les costumes dessinés en entier ; full : tenue complète, avec son
## propre couvre-chef (helmet) qu'on ne peut pas changer.
## Couvre-chef : planche + masque + corps à utiliser dessous (cheveux coupés à sa forme) ; hidden : pas
## proposé seul.
## unlock : condition de déblocage (voir unlocked()) : [] libre ; ["tuto"] tutoriel terminé ;
## ["level", fichier, étoiles] ; ["diff", difficulté, étoiles] tous les niveaux de la difficulté.
const COSTUMES := [
	{"id": "mineur", "name": "Mineur", "texture": "suit.png", "mask": "suit_mask.png", "tints": TINTS,
		"unlock": []},
	{"id": "aventurier", "name": "Aventurier", "texture": "aventurier_suit.png",
		"mask": "aventurier_suit_mask.png", "tints": TINTS_BROWN, "unlock": ["level", "original-1-005.json", 3]},
	{"id": "viking", "name": "Viking", "texture": "viking_suit.png", "mask": "viking_suit_mask.png",
		"body_mask": "viking_body_mask.png", "tints": TINTS, "unlock": ["diff", 1, 1]},
	{"id": "chevalier", "name": "Chevalier", "texture": "chevalier_suit.png",
		"mask": "chevalier_suit_mask.png", "body_mask": "chevalier_body_mask.png", "tints": TINTS,
		"unlock": ["diff", 2, 1]},
	{"id": "astronaute", "name": "Astronaute", "texture": "astronaute_suit.png",
		"mask": "astronaute_suit_mask.png", "tints": TINTS, "full": true, "helmet": 4, "unlock": ["diff", 5, 1]},
]
const HELMETS := [
	{"id": "casque", "name": "Casque à lampe", "texture": "helmet.png", "mask": "helmet_mask.png",
		"body": "body.png", "tints": TINTS, "unlock": []},
	{"id": "fedora", "name": "Chapeau d'aventurier", "texture": "aventurier_hat.png",
		"mask": "aventurier_hat_mask.png", "body": "aventurier_body.png", "tints": TINTS, "unlock": ["tuto"]},
	{"id": "cornes", "name": "Casque à cornes", "texture": "viking_hat.png", "mask": "viking_hat_mask.png",
		"body": "viking_body.png", "tints": TINTS, "unlock": ["diff", 1, 3]},
	{"id": "heaume", "name": "Heaume à plumet", "texture": "chevalier_hat.png", "mask": "chevalier_hat_mask.png",
		"body": "chevalier_body.png", "tints": TINTS, "unlock": ["diff", 2, 3]},
	## Casque intégral : dessiné avec la combinaison, le corps de base est vide (rien ne dépasse).
	{"id": "spatial", "name": "Casque spatial", "texture": "astronaute_hat.png", "mask": "astronaute_hat_mask.png",
		"body": "astronaute_body.png", "tints": TINTS, "hidden": true, "unlock": ["diff", 5, 1]},
]
## Corps (09/12) : homme ou femme. Les planches de la femme sont dans femme/ (mêmes cases que le mineur) :
## body_<couvre-chef>.png (cheveux coupés à sa forme, body_nue.png tête nue), hair_<couvre-chef>.png (cheveux
## longs, dessinés sous le costume de face et par-dessus de profil et de dos), <costume>_suit.png,
## <couvre-chef>_hat.png (+ _mask.png) et body_mask.png. Produites par
## /mnt/project-files/art/calques_mineur/femme/outils à partir des planches du mineur.
## Teintes de peau : prévues (TONES), une seule pour l'instant. Pour en ajouter une, ajouter une entrée à TONES
## (et ses planches, ou une recoloration de la peau dans le shader) : le code look la transporte déjà.
const GENDERS := [
	{"id": "homme", "name": "Homme", "dir": ""},
	{"id": "femme", "name": "Femme", "dir": "femme/"},
]
const TONES := [
	{"id": "claire", "name": "Claire"},
]
## Tête de la femme par rapport à celle du mineur (image de face, cases de 128 x 160) : échelle, point du
## mineur, point correspondant (entre les yeux). Sert à placer ce qui suit la tête (éclat de lampe...).
const FEMME_HEAD := [0.89, Vector2(67.75, 70.0), Vector2(67.0, 56.0)]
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
## Tenue de chaque mineur de la partie en cours (id du mineur -> code, voir code()), rempli par GameScreen.
static var by_miner := {}


## Code de tenue (costume, couvre-chef, corps) : c'est lui qui est enregistré pour chaque joueur (« look »)
## et transmis aux autres joueurs : corps * 256 + costume * 8 + couvre-chef.
static func code(costume: int, helmet: int, body := 0) -> int:
	return body * 256 + costume * 8 + helmet


## Corps : genre + teinte * GENDERS.size() (voir body_code).
static func body_code(gender: int, tone := 0) -> int:
	return clampi(gender, 0, GENDERS.size() - 1) + clampi(tone, 0, TONES.size() - 1) * GENDERS.size()


static func body_of(look: int) -> int:
	var b := look / 256 if look >= 0 else 0
	return b if b < GENDERS.size() * TONES.size() else 0


static func gender_of(look: int) -> int:
	return body_of(look) % GENDERS.size()


static func tone_of(look: int) -> int:
	return body_of(look) / GENDERS.size()


static func costume_of(look: int) -> int:
	var c := (look % 256) / 8
	return c if look >= 0 and c < COSTUMES.size() else 0


## Couvre-chef du code look ; une tenue complète impose le sien.
static func helmet_of(look: int) -> int:
	var c: Dictionary = COSTUMES[costume_of(look)]
	if c.get("full", false):
		return int(c.helmet)
	var h := look % 8 if look >= 0 else 0
	return h if h < HELMETS.size() and not HELMETS[h].get("hidden", false) else 0


## Tenue du joueur local (code), limitée à ce qui est débloqué.
static func selected() -> int:
	return code(selected_costume(), selected_helmet(), selected_body())


## Corps du joueur local (Prefs « gender » et « tone »).
static func selected_body() -> int:
	return body_code(int(Prefs.get_value("gender", 0)), int(Prefs.get_value("tone", 0)))


static func selected_gender() -> int:
	return gender_of(code(0, 0, selected_body()))


## Point p d'une case de face (tête du mineur) à l'endroit correspondant sur la tête du corps de look.
static func head_point(p: Vector2, look: int) -> Vector2:
	if gender_of(look) == 0:
		return p
	return FEMME_HEAD[2] + (p - FEMME_HEAD[1]) * float(FEMME_HEAD[0])


static func selected_costume() -> int:
	_migrate()
	var c := int(Prefs.get_value("costume", 0))
	return c if c >= 0 and c < COSTUMES.size() and costume_unlocked(c) else 0


static func selected_helmet() -> int:
	_migrate()
	var h := int(Prefs.get_value("helmet", 0))
	return helmet_of(code(selected_costume(), h if h >= 0 and h < HELMETS.size() and helmet_unlocked(h) else 0))


## Avant le 07/12 au soir : une seule clé « skin » (tenue complète). « look » (chapeaux) n'est plus utilisé.
static func _migrate() -> void:
	if int(Prefs.get_value("costume", -1)) >= 0:
		return
	var skin := clampi(int(Prefs.get_value("skin", 0)), 0, COSTUMES.size() - 1)
	Prefs.set_value("costume", skin)
	Prefs.set_value("helmet", skin if skin < 4 else 0)


static func costume_unlocked(i: int) -> bool:
	return unlocked(COSTUMES[i].unlock)


static func helmet_unlocked(i: int) -> bool:
	return unlocked(HELMETS[i].unlock)


## Condition de déblocage remplie ? (progression de l'Aventure : rétroactif, rien n'est enregistré à part)
static func unlocked(u: Array) -> bool:
	if u.is_empty():
		return true
	match str(u[0]):
		"tuto":
			return _all_done(Adventure.levels(Adventure.TUTORIAL), 1)
		"level":
			return Adventure.stars(str(u[1])) >= int(u[2])
		"diff":
			var prefix := "original-%d-" % int(u[1])
			return _all_done(Adventure.levels(Adventure.ADVENTURE).filter(func(path: String) -> bool:
				return path.get_file().begins_with(prefix)), int(u[2]))
	return false


static func _all_done(list: Array, min_stars: int) -> bool:
	for path: String in list:
		if Adventure.stars(path) < min_stars:
			return false
	return not list.is_empty()


## Éléments débloqués / proposés (tenues + couvre-chefs choisis à part), pour le profil et les succès.
static func unlocked_count() -> int:
	var n := 0
	for i in COSTUMES.size():
		n += int(costume_unlocked(i))
	for i in HELMETS.size():
		n += int(not HELMETS[i].get("hidden", false) and helmet_unlocked(i))
	return n


static func item_count() -> int:
	var n := COSTUMES.size()
	for h: Dictionary in HELMETS:
		n += int(not h.get("hidden", false))
	return n


## Condition de déblocage, en clair.
static func unlock_text(u: Array) -> String:
	if u.is_empty():
		return "Disponible dès le début"
	match str(u[0]):
		"tuto":
			return "Termine le Tutoriel"
		"level":
			var f := str(u[1]).get_basename().split("-")
			var txt := "Termine le niveau %d de la difficulté %d" % [int(f[2]), int(f[1])]
			return txt + " avec 3 étoiles" if int(u[2]) >= 3 else txt
		"diff":
			if int(u[2]) >= 3:
				return "Termine tous les niveaux de la difficulté %d avec 3 étoiles" % int(u[1])
			return "Termine la difficulté %d de l'Aventure" % int(u[1])
	return ""


## Planche de la tenue look (code) pour la place slot.
static func skin_texture(slot: int, look := 0) -> Texture2D:
	return texture(slot, costume_of(look), helmet_of(look), body_of(look))


## Planche du mineur id dans la partie en cours.
static func miner_texture(slot: int, id: int) -> Texture2D:
	return skin_texture(slot, int(by_miner.get(id, 0)))


## Planche assemblée pour la place slot (couleur), le costume, le casque et le corps donnés.
static func texture(slot: int, costume := 0, helmet := 0, body := 0) -> Texture2D:
	var key := "%d:%d:%d:%d" % [posmod(slot, TINTS.size()), costume, helmet, body]
	if _cache.has(key):
		return _cache[key]
	var tex := _bake(posmod(slot, TINTS.size()), costume, helmet, body)
	_cache[key] = tex
	return tex


static func _bake(slot: int, costume: int, helmet: int, body_id := 0) -> Texture2D:
	if _shader == null:
		_shader = load("res://shaders/miner_skin.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	var bare := helmet < 0 or helmet >= HELMETS.size()
	var has_suit := costume >= 0 and costume < COSTUMES.size()
	var gender := body_id % GENDERS.size()
	var dir := DIR + str(GENDERS[gender].dir)
	var femme := gender == 1
	# (teinte de peau : body_id / GENDERS.size(), à brancher ici quand il y en aura plusieurs)
	var body: Texture2D
	if femme:
		var hid: String = "nue" if bare else str(HELMETS[helmet].id)
		body = load(dir + "body_%s.png" % hid)
		mat.set_shader_parameter("hair", load(dir + "hair_%s.png" % hid))
		mat.set_shader_parameter("has_hair", true)
	else:
		body = load(DIR + ("body_bare.png" if bare else str(HELMETS[helmet].body)))
		mat.set_shader_parameter("has_hair", false)
	mat.set_shader_parameter("body", body)
	mat.set_shader_parameter("tint", COSTUMES[costume].tints[slot] if has_suit else TINTS[0])
	mat.set_shader_parameter("has_suit", has_suit)
	var has_body_mask: bool = has_suit and COSTUMES[costume].has("body_mask")
	mat.set_shader_parameter("has_body_mask", has_body_mask)
	if has_body_mask:
		mat.set_shader_parameter("body_mask", load(dir + "body_mask.png" if femme else DIR + COSTUMES[costume].body_mask))
	if has_suit:
		var c: Dictionary = COSTUMES[costume]
		mat.set_shader_parameter("suit", load(dir + "%s_suit.png" % c.id if femme else DIR + c.texture))
		mat.set_shader_parameter("suit_mask", load(dir + "%s_suit_mask.png" % c.id if femme else DIR + c.mask))
	mat.set_shader_parameter("has_helmet", not bare)
	if not bare:
		var h: Dictionary = HELMETS[helmet]
		mat.set_shader_parameter("helmet_tint", h.tints[slot])
		mat.set_shader_parameter("helmet", load(dir + "%s_hat.png" % h.id if femme else DIR + h.texture))
		mat.set_shader_parameter("helmet_mask", load(dir + "%s_hat_mask.png" % h.id if femme else DIR + h.mask))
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
