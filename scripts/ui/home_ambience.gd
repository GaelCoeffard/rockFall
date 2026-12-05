class_name HomeAmbience
extends Control
## Ambiance animée du décor de la page d'accueil, posée par HomeBackdrop au-dessus du header et du footer :
## lanternes qui se balancent (découpées du header, qui est alors remplacé par une version sans lanternes)
## avec une lumière irrégulière qui déborde sur les parois, lueur dorée qui pulse au fond du tunnel,
## éclats sur les cristaux et quelques poussières lumineuses. Tout est dessiné à la main (aucun nœud
## par particule) : deux CanvasItem redessinés à chaque image, l'un normal (lanternes), l'autre additif.
## Les coordonnées sont celles des images de l'accueil (header_big 1060×1484, footer_home 2172×724), converties
## à l'affichage ; les tailles sont en « unités » de l'ancien header (1200 px de large), voir _unit().

const DIR := "res://assets/ui/home/"

## Lanternes : origine de la découpe dans le header, point d'accroche et centre de la flamme (dans la découpe).
const LANTERNS := [
	{"file": "lantern_big_left.png", "origin": Vector2(54, 70), "pivot": Vector2(61, 0), "flame": Vector2(63, 83)},
	{"file": "lantern_big_right.png", "origin": Vector2(886, 70), "pivot": Vector2(54, 0), "flame": Vector2(51, 84)},
]
const TUNNEL := Vector2(562, 380)
const UNIT_WIDTH := 1200.0   ## largeur de référence des tailles (ancien header)

## Cristaux du décor : [position dans l'image, teinte, true = footer].
const CRYSTALS := [
	[Vector2(304, 48), Color(0.4, 0.85, 1.0), false], [Vector2(518, 31), Color(1.0, 0.5, 1.0), false],
	[Vector2(214, 121), Color(1.0, 0.55, 0.95), false], [Vector2(607, 41), Color(0.45, 0.7, 1.0), false],
	[Vector2(97, 297), Color(0.45, 0.85, 1.0), false], [Vector2(131, 317), Color(0.45, 0.8, 1.0), false],
	[Vector2(207, 349), Color(1.0, 0.45, 0.45), false], [Vector2(262, 366), Color(0.5, 1.0, 0.5), false],
	[Vector2(959, 345), Color(0.9, 0.55, 1.0), false], [Vector2(987, 373), Color(0.9, 0.55, 1.0), false],
	[Vector2(766, 373), Color(0.85, 0.5, 1.0), false], [Vector2(411, 400), Color(0.4, 1.0, 0.9), false],
	[Vector2(725, 400), Color(0.5, 0.7, 1.0), false], [Vector2(69, 259), Color(1.0, 0.5, 1.0), false],
	# bas du grand header (sol de la mine, derrière le pseudo et le panneau)
	[Vector2(48, 840), Color(0.45, 0.8, 1.0), false], [Vector2(948, 945), Color(0.45, 0.8, 1.0), false],
	[Vector2(1012, 765), Color(1.0, 0.5, 1.0), false], [Vector2(915, 1205), Color(1.0, 0.5, 1.0), false],
	# footer : gros cristaux bleus (gauche) et rouges (droite), petits cristaux du fond
	[Vector2(120, 400), Color(0.45, 0.9, 1.0), true], [Vector2(300, 530), Color(0.45, 0.9, 1.0), true],
	[Vector2(30, 520), Color(0.45, 0.9, 1.0), true], [Vector2(70, 560), Color(0.45, 0.9, 1.0), true],
	[Vector2(2020, 380), Color(1.0, 0.45, 0.5), true], [Vector2(1840, 480), Color(1.0, 0.45, 0.5), true],
	[Vector2(2120, 560), Color(1.0, 0.45, 0.5), true], [Vector2(2000, 460), Color(1.0, 0.45, 0.5), true],
	[Vector2(280, 160), Color(0.45, 0.8, 1.0), true], [Vector2(670, 110), Color(1.0, 0.5, 1.0), true],
	[Vector2(1560, 190), Color(0.9, 0.5, 1.0), true], [Vector2(1460, 260), Color(0.9, 0.5, 1.0), true],
	[Vector2(1870, 200), Color(0.45, 0.8, 1.0), true], [Vector2(400, 230), Color(0.45, 0.8, 1.0), true],
]

const MOTES := 14   ## poussières lumineuses (peu nombreuses : les menus restent lisibles)

var backdrop: HomeBackdrop
var _lanterns: Array[Texture2D] = []
var _glow: Texture2D
var _noise := FastNoiseLite.new()
var _t := 0.0
var _glints: Array[Dictionary] = []   ## {crystal, age, life, size, spin}
var _next_glint := 0.6
var _next_footer_glint := 0.3
var light := 1.0   ## allumage des lanternes (animation d'arrivée) : 0 éteintes, 1 allumées
var _events: HomeEvents
var _motes: Array[Dictionary] = []    ## {p (image header), v, age, life, gold}
var _ground := _Pass.new()   ## scarabée, mineur : derrière le premier plan du footer
var _front := _Pass.new()    ## premier plan du footer (rochers, cristaux) redessiné par-dessus
var _front_tex: Texture2D
var _solid := _Pass.new()
var _add := _Pass.new()


func _init(p_backdrop: HomeBackdrop) -> void:
	backdrop = p_backdrop


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for l: Dictionary in LANTERNS:
		_lanterns.append(load(DIR + l.file))
	_glow = _make_glow()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.6
	_noise.seed = randi()
	_front_tex = load(DIR + "footer_home_front.png")
	for pass_ in [_ground, _front, _solid, _add]:
		pass_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pass_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(pass_)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add.material = mat
	_solid.paint = _draw_lanterns
	_ground.paint = func(ci: Control) -> void: _events.draw_ground(ci)
	_front.paint = _draw_front
	_front.material = backdrop.footer_layer.material   # même fondu que le footer
	_add.paint = _draw_lights
	for i in MOTES:
		_motes.append(_new_mote(true))
	_events = HomeEvents.new(self)


static func _make_glow() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.45))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	return tex


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_next_glint -= delta
	if _next_glint <= 0.0:
		_next_glint = randf_range(0.3, 0.9)
		var big := randf() < 0.12
		glint(_random_crystal(false), big)
	_next_footer_glint -= delta
	if _next_footer_glint <= 0.0:
		# le footer a ses propres éclats, sinon ses quelques cristaux scintillent trop rarement
		_next_footer_glint = randf_range(0.45, 1.1)
		glint(_random_crystal(true), randf() < 0.12)
	_events.update(delta)
	var keep: Array[Dictionary] = []
	for g in _glints:
		g.age += delta
		if g.age < g.life:
			keep.append(g)
	_glints = keep
	for i in _motes.size():
		var m: Dictionary = _motes[i]
		m.age += delta
		m.p += m.v * delta + Vector2(sin(_t * 0.9 + m.phase) * 6.0, 0.0) * delta
		if m.age >= m.life:
			_motes[i] = _new_mote(false)
	# premier plan calé sur le footer (le shader de fondu travaille en coordonnées locales)
	_front.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_front.position = backdrop.footer_layer.position
	_front.size = backdrop.footer_layer.size
	for pass_: _Pass in [_ground, _front, _solid, _add]:
		pass_.queue_redraw()


## Fin de l'animation d'arrivée : tous les gros cristaux brillent ensemble.
func burst() -> void:
	for i in CRYSTALS.size():
		if i % 3 == 0:
			glint(i, true)


func _random_crystal(footer: bool) -> int:
	while true:
		var i := randi() % CRYSTALS.size()
		if CRYSTALS[i][2] == footer:
			return i
	return 0


## Éclat sur un cristal (index dans CRYSTALS) ; huge : l'éclat éblouissant des événements.
func glint(crystal: int, big := false, huge := false) -> void:
	var size := randf_range(22.0, 32.0)
	if big:
		size = randf_range(42.0, 54.0)
	if huge:
		size = 86.0
	_glints.append({"crystal": crystal, "age": 0.0, "life": 1.4 if huge else (0.9 if big else 0.6), "size": size,
		"spin": randf_range(-0.6, 0.6), "huge": huge})


## Poussière : dorée dans la lumière (tunnel, lanternes), bleutée près des cristaux.
func _new_mote(spread: bool) -> Dictionary:
	var gold := randf() < 0.65
	var p: Vector2
	if gold:
		var spots := [TUNNEL + Vector2(0, -20), LANTERNS[0].origin + LANTERNS[0].flame,
			LANTERNS[1].origin + LANTERNS[1].flame]
		var spot: Vector2 = spots[0] if randf() < 0.55 else spots[1 + randi() % 2]
		p = spot + Vector2(randf_range(-110, 110), randf_range(-50, 90))
	else:
		var c: Array = CRYSTALS[_random_crystal(false)]
		p = c[0] + Vector2(randf_range(-60, 60), randf_range(-40, 40))
	var life := randf_range(4.0, 8.0)
	return {"p": p, "v": Vector2(randf_range(-6, 6), randf_range(-14, -5)), "age": randf() * life if spread else 0.0,
		"life": life, "gold": gold, "phase": randf() * TAU, "size": randf_range(1.6, 3.0)}


## Header : image -> coordonnées de ce nœud.
func hp(p: Vector2) -> Vector2:
	return _hp(p)


func fp(p: Vector2) -> Vector2:
	return _fp(p)


func scale_k() -> float:
	return _unit()


func glow_tex() -> Texture2D:
	return _glow


func _hp(p: Vector2) -> Vector2:
	return _map(backdrop.header_layer, p)


func _fp(p: Vector2) -> Vector2:
	return _map(backdrop.footer_layer, p)


static func _map(layer: Control, p: Vector2) -> Vector2:
	return layer.position + layer.call("map", p)


## Pixels affichés par pixel du header.
func _scale() -> float:
	var l: Control = backdrop.header_layer
	return l.size.x / maxf(l.src.size.x, 1.0)


## Pixels affichés par « unité » de taille (largeur de référence UNIT_WIDTH pour tout le header).
func _unit() -> float:
	return _scale() * backdrop.header_layer.tex.get_width() / UNIT_WIDTH


func _flicker(i: int) -> float:
	# Lumière de flamme : bruit lent + petits sursauts, jamais éteinte.
	var n := _noise.get_noise_2d(_t * 2.2, i * 50.0)
	var fast := _noise.get_noise_2d(_t * 9.0, i * 50.0 + 20.0)
	return clampf(0.82 + n * 0.22 + fast * 0.08, 0.5, 1.0)


func _swing(i: int) -> float:
	var ph := 1.7 * i
	return 0.04 * sin(_t * 1.25 + ph) + 0.012 * sin(_t * 2.7 + ph * 2.0)


func _flame_pos(i: int) -> Vector2:
	var l: Dictionary = LANTERNS[i]
	var pivot: Vector2 = l.origin + l.pivot
	return pivot + (l.flame - l.pivot).rotated(_swing(i))


func _draw_front(ci: Control) -> void:
	var l: Control = backdrop.footer_layer
	if _events.has_ground():
		l.paint(ci, _front_tex)


func _draw_lanterns(ci: Control) -> void:
	_events.draw_solid(ci)
	var s := _scale()
	for i in LANTERNS.size():
		var l: Dictionary = LANTERNS[i]
		var pivot := _hp(l.origin + l.pivot)
		ci.draw_set_transform(pivot, _swing(i), Vector2(s, s))
		ci.draw_texture(_lanterns[i], -l.pivot, Color(0.4, 0.33, 0.4).lerp(Color.WHITE, light))
	ci.draw_set_transform(Vector2.ZERO)


func _draw_lights(ci: Control) -> void:
	var s := _unit()
	# Lanternes : halo sur les parois, puis cœur de la flamme.
	for i in LANTERNS.size():
		var f := _flicker(i) * light
		var c := _hp(_flame_pos(i))
		_blob(ci, c, 300.0 * s, Color(1.0, 0.6, 0.2, 0.13 * f))
		_blob(ci, c, 95.0 * s, Color(1.0, 0.75, 0.35, 0.4 * f * f))
	# Fond du tunnel : pulsation lente.
	var pulse := (0.5 + 0.5 * sin(_t * 0.8)) * light
	var tc := _hp(TUNNEL)
	_blob(ci, tc, 230.0 * s, Color(1.0, 0.7, 0.25, (0.1 + 0.1 * pulse) * light))
	_blob(ci, tc, 90.0 * s, Color(1.0, 0.85, 0.5, (0.2 + 0.25 * pulse) * light))
	_events.draw_add(ci)
	# Poussières.
	for m in _motes:
		var k: float = m.age / m.life
		var a := sin(k * PI)
		var p := _hp(m.p)
		var col := Color(1.0, 0.8, 0.4) if m.gold else Color(0.5, 0.75, 1.0)
		_blob(ci, p, m.size * 4.0 * s * 2.0, Color(col, 0.25 * a))
		ci.draw_circle(p, m.size * 0.5 * s * 2.0, Color(col, 0.7 * a))
	# Éclats des cristaux : étoile à quatre branches qui grandit puis s'éteint.
	for g in _glints:
		var cr: Array = CRYSTALS[g.crystal]
		var p: Vector2 = _fp(cr[0]) if cr[2] else _hp(cr[0])
		var k: float = g.age / g.life
		var a := sin(k * PI)
		var r: float = g.size * (0.4 + 0.6 * a) * s / 0.6
		if g.huge:
			_blob(ci, p, r * 3.2, Color(cr[1], 0.35 * a))
		_blob(ci, p, r * 1.4, Color(cr[1], 0.45 * a))
		_star(ci, p, r, g.spin * g.age + 0.4, Color(1, 1, 1, 0.95 * a))
		_star(ci, p, r * 0.55, g.spin * g.age + 0.4 + PI / 4.0, Color(cr[1], 0.7 * a))


func _blob(ci: Control, c: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(_glow, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


static func _star(ci: Control, c: Vector2, r: float, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var len := r if i % 2 == 0 else r * 0.14
		pts.append(c + Vector2.from_angle(rot + i * PI / 4.0) * len)
	ci.draw_colored_polygon(pts, col)


class _Pass:
	extends Control
	var paint: Callable

	func _draw() -> void:
		if paint.is_valid():
			paint.call(self)
