extends SceneTree
## Construit les niveaux prédéfinis de data/levels/series/ : 8 grottes dessinées pour RockFall, chacune en
## 5 difficultés. Chaque grotte est décrite ici par une fonction (structures, puis remplissage réglé par la
## difficulté) ; le résultat est écrit en JSON (docs/LEVEL_FORMAT.md) puis contrôlé par LevelValidator.
##   godot --headless --path . --script res://tools/build_series.gd -- [dossier, data/levels/series] [afficher]
##
## Toutes les grottes font 40 × 24 et sont dessinées dans le quart haut-gauche puis reportées en miroir
## (4 départs dans les coins) : chaque joueur a la même grotte que les autres, vue dans un miroir.
## Difficulté 1 → 5 : plus de rochers, de créatures et de magma, murs moins souvent fissurés, moins de caisses.

const W := 40
const H := 24
const HW := 20   ## colonnes du quart gauche : 0..19 (19 et 20 se font face)
const HH := 12   ## rangées du quart haut : 0..11

## id, nom affiché, description (une ligne, pour les menus et la doc).
const SERIES := [
	["strates", "Les Strates", "Bancs de pierre percés en quinconce : il faut descendre étage par étage."],
	["ruche", "La Ruche", "Des alvéoles murées, chacune avec son trésor, parfois son papillon."],
	["colonnes", "Les Colonnes", "Des piles de rochers au-dessus des cristaux : creuser dessous, puis fuir."],
	["coulee", "La Coulée", "Du magma au cœur de la grotte, qui gagne du terrain."],
	["dedale", "Le Dédale", "Un labyrinthe de murs où rôdent des scarabées."],
	["eboulis", "L'Éboulis", "Un chaos de rochers : chaque pas peut déclencher une avalanche."],
	["coffre", "Le Coffre", "Une salle forte au centre, pleine de cristaux solaires. Il faut l'ouvrir."],
	["galeries", "Les Galeries", "Grands couloirs vides sous des plafonds chargés de rochers."],
]

var g: Array[PackedByteArray] = []
var rng: DetRng
var creatures: Array = []   ## [car, Vector2i] posés après le tassement
var d := 1                  ## difficulté


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "res://data/levels/series"
	var show := args.size() > 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out) if out.begins_with("res://") else out)
	var failures := 0
	for si in SERIES.size():
		var s: Array = SERIES[si]
		for diff in range(1, 6):
			var rows := build(str(s[0]), diff)
			var report := LevelValidator.validate(rows, {"full": true, "handmade": true})
			var path := out.path_join("%s_%d.json" % [s[0], diff])
			var data := {"name": "%s · difficulté %d" % [s[1], diff], "version": 1, "series": s[0], "series_name": s[1],
				"series_index": si, "difficulty": diff, "description": s[2], "rules": _rules(str(s[0]), diff), "rows": Array(rows)}
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.store_string(JSON.stringify(data, " ", false))
			f.close()
			print("%-22s %s  sorties %s  butin %s" % ["%s %d" % [s[1], diff], "OK " if report.ok else "REFUS",
				str(report.stats.get("exit_distances", [])), str(report.stats.get("loot_shares", []))])
			if not report.ok:
				failures += 1
				print("    ", report.errors)
			if show:
				print("\n".join(rows))
	print("RESULT %s" % ("OK" if failures == 0 else "ÉCHEC (%d)" % failures))
	quit(0 if failures == 0 else 1)


## Règles de simulation propres au niveau (lues par LevelData, appliquées à GameSimulation).
func _rules(id: String, diff: int) -> Dictionary:
	if id == "coulee" or (id == "coffre" and diff >= 4) or (id == "galeries" and diff == 5):
		# Lent au début, plus pressant après 90 s ; il durcit en rochers s'il dépasse 240 cases.
		return {"magma_grow_percent": [1, 1, 2, 2, 3][diff - 1], "magma_fast_percent": 2 + diff, "magma_max_cells": 240}
	return {}


func build(id: String, diff: int) -> PackedStringArray:
	d = diff
	rng = DetRng.new(id.hash() & 0x7FFFFFFF + diff * 7919)
	creatures = []
	g = []
	for y in H:
		var row := PackedByteArray()
		row.resize(W)
		row.fill(":".unicode_at(0))
		g.append(row)
	call("_" + id)
	_frame()
	_starts()
	for y in H:
		for x in W:
			if g[y][x] == "_".unicode_at(0):
				g[y][x] = ":".unicode_at(0)
	_settle()
	for c in creatures:
		_put(c[1].x, c[1].y, c[0])
	var rows := PackedStringArray()
	for row in g:
		rows.append(row.get_string_from_ascii())
	return rows


# --- Dessin (quart haut-gauche, reporté en miroir) -----------------------------------------------

func _put(x: int, y: int, ch: String) -> void:
	var v := ch.unicode_at(0)
	g[y][x] = v
	g[y][W - 1 - x] = v
	g[H - 1 - y][x] = v
	g[H - 1 - y][W - 1 - x] = v


func _at(x: int, y: int) -> String:
	return char(g[y][x])


func _rect(x0: int, y0: int, x1: int, y1: int, ch: String, filled := true) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if filled or x == x0 or x == x1 or y == y0 or y == y1:
				_put(x, y, ch)


## Extraction, et ses abords gardés en terre (aucun rocher ne vient la boucher).
func _exit(x: int, y: int) -> void:
	_put(x, y, "E")
	for dir in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n: Vector2i = Vector2i(x, y) + dir
		if n.x > 0 and n.y > 0 and n.x < HW and n.y < HH and _at(n.x, n.y) == ":":
			_put(n.x, n.y, "_")


## Chemin de terre réservé (aucun rocher n'y sera semé) passant par les points donnés, en équerre.
func _path(points: Array) -> void:
	for i in points.size() - 1:
		var a: Vector2i = points[i]
		var b: Vector2i = points[i + 1]
		var c := a
		while c != b:
			if _at(c.x, c.y) == ":":
				_put(c.x, c.y, "_")
			if c.x != b.x:
				c.x += signi(b.x - c.x)
			else:
				c.y += signi(b.y - c.y)
		if _at(b.x, b.y) == ":":
			_put(b.x, b.y, "_")


## Niche horizontale vide (x0..x1, rangée y) pour une créature : terre gardée au-dessus et au-dessous, pour
## que rien n'y tombe (et que la grotte reste la même en miroir).
func _pocket(x0: int, x1: int, y: int) -> void:
	for x in range(x0, x1 + 1):
		_put(x, y, ".")
		for dy in [-1, 1]:
			var ch := _at(x, y + dy)
			if y + dy > 0 and y + dy < HH and ch != "#" and ch != "%" and ch != "E" and ch != "~":
				_put(x, y + dy, "_")


func _creature(x: int, y: int, ch: String) -> void:
	_put(x, y, ".")
	creatures.append([ch, Vector2i(x, y)])


func _chance(p: int) -> bool:
	return rng.range_int(100) < p


func _rand(lo: int, hi: int) -> int:
	return lo + rng.range_int(hi - lo + 1)


## Remplit au hasard les cases de terre du rectangle (quart gauche-haut) : rochers et cristaux.
func _scatter(x0: int, y0: int, x1: int, y1: int, rock_pct: int, crystal_pct: int, rich := false) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if _at(x, y) != ":" or _at(x, y - 1) == "." or _at(x, y + 1) == ".":
				continue   # rien juste au-dessus ou au-dessous d'un vide : la grotte reste la même en miroir
			var r := rng.range_int(100)
			if r < rock_pct:
				_put(x, y, "O")
			elif r < rock_pct + crystal_pct:
				_put(x, y, _crystal(rich))


func _crystal(rich: bool) -> String:
	var r := rng.range_int(100)
	if rich:
		return "g" if r < 25 else ("r" if r < 65 else "a")
	return "s" if r < 50 else ("e" if r < 80 else ("a" if r < 95 else "r"))


## Pourtour, et coins des départs dégagés.
func _frame() -> void:
	for x in W:
		g[0][x] = "#".unicode_at(0)
		g[H - 1][x] = "#".unicode_at(0)
	for y in H:
		g[y][0] = "#".unicode_at(0)
		g[y][W - 1] = "#".unicode_at(0)


func _starts() -> void:
	# Départ en (2, 2) dans chaque coin : une petite niche sûre, sans rien de dangereux autour.
	for y in range(1, 4):
		for x in range(1, 4):
			var ch := _at(x, y)
			if ch == "O" or ch == "~" or "searg".contains(ch):
				_put(x, y, ":")
	_put(1, 2, ".")
	_put(3, 2, ".")
	g[2][2] = "1".unicode_at(0)
	g[2][W - 3] = "2".unicode_at(0)
	g[H - 3][2] = "3".unicode_at(0)
	g[H - 3][W - 3] = "4".unicode_at(0)


## Tassement : aucun objet ne doit tomber ni rouler au départ (même règle que LevelGenerator).
func _settle() -> void:
	var falls := "Osearg"
	for p in H * 3:
		var changed := false
		for y in range(H - 2, 0, -1):
			for x in range(1, W - 1):
				var ch := char(g[y][x])
				if not falls.contains(ch):
					continue
				var below := char(g[y + 1][x])
				if _is_open(x, y + 1):
					if "1234".contains(below) or _creature_at(x, y + 1):
						g[y][x] = ".".unicode_at(0)
					else:
						g[y + 1][x] = g[y][x]
						g[y][x] = ".".unicode_at(0)
					changed = true
				elif falls.contains(below) or below == "#" or below == "%":   # on roule aussi sur les murs
					for dx in [-1, 1]:
						if _is_open(x + dx, y) and _is_open(x + dx, y + 1):
							g[y][x + dx] = ":".unicode_at(0) if not "1234".contains(char(g[y][x + dx])) and not _creature_at(x + dx, y) else g[y][x + dx]
							if "1234".contains(char(g[y][x + dx])) or _creature_at(x + dx, y):
								g[y][x] = ".".unicode_at(0)
							changed = true
							break
		if not changed:
			return


func _is_open(x: int, y: int) -> bool:
	var ch := char(g[y][x])
	return ch == "." or "1234".contains(ch)


func _creature_at(x: int, y: int) -> bool:
	for c in creatures:
		if c[1] == Vector2i(x, y) or c[1] == Vector2i(W - 1 - x, y) or c[1] == Vector2i(x, H - 1 - y) \
				or c[1] == Vector2i(W - 1 - x, H - 1 - y):
			return true
	return false


func _crates(count: int, x0: int, y0: int, x1: int, y1: int) -> void:
	for i in count:
		for k in 40:
			var x := _rand(x0, x1)
			var y := _rand(y0, y1)
			if _at(x, y) == ":" or _at(x, y) == ".":
				_put(x, y, "S" if i % 2 == 0 else "D")
				break


# --- Les grottes ------------------------------------------------------------------------------

## Bancs de pierre horizontaux, percés d'un passage qui change de côté à chaque étage.
func _strates() -> void:
	var wall := "%" if d <= 2 else "#"
	var gaps := [8, 15, 5]
	for k in 3:
		var y := 4 + k * 3
		_rect(1, y, HW - 1, y, wall)
		_put(gaps[k], y, "_")
		_put(gaps[k] + 1, y, "_")
		if d >= 3:
			_put(17 - gaps[k] / 2, y, "_")   # un second passage, étroit
	_exit(HW - 1, HH - 1)
	_path([Vector2i(3, 3), Vector2i(8, 3), Vector2i(8, 5), Vector2i(15, 5), Vector2i(15, 8), Vector2i(5, 8),
		Vector2i(5, 11), Vector2i(HW - 2, 11)])
	if d >= 3:
		_path([Vector2i(1, 1), Vector2i(13, 1), Vector2i(13, 6), Vector2i(10, 6), Vector2i(10, 9), Vector2i(15, 9),
			Vector2i(15, 11)])
	_scatter(4, 1, HW - 1, HH - 1, 8 + 4 * d, 9)
	for k in 3:
		_put(_rand(10, 13) if k != 1 else _rand(4, 7), 5 + k * 3, _crystal(true))
	_crates(5 - d / 2, 5, 1, 17, 3)
	if d >= 3:
		_pocket(10, 12, 6)
		_creature(11, 6, "b")
	if d >= 4:
		_pocket(14, 16, 9)
		_creature(15, 9, "f")


## Alvéoles 5 × 4 murées (fissurées aux premières difficultés), chacune avec un trésor.
func _ruche() -> void:
	_exit(HW - 1, 1)
	_path([Vector2i(3, 2), Vector2i(HW - 2, 2), Vector2i(HW - 2, 1)])
	_path([Vector2i(2, 3), Vector2i(2, 11), Vector2i(11, 11), Vector2i(11, 3)])
	var wall := "%" if d <= 2 else "#"
	for cx in [5, 12]:
		for cy in [3, 7]:
			_rect(cx, cy, cx + 4, cy + 3, wall, false)
			_rect(cx + 1, cy + 1, cx + 3, cy + 2, "_")
			_put(cx + 2, cy + 2, _crystal(true))
			_put(cx + 1, cy + 2, _crystal(false))
			_put(cx + 3, cy + 1, _crystal(false))
			if d >= 3:
				_put(cx + 2, cy, "_")   # une porte en haut : on peut entrer sans dynamite
	_scatter(3, 1, HW - 1, HH - 1, 6 + 3 * d, 6)
	if d >= 4:
		_pocket(13, 16, 11)
		_creature(14, 11, "f")
	_crates(6 - d, 3, 1, 18, 2)


## Piles de rochers sur des cristaux précieux, séparées par des colonnes de mur.
func _colonnes() -> void:
	_exit(HW - 1, HH - 1)
	_path([Vector2i(3, 3), Vector2i(3, 11), Vector2i(HW - 2, 11)])
	_path([Vector2i(3, 2), Vector2i(7, 2), Vector2i(7, 11)])
	var top := 6 - mini(d, 4)
	for k in 4:
		var x := 5 + k * 4
		for y in range(top, 10):
			_put(x, y, "O")
		_put(x, 10, _crystal(true))
		if k % 2 == 1 and x + 2 < HW - 1:
			for y in range(2, 9):
				_put(x + 2, y, "#")
	_scatter(4, 1, HW - 1, HH - 1, 4 + 2 * d, 7)
	_crates(4, 4, 1, 17, 2)
	if d >= 3:
		_pocket(14, 16, 11)
		_creature(15, 11, "b")


## Une poche de magma au centre (enfermée au niveau 1 : elle refroidit en émeraudes), des cristaux autour.
func _coulee() -> void:
	_exit(HW - 1, 4)
	_path([Vector2i(3, 2), Vector2i(HW - 2, 2), Vector2i(HW - 2, 4)])
	@warning_ignore("integer_division")
	var r := 1 + d / 2
	for y in range(HH - r, HH):
		for x in range(HW - 2 - r, HW):
			_put(x, y, "~")
	if d == 1:
		_rect(HW - 4 - r, HH - r - 1, HW - 1, HH - r - 1, "#")
		_rect(HW - 4 - r, HH - r - 1, HW - 4 - r, HH - 1, "#")
	_scatter(4, 1, HW - 1, HH - 1, 6 + 3 * d, 10)
	for k in 4 + d:
		_put(_rand(9, 16), _rand(5, 8), _crystal(k % 2 == 0))
	_crates(4, 4, 1, 12, 3)
	if d >= 4:
		_pocket(6, 8, 9)
		_creature(7, 9, "f")


## Labyrinthe : couloirs creusés dans un bloc de murs, sur une grille de 2 cases.
func _dedale() -> void:
	_rect(4, 1, HW - 1, HH - 1, "#")
	# Arbre couvrant aléatoire (parcours en profondeur) sur les nœuds (5 + 2i, 2 + 2j).
	var nodes := Vector2i(7, 5)
	var seen := {}
	var stack: Array[Vector2i] = [Vector2i(0, 0)]
	seen[Vector2i(0, 0)] = true
	while not stack.is_empty():
		var c: Vector2i = stack[-1]
		_put(5 + 2 * c.x, 2 + 2 * c.y, ".")
		var next: Array[Vector2i] = []
		for dir in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var n: Vector2i = c + dir
			if n.x >= 0 and n.y >= 0 and n.x < nodes.x and n.y < nodes.y and not seen.has(n):
				next.append(n)
		if next.is_empty():
			stack.pop_back()
			continue
		var n := next[rng.range_int(next.size())]
		seen[n] = true
		_put(5 + c.x + n.x, 2 + c.y + n.y, ".")
		stack.append(n)
	# Quelques murs en moins (plusieurs chemins), fissurés aux premiers niveaux.
	for k in 8 - d:
		var x := _rand(6, 17)
		var y := _rand(2, 10)
		if _at(x, y) == "#" and (x % 2 == 0) != (y % 2 == 0):
			_put(x, y, "%" if d <= 2 else ".")
	for y in range(1, HH):
		for x in range(5, HW):
			if _at(x, y) == "." and _at(x, y - 1) != "." and _at(x, y + 1) != "." and _chance(30):
				_put(x, y, _crystal(_chance(20)))
	# Entrée en terre (les scarabées ne la franchissent pas) et sortie au bout du dédale.
	_put(4, 2, "_")
	_put(HW - 2, HH - 2, ".")
	_put(HW - 1, HH - 2, ".")
	_put(HW - 1, HH - 1, "E")
	_scatter(1, 5, 3, HH - 1, 10 + 3 * d, 15)
	if d >= 2:
		_creature(11, 6, "b")
	if d >= 4:
		_creature(15, 2, "b")
	_crates(2, 1, 6, 3, 10)


## Chaos de rochers, peu de terre : chaque pas en déclenche d'autres.
func _eboulis() -> void:
	_exit(HW - 1, HH - 1)
	_path([Vector2i(3, 2), Vector2i(10, 2), Vector2i(10, 11), Vector2i(HW - 2, 11)])
	_path([Vector2i(2, 3), Vector2i(2, 8), Vector2i(15, 8), Vector2i(15, 11)])
	_path([Vector2i(1, 3), Vector2i(1, 11), Vector2i(9, 11)])
	_scatter(4, 1, HW - 1, HH - 1, 22 + 5 * d, 12)
	_scatter(1, 5, 3, HH - 1, 15 + 3 * d, 10)
	for k in 3:
		_put(_rand(11, 18), _rand(4, 7), _crystal(true))
	_crates(5 - d / 2, 4, 1, 16, 3)


## Salle forte au centre : murs (fissurés aux niveaux 1 et 2), cristaux solaires dedans ; magma tout près
## aux niveaux 4 et 5, un papillon de garde à partir du niveau 2.
func _coffre() -> void:
	_exit(HW - 1, 2)
	_path([Vector2i(3, 2), Vector2i(HW - 2, 2)])
	_path([Vector2i(2, 3), Vector2i(2, 9), Vector2i(13, 9), Vector2i(13, 10)])
	var wall := "%" if d <= 2 else "#"
	_rect(HW - 6, HH - 5, HW - 1, HH - 5, wall)
	_rect(HW - 6, HH - 5, HW - 6, HH - 1, wall)
	_rect(HW - 5, HH - 4, HW - 1, HH - 1, "_")
	for x in range(HW - 5, HW):
		_put(x, HH - 1, "g" if (x + d) % 3 == 0 else "r")
		_put(x, HH - 3, "a" if x % 2 == 0 else "_")
	if d >= 3:
		_put(HW - 6, HH - 2, "%")   # un pan fissuré : une dynamite suffit
	_scatter(4, 1, HW - 1, HH - 1, 6 + 3 * d, 7)
	if d >= 4:
		_put(9, 6, "~")
	_crates(3 + (5 - d) / 2, 4, 1, 14, 4)
	if d >= 2:
		_pocket(8, 11, 11)
		_creature(9, 11, "f")


## Grands couloirs vides sous des plafonds de terre chargés de rochers et de cristaux.
func _galeries() -> void:
	_exit(HW - 1, 1)
	_path([Vector2i(3, 2), Vector2i(HW - 2, 2), Vector2i(HW - 2, 1)])
	for y in [5, 9]:
		_rect(5, y, HW - 1, y + 1, ".")
		_put(5, y, "#")
		_put(5, y + 1, "#")
		for x in range(6, HW - 1):
			_put(x, y - 1, "_")   # plafond de terre : ce qui est au-dessus ne tombe qu'une fois creusé
			if _chance(30 + 5 * d):
				_put(x, y - 2, "O")
			elif _chance(40):
				_put(x, y - 2, _crystal(_chance(30)))
	_scatter(3, 1, HW - 1, HH - 1, 5 + 3 * d, 8)
	if d >= 2:
		_creature(12, 6, "f" if d % 2 == 0 else "b")
	if d >= 3:
		_creature(9, 10, "b")
	if d == 5:
		_put(HW - 1, 7, "~")
	_crates(4, 4, 1, 17, 3)
