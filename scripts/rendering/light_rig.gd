class_name LightRig
extends Node2D
## Éclairage 2D de la direction artistique (phase 6) : la grotte est sombre (CanvasModulate),
## les lampes des casques l'éclairent, cristaux, magma et extractions luisent.
## Les lumières des cases sont prises dans une réserve et ne suivent que la zone visible.

const S := GameConfig.CELL_PIXELS
const AMBIENT := Color(0.62, 0.58, 0.66)
const MAX_CELL_LIGHTS := 48
const GLOW := {
	Cell.Obj.SAPPHIRE: Color(0.3, 0.6, 1.0), Cell.Obj.EMERALD: Color(0.3, 1.0, 0.45),
	Cell.Obj.AMETHYST: Color(0.75, 0.4, 1.0), Cell.Obj.RUBY: Color(1.0, 0.3, 0.35),
	Cell.Obj.SUN_CRYSTAL: Color(1.0, 0.85, 0.3),
}

var renderer: WorldRenderer
var _modulate: CanvasModulate
var _lamps: Array[PointLight2D] = []       ## une par mineur : halo autour du mineur
var _beams: Array[PointLight2D] = []       ## une par mineur : faisceau devant le casque
var _pool: Array[PointLight2D] = []
var _texture: Texture2D


func setup(p_renderer: WorldRenderer) -> void:
	renderer = p_renderer
	if _modulate == null:
		_modulate = CanvasModulate.new()
		_modulate.color = AMBIENT
		add_child(_modulate)
		_texture = _radial_texture()
	for l in _lamps + _beams:
		l.queue_free()
	_lamps.clear()
	_beams.clear()
	for m in renderer.session.sim.miners:
		_lamps.append(_light(Color(1.0, 0.92, 0.75), 1.25, 4.5))
		_beams.append(_light(Color(1.0, 0.95, 0.7), 0.7, 2.6))


func _light(col: Color, energy: float, radius_cells: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _texture
	l.color = col
	l.energy = energy
	l.texture_scale = radius_cells * 2.0 * S / float(_texture.get_width())
	add_child(l)
	return l


static func _radial_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.55))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	return tex


func _process(_delta: float) -> void:
	if renderer == null or renderer.session == null or renderer.session.sim == null:
		return
	var sim := renderer.session.sim
	var now := Time.get_ticks_msec() / 1000.0
	for i in mini(_lamps.size(), sim.miners.size()):
		var m := sim.miners[i]
		var p := renderer.miner_pos(m)
		_lamps[i].visible = renderer.miner_alpha(m) > 0.0
		_beams[i].visible = _lamps[i].visible
		_lamps[i].position = p
		_lamps[i].energy = 1.2 + 0.05 * sin(now * 7.0 + i)
		var face := Vector2(Cell.DIR_VECTORS[m.facing]) if m.facing != Cell.Dir.NONE else Vector2.DOWN
		_beams[i].position = p + face * S * 1.3
	# Lueurs des cases visibles, les plus proches du centre de l'écran d'abord.
	var w := sim.world
	var rect := renderer._visible_cells(w)
	var mid := Vector2(rect.get_center())
	var found: Array = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var i := y * w.width + x
			var col := Color(0, 0, 0, 0)
			var energy := 0.0
			var radius := 0.0
			if GLOW.has(w.obj[i]):
				col = GLOW[w.obj[i]]
				energy = 0.75
				radius = 1.3 if w.obj[i] != Cell.Obj.SUN_CRYSTAL else 1.7
			elif w.terrain[i] == Cell.Terrain.MAGMA:
				col = Color(1.0, 0.45, 0.12)
				energy = 0.9
				radius = 1.8
			elif w.terrain[i] == Cell.Terrain.CRACKED_WALL:
				# Mur cassable : faible lueur orange (lisibilité sur téléphone, phase 8).
				col = Color(1.0, 0.55, 0.15)
				energy = 0.45
				radius = 0.9
			elif w.terrain[i] == Cell.Terrain.MAGIC_WALL and sim.magic_wall_end > 0:
				# Mur magique actif : lueur violette pendant les scintillements (aucune en sommeil : il doit passer
				# pour un mur standard).
				if renderer._magic_frame(w.cell_of(i)) >= 0:
					col = Color(0.6, 0.5, 1.0)
					energy = 0.6
					radius = 1.4
			elif w.terrain[i] == Cell.Terrain.EXTRACTION:
				col = Color(0.35, 1.0, 0.4)
				energy = 0.8 + 0.2 * sin(now * 5.0)
				radius = 2.0
			if energy > 0.0:
				found.append([Vector2(x, y).distance_squared_to(mid), i, col, energy, radius])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var n := mini(found.size(), MAX_CELL_LIGHTS)
	while _pool.size() < n:
		_pool.append(_light(Color.WHITE, 1.0, 1.0))
	for k in _pool.size():
		var l := _pool[k]
		l.visible = k < n
		if k >= n:
			continue
		var f: Array = found[k]
		var i: int = f[1]
		@warning_ignore("integer_division")
		var c := Vector2i(i % w.width, i / w.width)
		l.position = renderer._object_pos(w, i, renderer.session.display_tick()) if w.obj[i] != Cell.Obj.NONE \
			else (Vector2(c) + Vector2(0.5, 0.5)) * S
		l.color = f[2]
		l.energy = f[3]
		l.texture_scale = float(f[4]) * 2.0 * S / float(_texture.get_width())
