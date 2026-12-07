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

## Effets de la phase 8 : couleur et durée (secondes).
const FX_COLORS := {"shield": Color(0.5, 0.85, 1.0), "magnet": Color(1.0, 0.4, 0.4), "teleport": Color(0.8, 0.5, 1.0),
	"exit_open": Color(0.5, 1.0, 0.7)}
const LONG_FX := {"death": 1.0, "eliminated": 1.0, "exit_open": 1.0, "explosion": 0.6, "drill": 0.6, "magnet": 0.6,
	"teleport": 0.6, "shield": 0.6, "magic_pass": 0.6, "magic_wall_on": 0.8, "magic_wall_off": 0.9}

var session: GameSession
var local_id := 1
var art: ArtSet = null       ## direction artistique (phase 6) ; null : rendu provisoire en formes simples
var golems := false          ## grotte avec du magma : les scarabées prennent l'apparence du golem de lave
var looks := {}              ## id du mineur -> chapeau (Looks), phase 8
var shake := 0.0             ## secousse de la Survie : amplitude en pixels, lue par la caméra (GameScreen)
var _motions := {}          ## index de case d'arrivée -> {from: Vector2i, start: int, ticks: int}
var _flashes: Array[Dictionary] = []   ## effets temporaires : {cell, kind, start}
var _end_ms := -1           ## heure de fin du niveau (dernier pas du mineur dans la sortie, voir _step_progress)


func setup(p_session: GameSession, p_local_id: int) -> void:
	session = p_session
	local_id = p_local_id
	golems = session.sim.world.terrain.has(Cell.Terrain.MAGMA)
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
					"pickup", "support_placed", "support_removed", "support_destroyed", "land", "magma_grow", \
					"shield", "magnet", "teleport", "eliminated":
				_flashes.append({"cell": e.cell, "kind": e.type, "start": session.sim.tick, "obj": e.get("obj", 0),
					"radius": e.get("radius", 1)})
				if e.type == "teleport":
					_flashes.append({"cell": e.from, "kind": "teleport", "start": session.sim.tick, "obj": 0, "radius": 1})
			"magic_pass":
				_flashes.append({"cell": e.cell, "kind": "magic_pass", "start": session.sim.tick, "obj": e.turned,
					"radius": 1, "destroyed": e.destroyed})
			"magic_wall_on", "magic_wall_off":
				for c: Vector2i in e.cells:
					_flashes.append({"cell": c, "kind": e.type, "start": session.sim.tick, "obj": 0, "radius": 1})
			"drill", "quake":
				for c: Vector2i in e.cells:
					_flashes.append({"cell": c, "kind": "drill", "start": session.sim.tick, "obj": 0, "radius": 1})
				if e.type == "quake":
					shake = 14.0
			"exit_open":
				for i in w.terrain.size():
					if w.terrain[i] == Cell.Terrain.EXIT:
						_flashes.append({"cell": w.cell_of(i), "kind": "exit_open", "start": session.sim.tick, "obj": 0,
							"radius": 1})


func _process(delta: float) -> void:
	shake = maxf(0.0, shake - delta * 30.0)
	queue_redraw()


## Position affichée (en pixels, centre de case) d'un mineur, interpolée.
func miner_pos(m: Miner) -> Vector2:
	return _center(m.from_cell).lerp(_center(m.cell), _step_progress(m))


## Avancement (0..1) du pas en cours d'un mineur. L'affichage montre le tick t entre (tick - 1) et tick : un pas
## commencé au tick move_tick s'affiche donc à partir de t = move_tick - 1, sans quoi le mineur marque une pause
## d'un tick à chaque case. Le niveau se termine dès que le mineur s'engage dans la sortie : l'affichage est alors
## figé, et ce dernier pas est fini en temps réel (le mineur entre dans la porte en s'effaçant).
func _step_progress(m: Miner) -> float:
	var sim := session.sim
	var k := clampf((session.display_tick() - m.move_tick + 1.0) / float(sim.move_ticks), 0.0, 1.0)
	if sim.finished and _in_exit(m):
		if _end_ms < 0:
			_end_ms = Time.get_ticks_msec()
		k = minf(1.0, k + (Time.get_ticks_msec() - _end_ms) / 1000.0 / (sim.move_ticks * GameConfig.TICK_DT))
	return k


func _in_exit(m: Miner) -> bool:
	return session.sim.exit_open and session.sim.world.terrain_at(m.cell) == Cell.Terrain.EXIT


## Opacité d'un mineur (0 = caché) : celui qui entre dans la sortie ouverte s'efface pendant son dernier pas, puis
## disparaît.
func miner_alpha(m: Miner) -> float:
	if not m.alive:
		return 0.0
	return 1.0 - _step_progress(m) if _in_exit(m) else 1.0


func _center(c: Vector2i) -> Vector2:
	return Vector2(c) * S + Vector2(S, S) * 0.5


func _draw() -> void:
	if session == null or session.sim == null:
		return
	var sim := session.sim
	var w := sim.world
	var t := session.display_tick()
	var rect := _visible_cells(w)
	if art != null:
		_draw_art(sim, rect, t)
		return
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
			var p := _object_pos(w, i, t)
			if o == Cell.Obj.ROCK:
				_draw_rock(p)
			elif o == Cell.Obj.GADGET_ITEM or Cell.fixed_gadget(o) != Cell.Gadget.NONE:
				GadgetArt.crate(self, p, S, Cell.fixed_gadget(o))
			elif Cell.is_item(o):
				_draw_item(p, o)
			else:
				_draw_crystal(p, o)
	# Créatures
	for cr in sim.creatures:
		var k := clampf((t - cr.move_tick + 1.0) / float(CreatureSystem.move_ticks(sim, cr.kind)), 0.0, 1.0)
		_draw_creature(cr, _center(cr.from_cell).lerp(_center(cr.cell), k))
	# Mineurs
	for m in sim.miners:
		if miner_alpha(m) > 0.0:
			_draw_miner(m, miner_pos(m))
	_draw_flashes(t)


## Position affichée d'un objet (interpolée s'il glisse ; tremble s'il va tomber).
func _object_pos(w: GridWorld, i: int, t: float) -> Vector2:
	@warning_ignore("integer_division")
	var p := _center(Vector2i(i % w.width, i / w.width))
	var motion: Dictionary = _motions.get(i, {})
	if not motion.is_empty():
		var k := clampf((t - motion.start + 1.0) / motion.ticks, 0.0, 1.0)
		if k >= 1.0 and t > motion.start + motion.ticks:
			_motions.erase(i)
		p = _center(motion.from).lerp(p, k)
	var st := w.state[i]
	if st == Cell.State.PENDING_FALL or st == Cell.State.PENDING_ROLL_LEFT or st == Cell.State.PENDING_ROLL_RIGHT:
		p.x += sin(Time.get_ticks_msec() * 0.06) * 3.0   # tremble : danger imminent
	return p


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
		Cell.Terrain.WALL, Cell.Terrain.CRACKED_WALL, Cell.Terrain.MAGIC_WALL:
			draw_rect(r, COL_WALL)
			for row in 2:
				var y := r.position.y + row * S * 0.5
				draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), COL_WALL_LINE, 2)
				var off := S * 0.25 if row == 0 else S * 0.75
				draw_line(Vector2(r.position.x + off, y), Vector2(r.position.x + off, y + S * 0.5), COL_WALL_LINE, 2)
			if ter == Cell.Terrain.MAGIC_WALL:
				GadgetArt.magic_wall(self, null, r, c, _magic_frame(c))
			if ter == Cell.Terrain.CRACKED_WALL:
				var p := r.position
				draw_polyline(PackedVector2Array([p + Vector2(10, 6), p + Vector2(26, 26), p + Vector2(20, 38),
					p + Vector2(40, 52), p + Vector2(54, 60)]), COL_CRACK, 3)
		Cell.Terrain.MAGMA:
			draw_rect(r, Color(0.55, 0.08, 0.02))
			var hm := (c.x * 83492791) ^ (c.y * 2971215073)
			for k in 3:
				var px := float((hm >> (k * 6)) & 31) / 31.0
				var py := float((hm >> (k * 6 + 3)) & 31) / 31.0
				draw_circle(r.position + Vector2(10 + px * (S - 20), 10 + py * (S - 20)), 9.0 - k * 2.0,
					Color(1.0, 0.45 + 0.15 * k, 0.05))
			draw_rect(r.grow(-2), Color(1.0, 0.3, 0.0), false, 2)
		Cell.Terrain.EXIT:
			GadgetArt.exit_door(self, r, session.sim.exit_open)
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
	if cr.kind == Cell.Creature.MOLE:
		GadgetArt.mole(self, p, S, cr.dir)
		return
	if cr.kind == Cell.Creature.HUNTER:
		draw_circle(p, S * 0.36, Color(0.25, 0.35, 0.6))
		draw_circle(p, S * 0.3, Color(0.4, 0.55, 0.85))
		var f := Vector2(Cell.DIR_VECTORS[cr.dir])
		draw_circle(p + f * 10 + Vector2(-6, -4), 5, Color(1, 0.2, 0.15))
		draw_circle(p + f * 10 + Vector2(6, -4), 5, Color(1, 0.2, 0.15))
		return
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
	col.a *= miner_alpha(m)
	draw_circle(p + Vector2(0, 6), S * 0.3, col.darkened(0.3))                  # corps
	draw_circle(p + Vector2(0, -8), S * 0.22, Color(1.0, 0.82, 0.65, col.a))    # tête
	draw_arc(p + Vector2(0, -10), S * 0.24, PI, TAU, 16, col, 9.0)            # casque
	var face := Vector2(Cell.DIR_VECTORS[m.facing]) if m.facing != Cell.Dir.NONE else Vector2.RIGHT
	draw_circle(p + Vector2(0, -20) + face * 6, 5.0, Color(1, 1, 0.7, col.a))  # lampe
	draw_line(p + Vector2(0, -16), p + Vector2(0, -16) + face * 34, Color(1, 1, 0.6, 0.25), 10)
	var label := "P%d" % (m.slot + 1)
	draw_string(ThemeDB.fallback_font, p + Vector2(-14, -S * 0.55), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
	_draw_extras(m, p)


## Phase 8 : chapeau et bulle du Bouclier, communs aux deux rendus.
func _draw_extras(m: Miner, p: Vector2, hat_lift := 0.0) -> void:
	var look := _hat(m)
	if look > 0:
		Looks.draw(self, look, p + Vector2(0, -S * 0.6 - hat_lift), S, m.facing)
	if m.shield > 0:
		var blink := m.shield > GameConfig.TICK_RATE or (Time.get_ticks_msec() % 200) < 120
		if blink:
			var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.01)
			draw_circle(p, S * 0.62, Color(0.4, 0.8, 1.0, 0.15 + 0.08 * pulse))
			draw_arc(p, S * 0.62, 0, TAU, 40, Color(0.6, 0.9, 1.0, 0.8), 4)


func _draw_flashes(t: float) -> void:
	var keep: Array[Dictionary] = []
	for f in _flashes:
		var age := (t - float(f.start)) / GameConfig.TICK_RATE   # secondes
		var life: float = LONG_FX.get(f.kind, 0.4)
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
			"drill":
				for n in 6:
					var a := TAU * n / 6.0 + float(f.cell.x)
					draw_circle(p + Vector2(cos(a), sin(a)) * (6 + 30 * k), 7 * (1 - k) + 1, Color(0.75, 0.62, 0.5, 0.8 * (1 - k)))
			"shield", "magnet", "teleport", "exit_open":
				var col: Color = FX_COLORS[f.kind]
				var rad := S * (2.0 if f.kind == "magnet" else 1.0)
				draw_arc(p, rad * (1.0 - k) if f.kind == "magnet" else rad * k, 0, TAU, 32, Color(col, 1 - k), 6)
				draw_circle(p, S * 0.4 * (1 - k), Color(col, 0.4 * (1 - k)))
			"eliminated":
				draw_arc(p, 20 + 40 * k, 0, TAU, 24, Color(1, 0.3, 0.3, 1 - k), 5)
			"magic_pass", "magic_wall_on", "magic_wall_off":
				_draw_magic_fx(f, p, k)
			"death":
				draw_line(p + Vector2(-16, -16), p + Vector2(16, 16), Color(1, 0.2, 0.2, 1 - k), 6)
				draw_line(p + Vector2(16, -16), p + Vector2(-16, 16), Color(1, 0.2, 0.2, 1 - k), 6)
	_flashes = keep


# --- Direction artistique (phase 6) ---------------------------------------------------------------

## Graine fixe par case : varie les tuiles et décale les animations d'une case à l'autre.
static func _cell_hash(c: Vector2i) -> int:
	return absi((c.x * 73856093) ^ (c.y * 19349663))


func _sprite(tex: Texture2D, frame: Rect2, center: Vector2, size: float, tint := Color.WHITE) -> void:
	draw_texture_rect_region(tex, Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size)), frame, tint)


## Fond des cases vides : la grande texture de 16 x 16 cases, prise à la position de la case dans la grotte.
func _draw_cave_bg(c: Vector2i, r: Rect2) -> void:
	var cs := art.cave_bg_16.get_width() / 16.0
	draw_texture_rect_region(art.cave_bg_16, r, Rect2(posmod(c.x, 16) * cs, posmod(c.y, 16) * cs, cs, cs))


func _draw_art(sim: GameSimulation, rect: Rect2i, t: float) -> void:
	var w := sim.world
	var now := Time.get_ticks_msec() / 1000.0
	# Terrain : fond de grotte partout, puis la tuile de la case.
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			var r := Rect2(Vector2(c) * S, Vector2(S, S))
			var h := _cell_hash(c)
			var ter := w.terrain[y * w.width + x]
			match ter:
				Cell.Terrain.WALL:
					draw_texture_rect_region(art.wall_16, r, ArtSet.region16(art.wall_16, c, ArtSet.WALL_CELLS))
				Cell.Terrain.CRACKED_WALL:
					GadgetArt.cracked_wall(self, art, r, c)
				Cell.Terrain.MAGMA:
					draw_texture_rect_region(art.magma, r, ArtSet.region(int(now * 8.0 + h) % 16))
				Cell.Terrain.MAGIC_WALL:
					GadgetArt.magic_wall(self, art, r, c, _magic_frame(c))
				_:
					_draw_cave_bg(c, r)
					if ter == Cell.Terrain.DIRT:
						_sprite(art.dirt, ArtSet.region(h % 2), _center(c), S * 1.12)
					elif ter == Cell.Terrain.EXTRACTION:
						_sprite(art.extraction, ArtSet.region(int(now * 5.0) % 4), _center(c), S * 1.04)
					elif ter == Cell.Terrain.EXIT:
						GadgetArt.exit_door(self, r, sim.exit_open, art)
	# Terre qui s'effrite (sous le mineur qui creuse)
	for f in _flashes:
		var age := (t - float(f.start)) / GameConfig.TICK_RATE
		if f.kind == "dig" and age <= 0.25:
			_sprite(art.dirt, ArtSet.region(2 + mini(1, int(age / 0.25 * 2.0))), _center(f.cell), S * 1.12)
	# Supports
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if w.structure[y * w.width + x] == Cell.Struct.SUPPORT:
				_sprite(art.support, ArtSet.region(0), _center(Vector2i(x, y)), S * 1.05)
	# Charges de dynamite : la mèche s'anime, plus vite à la fin.
	for ch in sim.charges:
		var speed := 16.0 if ch.timer < GameConfig.TICK_RATE else 8.0
		_sprite(art.dynamite, ArtSet.region(int(now * speed) % 4), _center(ch.cell), S)
		var secs := ceili(ch.timer / float(GameConfig.TICK_RATE))
		draw_string(ThemeDB.fallback_font, _center(ch.cell) + Vector2(-6, 36), str(secs), HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
			Color.WHITE)
	# Objets
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var i := y * w.width + x
			var o := w.obj[i]
			if o == Cell.Obj.NONE:
				continue
			var p := _object_pos(w, i, t)
			var h := _cell_hash(Vector2i(x, y))
			match o:
				Cell.Obj.ROCK:
					# Le rocher roule pendant qu'il se déplace (la vignette suit la distance parcourue).
					var rolled := int(roundf((p.x + p.y) / S * 4.0)) & 3
					_sprite(art.rock, ArtSet.region(rolled), p, S * 1.0)
				Cell.Obj.SUPPORT_ITEM:
					_sprite(art.crate_support, ArtSet.region(0), p, S * 1.05)
				Cell.Obj.DYNAMITE_ITEM:
					_sprite(art.crate_dynamite, ArtSet.region(0), p, S * 1.05)
				Cell.Obj.GADGET_ITEM, Cell.Obj.SHIELD_ITEM, Cell.Obj.DRILL_ITEM, Cell.Obj.MAGNET_ITEM, Cell.Obj.TELEPORT_ITEM:
					GadgetArt.crate(self, p, S * 1.05, Cell.fixed_gadget(o))
				_:
					var tex: Texture2D = art.crystals.get(o)
					if tex != null:
						_sprite(tex, ArtSet.region(int(now * 5.0 + h) % 4), p, S * 0.92)
	# Créatures
	for cr in sim.creatures:
		var k := clampf((t - cr.move_tick + 1.0) / float(CreatureSystem.move_ticks(sim, cr.kind)), 0.0, 1.0)
		var p := _center(cr.from_cell).lerp(_center(cr.cell), k)
		if cr.kind == Cell.Creature.MOLE:
			GadgetArt.mole(self, p, S, cr.dir)
			continue
		if cr.kind == Cell.Creature.HUNTER:
			# Chasseur : le golem, teinté de bleu froid (le golem de lave reste le scarabée des grottes à magma).
			_sprite(art.golem, ArtSet.region(int(now * 6.0) % 4, ArtSet.dir_row(cr.dir)), p, S * 1.2, Color(0.55, 0.75, 1.25))
			continue
		var tex := art.beetle if cr.kind == Cell.Creature.BEETLE else art.butterfly
		var size := S * 1.05
		if cr.kind == Cell.Creature.BEETLE and golems:
			tex = art.golem
			size = S * 1.25
		_sprite(tex, ArtSet.region(int(now * 8.0) % 4, ArtSet.dir_row(cr.dir)), p, size)
	# Mineurs
	for m in sim.miners:
		if miner_alpha(m) > 0.0:
			_draw_art_miner(m, miner_pos(m), t)
	_draw_art_flashes(t)


func _draw_art_miner(m: Miner, p: Vector2, t: float) -> void:
	var tex := MinerSkins.miner_texture(m.slot, m.id)
	var walking := t - m.move_tick + 1.0 < float(session.sim.move_ticks) + 1.0
	var frame := int(t / 2.0) % 4 if walking else 0
	var col := Color.WHITE
	if m.invulnerable > 0 and (Time.get_ticks_msec() % 200) < 100:
		col.a = 0.4
	var fade := miner_alpha(m)
	col.a *= fade
	if fade < 1.0:
		frame = int(Time.get_ticks_msec() / 1000.0 * GameConfig.TICK_RATE / 2.0) % 4   # affichage figé : marche en temps réel
	var face := m.facing if m.facing != Cell.Dir.NONE else Cell.Dir.DOWN
	MinerSkins.draw(self, tex, frame, ArtSet.dir_row(face), p + Vector2(0, -S * 0.08), S * (0.7 + 0.5 * fade), col)
	if fade < 1.0:
		return   # entre dans la sortie : ni chapeau ni étiquette
	var lift := MinerSkins.hat_lift(S * 1.2)
	_draw_extras(m, p, lift)
	if session.sim.miners.size() > 1:
		_player_tag(m, p + Vector2(0, -S * (1.02 if _hat(m) > 0 else 0.78) - lift))


## Chapeau (Looks) du mineur, s'il va sur sa tenue.
func _hat(m: Miner) -> int:
	var look := int(looks.get(m.id, 0))
	return look if MinerSkins.allows_hats(int(MinerSkins.by_miner.get(m.id, 0))) else 0


## Étiquette « P2 » à la couleur du joueur, avec une pointe vers le mineur (maquette).
func _player_tag(m: Miner, c: Vector2) -> void:
	var pc: Color = GameConfig.PLAYER_COLORS[m.slot % GameConfig.PLAYER_COLORS.size()]
	var r := Rect2(c - Vector2(24, 15), Vector2(48, 28))
	var sb := StyleBoxFlat.new()
	sb.bg_color = pc.darkened(0.55)
	sb.border_color = pc.lightened(0.2)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(9)
	draw_style_box(sb, r)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 13), c + Vector2(7, 13), c + Vector2(0, 21)]), pc.lightened(0.2))
	var font := UiKit.bold()
	var txt := "P%d" % (m.slot + 1)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(font, c + Vector2(-w * 0.5, 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)


## Effets : les animations des planches quand il y en a une, sinon les effets simples du rendu provisoire.
func _draw_art_flashes(t: float) -> void:
	var rest: Array[Dictionary] = []
	for f in _flashes:
		var age := (t - float(f.start)) / GameConfig.TICK_RATE
		var p := _center(f.cell)
		match f.kind:
			"explosion":
				var life := 0.8
				if age <= life:
					var size := (float(f.radius) * 2.0 + 1.6) * S
					_sprite(art.explosion, ArtSet.region(mini(7, int(age / life * 8.0))), p, size)
			"dig":
				pass   # dessiné sous les mineurs (_draw_art)
			"collect", "secure", "pickup":
				# gerbe d'étincelles à la couleur du cristal
				var life := 0.5
				if age <= life:
					var k := age / life
					var col: Color = CRYSTAL_COLORS.get(f.obj, Color(1, 0.95, 0.6))
					for n in 8:
						var a := TAU * n / 8.0 + 0.3
						var q := p + Vector2(cos(a), sin(a)) * (8.0 + 40.0 * k)
						_star(q, 9.0 * (1.0 - k) + 2.0, Color(col.lightened(0.4), 1.0 - k))
					draw_circle(p, 22.0 * (1.0 - k), Color(1, 1, 1, 0.5 * (1.0 - k)))
					if f.kind == "secure":
						draw_arc(p, 14 + 40 * k, 0, TAU, 32, Color(0.55, 1.0, 0.45, 1.0 - k), 5)
			"land":
				# poussière quand un rocher touche le sol
				var life := 0.45
				if age <= life and f.obj == Cell.Obj.ROCK:
					var k := age / life
					for n in 5:
						var dx := (n - 2) * 13.0 * (0.5 + k)
						draw_circle(p + Vector2(dx, S * 0.38 - 10.0 * k - absf(n - 2) * 3.0), 10.0 * (1.0 - k) + 3.0,
							Color(0.75, 0.62, 0.5, 0.65 * (1.0 - k)))
			"magma_grow":
				var life := 0.6
				if age <= life:
					var k := age / life
					for n in 4:
						var a := -PI * 0.5 + (n - 1.5) * 0.5
						draw_circle(p + Vector2(cos(a), sin(a)) * 30.0 * k, 5.0 * (1.0 - k) + 1.0, Color(1.0, 0.6, 0.15, 1.0 - k))
			"creature_death":
				var life := 0.6
				if age <= life:
					var k := age / life
					for n in 8:
						var a := TAU * n / 8.0
						_star(p + Vector2(cos(a), sin(a)) * (10.0 + 46.0 * k), 10.0 * (1.0 - k) + 2.0, Color(1.0, 0.8, 1.0, 1.0 - k))
			"magic_pass", "magic_wall_on", "magic_wall_off":
				var life: float = LONG_FX[f.kind]
				if age <= life:
					_draw_magic_fx(f, p, age / life)
			"support_destroyed":
				var life := 0.45
				if age <= life:
					_sprite(art.support, ArtSet.region(1 + mini(2, int(age / life * 3.0))), p, S * 1.05)
			_:
				rest.append(f)
	var done: Array[Dictionary] = []
	for f in _flashes:
		if not rest.has(f) and (t - float(f.start)) / GameConfig.TICK_RATE <= 0.8:
			done.append(f)
	_flashes = rest
	_draw_flashes(t)
	_flashes.append_array(done)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 8:
		var rr := r if k % 2 == 0 else r * 0.38
		var a := TAU * k / 8.0 - PI * 0.5
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)


## Vignette d'étincelles d'une case de mur magique à l'instant affiché (GadgetArt.magic_frame).
func _magic_frame(c: Vector2i) -> int:
	var sim := session.sim
	return GadgetArt.magic_frame(c, Time.get_ticks_msec() / 1000.0,
		MagicWallSystem.active_seconds(sim, session.display_tick()), sim.magic_wall_ticks / float(GameConfig.TICK_RATE))


## Effets du mur magique (k : avancement de 0 à 1). Passage : gerbe d'étincelles à la couleur de ce qui sort
## (grise si l'objet est détruit) ; activation : onde cyan ; extinction : la lueur retombe en poussière.
func _draw_magic_fx(f: Dictionary, p: Vector2, k: float) -> void:
	match f.kind:
		"magic_pass":
			var col := Color(0.7, 0.7, 0.75) if f.get("destroyed", false) \
				else CRYSTAL_COLORS.get(f.obj, Color(0.85, 0.85, 0.9)) as Color
			for n in 7:
				var a := PI * 0.15 + PI * 0.7 * n / 6.0   # vers le bas : l'objet sort sous le mur
				_star(p + Vector2(cos(a), sin(a)) * (10.0 + 40.0 * k), 9.0 * (1.0 - k) + 2.0, Color(col.lightened(0.3), 1.0 - k))
			draw_circle(p, S * 0.45 * (1.0 - k), Color(0.7, 0.9, 1.0, 0.45 * (1.0 - k)))
		"magic_wall_on":
			draw_arc(p, S * (0.2 + 0.7 * k), 0, TAU, 32, Color(0.6, 0.95, 1.0, 1.0 - k), 6)
		"magic_wall_off":
			draw_rect(Rect2(p - Vector2(S, S) * 0.5, Vector2(S, S)), Color(0.6, 0.4, 1.0, 0.6 * (1.0 - k)))
			for n in 5:
				var dx := (n - 2) * 12.0
				draw_circle(p + Vector2(dx, S * 0.2 + 20.0 * k), 6.0 * (1.0 - k) + 1.0, Color(0.75, 0.7, 0.85, 0.7 * (1.0 - k)))
