class_name WorldRenderer
extends Node2D
## Rendu PROVISOIRE de la phase 1 : formes simples dessinées en code, lisibles et distinctes.
## Lit la simulation sans jamais la modifier ; interpole mineurs et objets entre deux ticks.
## Sera remplacé en phase 6 par TileMapLayer + sprites + éclairage 2D (docs/PLAN_DE_DEVELOPPEMENT.md §3.1).

const S := GameConfig.CELL_PIXELS

const COL_BACK := Color(0.16, 0.09, 0.13)
const COL_DIRT := Color(0.72, 0.40, 0.16)
const COL_DIRT_DARK := Color(0.55, 0.29, 0.11)
const COL_WALL := Color(0.45, 0.46, 0.52)
const COL_WALL_LINE := Color(0.30, 0.31, 0.36)
const COL_CRACK := Color(0.12, 0.12, 0.14)
const COL_ROCK := Color(0.62, 0.62, 0.66)
const COL_ROCK_DARK := Color(0.38, 0.38, 0.42)
const CRYSTAL_COLORS := {
	Cell.Obj.SAPPHIRE: Color(0.25, 0.6, 1.0),
	Cell.Obj.EMERALD: Color(0.2, 0.9, 0.4),
	Cell.Obj.AMETHYST: Color(0.7, 0.35, 1.0),
	Cell.Obj.RUBY: Color(1.0, 0.2, 0.3),
	Cell.Obj.SUN_CRYSTAL: Color(1.0, 0.82, 0.15),
}

var session: GameSession
var local_id := 1
var _motions := {}          ## index de case d'arrivée -> {from: Vector2i, start: int, ticks: int}
var _flashes: Array[Dictionary] = []   ## effets temporaires : {cell, kind, start}


func setup(p_session: GameSession, p_local_id: int) -> void:
	session = p_session
	local_id = p_local_id
	_motions.clear()
	_flashes.clear()
	session.stepped.connect(_on_stepped)


func _on_stepped(events: Array[Dictionary]) -> void:
	var w := session.sim.world
	for e in events:
		match e.type:
			"obj_move":
				var to: Vector2i = e.to
				var from: Vector2i = e.from
				# Si l'objet arrivait déjà en glissant, on repart de sa position affichée.
				_motions.erase(w.idx(from))
				_motions[w.idx(to)] = {"from": from, "start": session.sim.tick, "ticks": int(e.ticks)}
			"dig", "collect", "death", "secure", "respawn", "explosion", "crystal_spawn", "creature_death", \
					"pickup", "support_placed", "support_removed", "support_destroyed":
				_flashes.append({"cell": e.cell, "kind": e.type, "start": session.sim.tick, "obj": e.get("obj", 0),
					"radius": e.get("radius", 1)})


func _process(_delta: float) -> void:
	queue_redraw()


## Position affichée (en pixels, centre de case) d'un mineur, interpolée.
func miner_pos(m: Miner) -> Vector2:
	var t := session.display_tick()
	# L'affichage montre le tick t entre (tick - 1) et tick : un pas commencé au tick move_tick s'affiche
	# donc à partir de t = move_tick - 1, sans quoi le mineur marque une pause d'un tick à chaque case.
	var k := clampf((t - m.move_tick + 1.0) / float(session.sim.move_ticks), 0.0, 1.0)
	return _center(m.from_cell).lerp(_center(m.cell), k)


func _center(c: Vector2i) -> Vector2:
	return Vector2(c) * S + Vector2(S, S) * 0.5


func _draw() -> void:
	if session == null or session.sim == null:
		return
	var sim := session.sim
	var w := sim.world
	var t := session.display_tick()
	var rect := _visible_cells(w)
	draw_rect(Rect2(Vector2.ZERO, Vector2(w.width, w.height) * S), COL_BACK)
	# Terrain
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_draw_terrain(Vector2i(x, y), w.terrain[y * w.width + x])
	# Supports (structure)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if w.structure[y * w.width + x] == Cell.Struct.SUPPORT:
				_draw_support(Vector2(x, y) * S)
	# Charges de dynamite
	for ch in sim.charges:
		_draw_charge(_center(ch.cell), ch.timer)
	# Objets
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var i := y * w.width + x
			var o := w.obj[i]
			if o == Cell.Obj.NONE:
				continue
			var p := _center(Vector2i(x, y))
			var motion: Dictionary = _motions.get(i, {})
			if not motion.is_empty():
				var k := clampf((t - motion.start + 1.0) / motion.ticks, 0.0, 1.0)
				if k >= 1.0 and t > motion.start + motion.ticks:
					_motions.erase(i)
				p = _center(motion.from).lerp(p, k)
			var st := w.state[i]
			if st == Cell.State.PENDING_FALL or st == Cell.State.PENDING_ROLL_LEFT or st == Cell.State.PENDING_ROLL_RIGHT:
				p.x += sin(Time.get_ticks_msec() * 0.06) * 3.0   # tremble : danger imminent
			if o == Cell.Obj.ROCK:
				_draw_rock(p)
			elif Cell.is_item(o):
				_draw_item(p, o)
			else:
				_draw_crystal(p, o)
	# Créatures
	for cr in sim.creatures:
		var k := clampf((t - cr.move_tick + 1.0) / float(sim.creature_move_ticks), 0.0, 1.0)
		_draw_creature(cr, _center(cr.from_cell).lerp(_center(cr.cell), k))
	# Mineurs
	for m in sim.miners:
		if m.alive:
			_draw_miner(m, miner_pos(m))
	_draw_flashes(t)


func _visible_cells(w: GridWorld) -> Rect2i:
	var xf := get_canvas_transform().affine_inverse()
	var vp := get_viewport_rect()
	var a := xf * vp.position
	var b := xf * vp.end
	var r := Rect2i(Vector2i(floori(minf(a.x, b.x) / S) - 1, floori(minf(a.y, b.y) / S) - 1),
		Vector2i(ceili(absf(b.x - a.x) / S) + 3, ceili(absf(b.y - a.y) / S) + 3))
	return r.intersection(Rect2i(0, 0, w.width, w.height))


func _draw_terrain(c: Vector2i, ter: int) -> void:
	var r := Rect2(Vector2(c) * S, Vector2(S, S))
	match ter:
		Cell.Terrain.DIRT:
			draw_rect(r.grow(-1), COL_DIRT)
			var h := (c.x * 73856093) ^ (c.y * 19349663)   # motif fixe par case
			for k in 4:
				var px := float((h >> (k * 5)) & 31) / 31.0
				var py := float((h >> (k * 5 + 3)) & 31) / 31.0
				draw_circle(r.position + Vector2(8 + px * (S - 16), 8 + py * (S - 16)), 4.0, COL_DIRT_DARK)
		Cell.Terrain.WALL, Cell.Terrain.CRACKED_WALL:
			draw_rect(r, COL_WALL)
			for row in 2:
				var y := r.position.y + row * S * 0.5
				draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), COL_WALL_LINE, 2)
				var off := S * 0.25 if row == 0 else S * 0.75
				draw_line(Vector2(r.position.x + off, y), Vector2(r.position.x + off, y + S * 0.5), COL_WALL_LINE, 2)
			if ter == Cell.Terrain.CRACKED_WALL:
				var p := r.position
				draw_polyline(PackedVector2Array([p + Vector2(10, 6), p + Vector2(26, 26), p + Vector2(20, 38),
					p + Vector2(40, 52), p + Vector2(54, 60)]), COL_CRACK, 3)
		Cell.Terrain.EXTRACTION:
			draw_rect(r.grow(-3), Color(0.1, 0.5, 0.2))
			draw_rect(r.grow(-3), Color(0.3, 1.0, 0.4), false, 4)
			var p := r.position
			for dx in [14, 30]:
				draw_polyline(PackedVector2Array([p + Vector2(dx, 18), p + Vector2(dx + 12, 32), p + Vector2(dx, 46)]),
					Color(0.6, 1.0, 0.6), 5)


func _draw_rock(p: Vector2) -> void:
	var pts := PackedVector2Array()
	for k in 8:
		var a := TAU * k / 8.0 + 0.2
		pts.append(p + Vector2(cos(a), sin(a)) * S * (0.44 if k % 2 == 0 else 0.4))
	draw_colored_polygon(pts, COL_ROCK)
	pts.append(pts[0])
	draw_polyline(pts, COL_ROCK_DARK, 3)
	draw_line(p + Vector2(-10, -8), p + Vector2(6, -14), Color(0.85, 0.85, 0.9), 3)


## Une forme différente par cristal (CdC §8 : pas seulement une couleur).
func _draw_crystal(p: Vector2, o: int) -> void:
	var col: Color = CRYSTAL_COLORS.get(o, Color.WHITE)
	var r := S * 0.34
	var pts := PackedVector2Array()
	match o:
		Cell.Obj.SAPPHIRE:   # losange
			pts = PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.75, 0), p + Vector2(0, r), p + Vector2(-r * 0.75, 0)])
		Cell.Obj.EMERALD:    # hexagone
			for k in 6:
				pts.append(p + Vector2(cos(TAU * k / 6.0), sin(TAU * k / 6.0)) * r)
		Cell.Obj.AMETHYST:   # éclat haut et fin
			pts = PackedVector2Array([p + Vector2(0, -r * 1.2), p + Vector2(r * 0.5, -r * 0.2), p + Vector2(r * 0.35, r),
				p + Vector2(-r * 0.35, r), p + Vector2(-r * 0.5, -r * 0.2)])
		Cell.Obj.RUBY:       # octogone taillé
			for k in 8:
				pts.append(p + Vector2(cos(TAU * k / 8.0 + PI / 8), sin(TAU * k / 8.0 + PI / 8)) * r * 0.9)
		_:                   # cristal solaire : étoile
			for k in 10:
				var rr := r * (1.15 if k % 2 == 0 else 0.5)
				pts.append(p + Vector2(cos(TAU * k / 10.0 - PI / 2), sin(TAU * k / 10.0 - PI / 2)) * rr)
	draw_circle(p, r * 1.25, Color(col, 0.18))   # halo
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, col.lightened(0.6), 2)


func _draw_support(top_left: Vector2) -> void:
	var wood := Color(0.82, 0.55, 0.25)
	var dark := Color(0.45, 0.28, 0.1)
	draw_rect(Rect2(top_left + Vector2(6, 6), Vector2(S - 12, 12)), wood)             # traverse
	draw_rect(Rect2(top_left + Vector2(8, 6), Vector2(10, S - 8)), wood)              # montants
	draw_rect(Rect2(top_left + Vector2(S - 18, 6), Vector2(10, S - 8)), wood)
	draw_rect(Rect2(top_left + Vector2(6, 6), Vector2(S - 12, 12)), dark, false, 2)
	for px in [13.0, S - 13.0]:
		draw_circle(top_left + Vector2(px, 12), 3, Color(0.7, 0.7, 0.75))           # rivets métal


func _draw_charge(p: Vector2, timer: int) -> void:
	var blink := timer < GameConfig.TICK_RATE and (Time.get_ticks_msec() % 200) < 100
	for dx in [-9.0, 0.0, 9.0]:
		draw_rect(Rect2(p + Vector2(dx - 4, -14), Vector2(8, 28)), Color(0.85, 0.12, 0.1) if not blink else Color(1, 0.9, 0.3))
	draw_line(p + Vector2(0, -14), p + Vector2(6, -24), Color(0.3, 0.3, 0.3), 2)
	draw_circle(p + Vector2(6, -25), 4, Color(1, 0.8, 0.2))
	var secs := ceili(timer / float(GameConfig.TICK_RATE))
	draw_string(ThemeDB.fallback_font, p + Vector2(-6, 34), str(secs), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)


func _draw_item(p: Vector2, o: int) -> void:
	var col := Color(0.85, 0.6, 0.25) if o == Cell.Obj.SUPPORT_ITEM else Color(0.85, 0.2, 0.15)
	var r := Rect2(p - Vector2(22, 20), Vector2(44, 40))
	draw_rect(r, col.darkened(0.3))
	draw_rect(r, col.lightened(0.3), false, 3)
	if o == Cell.Obj.SUPPORT_ITEM:
		draw_rect(Rect2(p + Vector2(-12, -10), Vector2(24, 5)), Color(1, 0.85, 0.6))
		draw_rect(Rect2(p + Vector2(-11, -10), Vector2(5, 20)), Color(1, 0.85, 0.6))
		draw_rect(Rect2(p + Vector2(6, -10), Vector2(5, 20)), Color(1, 0.85, 0.6))
	else:
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -12), p + Vector2(12, 10), p + Vector2(-12, 10)]), Color(1, 0.85, 0.1))
		draw_string(ThemeDB.fallback_font, p + Vector2(-3, 8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.BLACK)


func _draw_creature(cr: Creature, p: Vector2) -> void:
	var wobble := sin(Time.get_ticks_msec() * 0.012) * 3.0
	if cr.kind == Cell.Creature.BEETLE:
		var body := Color(0.55, 0.15, 0.6)
		for k in 3:
			var lx := -12.0 + k * 12.0
			draw_line(p + Vector2(lx, 4), p + Vector2(lx - 6, 18 + wobble * (1 if k % 2 == 0 else -1)), Color(0.3, 0.05, 0.3), 3)
			draw_line(p + Vector2(lx, 4), p + Vector2(lx + 6, 18 - wobble * (1 if k % 2 == 0 else -1)), Color(0.3, 0.05, 0.3), 3)
		draw_circle(p + Vector2(0, 2), S * 0.3, body)
		draw_line(p + Vector2(0, -16), p + Vector2(0, 20), body.darkened(0.4), 2)
		var face := Vector2(Cell.DIR_VECTORS[cr.dir])
		draw_circle(p + face * 16 + Vector2(-5, -4), 4, Color(1, 0.9, 0.2))
		draw_circle(p + face * 16 + Vector2(5, -4), 4, Color(1, 0.9, 0.2))
	else:
		var col := Color(0.3, 0.9, 1.0)
		var flap := absf(sin(Time.get_ticks_msec() * 0.015))
		for sx in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([p, p + Vector2(sx * 26 * (0.4 + 0.6 * flap), -20), p + Vector2(sx * 20 * (0.4 + 0.6 * flap), 14)]),
				Color(col, 0.85))
		draw_circle(p, S * 0.4, Color(col, 0.15))
		draw_line(p + Vector2(0, -12), p + Vector2(0, 12), Color(0.1, 0.2, 0.4), 5)


func _draw_miner(m: Miner, p: Vector2) -> void:
	var col: Color = GameConfig.PLAYER_COLORS[m.slot % GameConfig.PLAYER_COLORS.size()]
	if m.invulnerable > 0 and (Time.get_ticks_msec() % 200) < 100:
		col.a = 0.35
	draw_circle(p + Vector2(0, 6), S * 0.3, col.darkened(0.3))                  # corps
	draw_circle(p + Vector2(0, -8), S * 0.22, Color(1.0, 0.82, 0.65, col.a))    # tête
	draw_arc(p + Vector2(0, -10), S * 0.24, PI, TAU, 16, col, 9.0)            # casque
	var face := Vector2(Cell.DIR_VECTORS[m.facing]) if m.facing != Cell.Dir.NONE else Vector2.RIGHT
	draw_circle(p + Vector2(0, -20) + face * 6, 5.0, Color(1, 1, 0.7, col.a))  # lampe
	draw_line(p + Vector2(0, -16), p + Vector2(0, -16) + face * 34, Color(1, 1, 0.6, 0.25), 10)
	var label := "P%d" % (m.slot + 1)
	draw_string(ThemeDB.fallback_font, p + Vector2(-14, -S * 0.55), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)


func _draw_flashes(t: float) -> void:
	var keep: Array[Dictionary] = []
	for f in _flashes:
		var age := (t - float(f.start)) / GameConfig.TICK_RATE   # secondes
		var life := 1.0 if f.kind == "death" else (0.6 if f.kind == "explosion" else 0.4)
		if age > life:
			continue
		keep.append(f)
		var p := _center(f.cell)
		var k := clampf(age / life, 0.0, 1.0)
		match f.kind:
			"dig":
				for n in 5:
					var a := TAU * n / 5.0
					draw_circle(p + Vector2(cos(a), sin(a)) * (10 + 24 * k), 5 * (1 - k), Color(COL_DIRT, 1 - k))
			"collect", "secure":
				var col: Color = CRYSTAL_COLORS.get(f.obj, Color(0.4, 1, 0.5))
				draw_arc(p, 10 + 30 * k, 0, TAU, 24, Color(col, 1 - k), 4)
			"respawn":
				draw_arc(p, 40 - 30 * k, 0, TAU, 24, Color(1, 1, 1, 1 - k), 4)
			"explosion":
				var rr := (float(f.radius) + 0.5) * S
				draw_rect(Rect2(p - Vector2(rr, rr), Vector2(rr, rr) * 2), Color(1, 0.6, 0.1, 0.6 * (1 - k)))
				draw_circle(p, rr * (0.5 + k), Color(1, 0.95, 0.5, 0.8 * (1 - k)))
			"crystal_spawn", "pickup":
				draw_arc(p, 8 + 28 * k, 0, TAU, 24, Color(1, 1, 0.7, 1 - k), 3)
			"creature_death", "support_destroyed":
				for n in 6:
					var a := TAU * n / 6.0
					draw_circle(p + Vector2(cos(a), sin(a)) * (8 + 26 * k), 5 * (1 - k), Color(0.8, 0.5, 1.0, 1 - k))
			"support_placed", "support_removed":
				draw_rect(Rect2(p - Vector2(S, S) * 0.5, Vector2(S, S)), Color(1, 0.8, 0.4, 0.8 * (1 - k)), false, 4)
			"death":
				draw_line(p + Vector2(-16, -16), p + Vector2(16, 16), Color(1, 0.2, 0.2, 1 - k), 6)
				draw_line(p + Vector2(16, -16), p + Vector2(-16, 16), Color(1, 0.2, 0.2, 1 - k), 6)
	_flashes = keep
