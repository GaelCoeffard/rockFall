class_name LevelGenerator
extends RefCounted
## Génération procédurale des grottes (CdC §13), à partir d'une graine.
##
## Le résultat est une grotte au format des niveaux manuels (lignes de caractères, docs/LEVEL_FORMAT.md) :
## elle peut être enregistrée en JSON (tools/generate_level.gd) et rejouée telle quelle.
## Seuls des entiers et DetRng sont utilisés : le serveur et chaque téléphone obtiennent exactement la même
## grotte avec la même graine, sans qu'elle circule sur le réseau.
##
## Étapes : terre et murs du pourtour → 4 départs placés en miroir dans les coins → points d'extraction
## à distance égale des départs → galeries et salles → murs intérieurs → une zone riche par quart (beaucoup
## de rochers, cristaux précieux) → rochers → cristaux ordinaires (le même lot dans chaque quart) → caisses de
## gadgets (autant par quart) → tassement (aucun objet ne doit tomber ni rouler au départ) → créatures.
## LevelValidator contrôle ensuite la grotte ; si elle est refusée, on recommence avec une graine dérivée.

## Noms des grottes, pour l'outil d'extraction (tools/i18n_extract.gd) : traduits à l'affichage (Lang.level).
static func _i18n() -> void:
	Lang.mark("Grotte aléatoire")
	Lang.mark("Petite grotte aléatoire")
	Lang.mark("Grande grotte aléatoire")


## Réglages par défaut ; chaque préréglage en remplace une partie. Densités en %.
const DEFAULTS := {
	"name": "Grotte aléatoire",
	"width": 40, "height": 40,
	"extractions": 3,            ## 2, 3 ou 4
	"start_inset": 3,            ## distance des départs aux bords
	"rock_density": 13,          ## % de la terre changée en rochers (hors zones riches)
	"rich_rock_density": 38,     ## % dans les zones riches
	"rich_radius": 3,            ## demi-côté d'une zone riche
	"galleries": 8,              ## galeries creusées au départ (marche aléatoire)
	"gallery_length": 14,
	"rooms": 3,                  ## salles vides (3 × 2 à 5 × 3)
	"walls": 6,                  ## segments de mur intérieur
	"cracked_walls": 40,         ## % de ces murs qui sont fissurés (la dynamite les détruit)
	"crystals_per_quadrant": 9,  ## cristaux ordinaires par quart
	"rich_crystals": 5,          ## cristaux précieux par zone riche
	"support_crates": 1,         ## caisses de supports par quart
	"dynamite_crates": 1,        ## caisses de dynamite par quart
	"gadget_crates": 1,          ## caisses mystère (gadget spécial, phase 8) par quart
	"beetles": 2,
	"butterflies": 1,
	"max_attempts": 40,
}

const PRESETS := {
	"small": {"name": "Petite grotte aléatoire", "width": 30, "height": 30, "extractions": 2,
		"galleries": 5, "gallery_length": 11, "rooms": 2, "walls": 4, "crystals_per_quadrant": 6,
		"rich_crystals": 4, "beetles": 1, "butterflies": 1},
	"standard": {},
	"large": {"name": "Grande grotte aléatoire", "width": 50, "height": 50, "extractions": 4,
		"galleries": 12, "gallery_length": 16, "rooms": 5, "walls": 9, "crystals_per_quadrant": 14,
		"rich_crystals": 7, "beetles": 3, "butterflies": 2},
}
const PRESET_ORDER := ["standard", "small", "large"]

## Cristaux ordinaires : tirage pondéré (saphir, émeraude, améthyste, rubis).
const COMMON_WEIGHTS := [["s", 50], ["e", 30], ["a", 15], ["r", 5]]
## Cristaux des zones riches.
const RICH_WEIGHTS := [["a", 30], ["r", 45], ["g", 25]]

const DIRT := 58     # ":"
const EMPTY := 46    # "."
const WALL := 35     # "#"
const CRACKED := 37  # "%"
const ROCK := 79     # "O"
const EXIT := 69     # "E"
const DIGITS := "1234"
const FALLING := "Osearg"   ## objets qui tombent (et sur lesquels on roule)

var p: Dictionary
var w := 0
var h := 0
var rng: DetRng
var g := PackedByteArray()          ## la grotte, un code ASCII par case
var protected := PackedByteArray()  ## 1 : rien à poser ici (abords des départs et des extractions)
var starts: Array[Vector2i] = []
var exits: Array[Vector2i] = []
var rich: Array[Vector2i] = []      ## centres des zones riches (une par quart)


## Réglages complets d'un préréglage (« standard » si inconnu).
static func params_for(preset: String) -> Dictionary:
	var out := DEFAULTS.duplicate()
	out.merge(PRESETS.get(preset, {}), true)
	return out


## Génère la grotte de la graine seed. -> {rows, name, seed, attempts, ok, report}
## ok est faux seulement si aucune des max_attempts grottes n'a été validée (la meilleure est rendue).
static func generate(params: Dictionary, seed_value: int) -> Dictionary:
	var full := DEFAULTS.duplicate()
	full.merge(params, true)
	var best := {}
	for attempt in int(full.max_attempts):
		var gen := LevelGenerator.new()
		var rows := gen.build(full, _mix(seed_value, attempt))
		var report := LevelValidator.validate(rows, {"extractions": int(full.extractions)})
		var result := {"rows": rows, "name": "%s n° %d" % [full.name, seed_value], "seed": seed_value,
			"attempts": attempt + 1, "ok": report.ok, "report": report}
		if report.ok:
			return result
		if best.is_empty() or report.errors.size() < best.report.errors.size():
			best = result
	push_warning("Aucune grotte valide pour la graine %d : %s" % [seed_value, str(best.report.errors)])
	return best


static func generate_preset(preset: String, seed_value: int) -> Dictionary:
	return generate(params_for(preset), seed_value)


## Graine dérivée pour chaque essai (mélange entier, identique partout).
static func _mix(seed_value: int, attempt: int) -> int:
	var x := (seed_value * 2654435761 + attempt * 40503 + 12345) & 0xFFFFFFFF
	x ^= x >> 15
	x = (x * 2246822519) & 0xFFFFFFFF
	x ^= x >> 13
	return x


## Une grotte candidate (lignes de texte), sans validation.
func build(params: Dictionary, seed_value: int) -> PackedStringArray:
	p = params
	w = int(p.width)
	h = int(p.height)
	rng = DetRng.new(seed_value)
	g.resize(w * h)
	g.fill(DIRT)
	protected.resize(w * h)
	protected.fill(0)
	for y in h:
		for x in w:
			if x == 0 or y == 0 or x == w - 1 or y == h - 1:
				g[y * w + x] = WALL
	_place_starts()
	_place_exits()
	for i in int(p.galleries):
		_gallery()
	for i in int(p.rooms):
		_room()
	for i in int(p.walls):
		_wall()
	_place_rich_zones()
	_place_rocks()
	_place_common_crystals()
	_place_crates()
	_settle()
	_place_creatures()
	var rows := PackedStringArray()
	for y in h:
		rows.append(g.slice(y * w, (y + 1) * w).get_string_from_ascii())
	return rows


# --- Outils -----------------------------------------------------------------------------------

func _ch(c: Vector2i) -> int:
	return g[c.y * w + c.x]


func _put(c: Vector2i, ch: int) -> void:
	g[c.y * w + c.x] = ch


func _inside(c: Vector2i) -> bool:
	return c.x > 0 and c.y > 0 and c.x < w - 1 and c.y < h - 1


func _is_protected(c: Vector2i) -> bool:
	return protected[c.y * w + c.x] != 0


func _protect(center: Vector2i, radius: int) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var c := center + Vector2i(dx, dy)
			if _inside(c):
				protected[c.y * w + c.x] = 1


func _rand(lo: int, hi: int) -> int:   ## entier dans [lo, hi]
	return lo + rng.range_int(hi - lo + 1)


func _chance(percent: int) -> bool:
	return rng.range_int(100) < percent


## Quart de la grotte : 0 haut-gauche (P1), 1 haut-droite (P2), 2 bas-gauche (P3), 3 bas-droite (P4).
func _quadrant_rect(q: int) -> Rect2i:
	@warning_ignore("integer_division")
	var hw := w / 2
	@warning_ignore("integer_division")
	var hh := h / 2
	var x0 := 1 if q % 2 == 0 else hw
	var y0 := 1 if q < 2 else hh
	var x1 := hw - 1 if q % 2 == 0 else w - 2
	var y1 := hh - 1 if q < 2 else h - 2
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


func _random_in(r: Rect2i) -> Vector2i:
	return Vector2i(_rand(r.position.x, r.end.x - 1), _rand(r.position.y, r.end.y - 1))


static func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _pick(weights: Array) -> int:
	var total := 0
	for e in weights:
		total += int(e[1])
	var r := rng.range_int(total)
	for e in weights:
		r -= int(e[1])
		if r < 0:
			return str(e[0]).unicode_at(0)
	return str(weights[0][0]).unicode_at(0)


# --- Étapes -----------------------------------------------------------------------------------

## Départs en miroir : chaque joueur part d'un coin, à la même distance des bords.
func _place_starts() -> void:
	var s := int(p.start_inset)
	var dx := _rand(0, 2)
	var dy := _rand(0, 2)
	var left := s + dx
	var right := w - 1 - s - dx
	var top := s + dy
	var bottom := h - 1 - s - dy
	starts = [Vector2i(left, top), Vector2i(right, top), Vector2i(left, bottom), Vector2i(right, bottom)]
	for i in starts.size():
		var c := starts[i]
		_put(c + Vector2i.LEFT, EMPTY)
		_put(c + Vector2i.RIGHT, EMPTY)
		_put(c, DIGITS.unicode_at(i))
		_protect(c, 2)


## Extractions à distance égale des départs (au jeu de ±2 cases près).
func _place_exits() -> void:
	@warning_ignore("integer_division")
	var cx := w / 2
	@warning_ignore("integer_division")
	var cy := h / 2
	var top := starts[0].y
	var bottom := starts[2].y
	var left := starts[0].x
	var right := starts[1].x
	var spots: Array[Vector2i] = []
	match int(p.extractions):
		2:
			spots = [Vector2i(cx, top), Vector2i(cx, bottom)]
		3:
			spots = [Vector2i(cx, top), Vector2i(cx, bottom), Vector2i(cx, cy)]
		_:
			spots = [Vector2i(cx, top), Vector2i(cx, bottom), Vector2i(left, cy), Vector2i(right, cy)]
	exits = []
	for c in spots:
		var e := c + Vector2i(_rand(-2, 2), _rand(-1, 1))
		e.x = clampi(e.x, 2, w - 3)
		e.y = clampi(e.y, 2, h - 3)
		_put(e + Vector2i.LEFT, EMPTY)
		_put(e + Vector2i.RIGHT, EMPTY)
		_put(e, EXIT)
		_protect(e, 1)
		exits.append(e)


## Galerie vide en marche aléatoire, surtout horizontale ; elle évite les abords des départs.
func _gallery() -> void:
	var c := Vector2i(_rand(2, w - 3), _rand(2, h - 3))
	var dir := Vector2i.RIGHT if _chance(50) else Vector2i.LEFT
	var length := int(p.gallery_length) + _rand(-4, 4)
	for i in length:
		if _inside(c) and not _is_protected(c) and _ch(c) == DIRT:
			_put(c, EMPTY)
		if _chance(25):
			if dir.y == 0:
				dir = Vector2i.DOWN if _chance(50) else Vector2i.UP
			else:
				dir = Vector2i.RIGHT if _chance(50) else Vector2i.LEFT
		var n := c + dir
		if n.x < 2 or n.y < 2 or n.x > w - 3 or n.y > h - 3:
			dir = -dir
			n = c + dir
		c = n


func _room() -> void:
	var rw := _rand(3, 5)
	var rh := _rand(2, 3)
	var o := Vector2i(_rand(2, w - 3 - rw), _rand(2, h - 3 - rh))
	for y in rh:
		for x in rw:
			var c := o + Vector2i(x, y)
			if not _is_protected(c) and _ch(c) == DIRT:
				_put(c, EMPTY)


## Segment de mur intérieur (parfois fissuré), loin des départs et des extractions.
func _wall() -> void:
	var ch := CRACKED if _chance(int(p.cracked_walls)) else WALL
	var c := Vector2i(_rand(3, w - 4), _rand(3, h - 4))
	var dir := Vector2i.RIGHT if _chance(50) else Vector2i.DOWN
	for i in _rand(3, 6):
		if not _inside(c) or c.x < 2 or c.y < 2 or c.x > w - 3 or c.y > h - 3:
			break
		var near := false
		for s in starts:
			near = near or _cheb(s, c) <= 3
		for e in exits:
			near = near or _cheb(e, c) <= 2
		if not near:
			_put(c, ch)
		c += dir


## Une zone riche par quart, loin de son départ : rochers serrés et cristaux précieux (souvent sous un
## rocher). Le même lot de cristaux dans chaque zone.
func _place_rich_zones() -> void:
	var r := int(p.rich_radius)
	var loot: Array[int] = []
	for i in int(p.rich_crystals):
		loot.append(_pick(RICH_WEIGHTS))
	# Centre choisi dans le quart de P1, puis reporté en miroir dans les trois autres.
	var rect := _quadrant_rect(0).grow(-r)
	var center := _random_in(rect)
	for k in 40:
		var ok := _cheb(center, starts[0]) >= 8
		for q in 4:
			ok = ok and not _near_exit(_mirror(center, q), r + 1)
		if ok:
			break
		center = _random_in(rect)
	rich = []
	for q in 4:
		rich.append(_mirror(center, q))
	for z in rich:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var c := z + Vector2i(x, y)
				if _inside(c) and not _is_protected(c) and _ch(c) == DIRT and _chance(int(p.rich_rock_density)):
					_put(c, ROCK)
	for ch in loot:
		var spot := Vector2i(_rand(-r, r), _rand(-r + 1, r))
		for q in 4:
			var c := _mirror(center + spot, q)
			if _inside(c) and not _is_protected(c) and _ch(c) != WALL and _ch(c) != CRACKED and _ch(c) != EXIT:
				_put(c, ch)
				var above := c + Vector2i.UP
				if _inside(above) and not _is_protected(above) and _ch(above) == DIRT and _chance(60):
					_put(above, ROCK)


## Case symétrique de c (prise dans le quart de P1) dans le quart q.
func _mirror(c: Vector2i, q: int) -> Vector2i:
	return Vector2i(w - 1 - c.x if q % 2 == 1 else c.x, h - 1 - c.y if q >= 2 else c.y)


func _near_exit(c: Vector2i, d: int) -> bool:
	for e in exits:
		if _cheb(e, c) <= d:
			return true
	return false


func _in_rich(c: Vector2i) -> bool:
	for z in rich:
		if _cheb(z, c) <= int(p.rich_radius):
			return true
	return false


func _place_rocks() -> void:
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := Vector2i(x, y)
			if _ch(c) == DIRT and not _is_protected(c) and not _in_rich(c) and _chance(int(p.rock_density)):
				_put(c, ROCK)


## Cristaux ordinaires et caisses : chaque objet est placé dans le quart de P1 puis reporté en miroir
## dans les trois autres (à une case près si la place est prise). Chaque départ a ainsi le même butin aux
## mêmes distances ; rochers, galeries et murs restent tirés au hasard, la grotte n'est pas symétrique.
func _place_common_crystals() -> void:
	for i in int(p.crystals_per_quadrant):
		_place_mirrored(_pick(COMMON_WEIGHTS), 2, [DIRT])


func _place_crates() -> void:
	for i in int(p.support_crates):
		_place_mirrored("S".unicode_at(0), 4, [DIRT, EMPTY])
	for i in int(p.dynamite_crates):
		_place_mirrored("D".unicode_at(0), 4, [DIRT, EMPTY])
	for i in int(p.get("gadget_crates", 0)):
		_place_mirrored("?".unicode_at(0), 4, [DIRT, EMPTY])


func _place_mirrored(ch: int, min_start: int, on: Array) -> void:
	var rect := _quadrant_rect(0)
	for k in 30:
		var c := _random_in(rect)
		if _cheb(c, starts[0]) < min_start or _in_rich(c) or _is_protected(c):
			continue
		for q in 4:
			var m := _mirror(c, q)
			for d in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var t: Vector2i = m + d
				if _inside(t) and int(_ch(t)) in on and not _is_protected(t) and not _in_rich(t) and not _near_exit(t, 1):
					_put(t, ch)
					break
		return


func _open(c: Vector2i) -> bool:
	var ch := _ch(c)
	return ch == EMPTY or DIGITS.contains(char(ch))


func _falls(c: Vector2i) -> bool:
	return FALLING.contains(char(_ch(c)))


## Tassement : un objet au-dessus d'une case vide y descend, un objet qui roulerait est calé avec de la
## terre ; rien ne repose sur un départ. Au départ de la partie, plus rien ne bouge.
func _settle() -> void:
	for pass_i in h * 3:
		var changed := false
		for y in range(h - 2, 0, -1):
			for x in range(1, w - 1):
				var c := Vector2i(x, y)
				if not _falls(c):
					continue
				var below := c + Vector2i.DOWN
				if _open(below):
					if DIGITS.contains(char(_ch(below))) or _is_protected(below):
						_put(c, EMPTY)      # jamais d'objet au-dessus d'un départ ou d'une extraction
					else:
						_put(below, _ch(c))
						_put(c, EMPTY)
					changed = true
				elif _falls(below) or _ch(below) == WALL or _ch(below) == CRACKED:   # on roule aussi sur les murs
					for d in [Vector2i.LEFT, Vector2i.RIGHT]:
						var side: Vector2i = c + d
						if _open(side) and _open(side + Vector2i.DOWN):
							if _is_protected(side) or DIGITS.contains(char(_ch(side))):
								_put(c, EMPTY)
							else:
								_put(side, DIRT)
							changed = true
							break
		if not changed:
			return


## Créatures dans les galeries, loin des départs ; les papillons près des zones riches.
func _place_creatures() -> void:
	var cells: Array[Vector2i] = []
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := Vector2i(x, y)
			if _ch(c) != EMPTY or _is_protected(c):
				continue
			var far := true
			for s in starts:
				far = far and _cheb(s, c) >= 9
			if far and not _near_exit(c, 3) and _open_neighbours(c) >= 1:
				cells.append(c)
	for kind in ["b", "f"]:
		var count := int(p.beetles) if kind == "b" else int(p.butterflies)
		for i in count:
			if cells.is_empty():
				return
			var pick := cells[rng.range_int(cells.size())]
			if kind == "f":
				for k in 20:
					var c := cells[rng.range_int(cells.size())]
					var near_rich := false
					for z in rich:
						near_rich = near_rich or _cheb(z, c) <= int(p.rich_radius) + 3
					if near_rich:
						pick = c
						break
			_put(pick, kind.unicode_at(0))
			cells = cells.filter(func(c: Vector2i) -> bool: return _cheb(c, pick) >= 6)


func _open_neighbours(c: Vector2i) -> int:
	var n := 0
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if _ch(c + d) == EMPTY:
			n += 1
	return n
