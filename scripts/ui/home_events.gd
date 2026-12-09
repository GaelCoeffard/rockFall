class_name HomeEvents
extends RefCounted
## Petits événements occasionnels du décor de la page d'accueil (lot 2), tirés au hasard pour ne jamais
## donner l'impression d'une boucle : wagonnet au fond du tunnel, explosion lointaine, scarabée et mineur dans
## le footer, papillon près des cristaux, cailloux qui tombent du plafond, éclat éblouissant d'un cristal.
## Dessinés par HomeAmbience (passe normale pour les sprites du jeu, passe additive pour les lumières).
## Coordonnées : celles des images de l'accueil (header_big 1060×1484, footer_home 2172×724) ; tailles en unités
## de HomeAmbience (amb.scale_k()).

const SPRITES := "res://assets/sprites/"
const FRAME := 128.0

## Intervalle entre deux occurrences (s) et premier passage (s), par événement.
const SCHEDULE := {
	"cart": [20.0, 40.0, 7.0],
	"beetle": [15.0, 30.0, 4.0],
	"butterfly": [10.0, 20.0, 2.5],
	"pebbles": [15.0, 30.0, 9.0],
	"miner": [30.0, 60.0, 14.0],
	"flash": [5.0, 10.0, 3.5],
	"blast": [40.0, 60.0, 20.0],
}

## Tunnel : ouverture éclairée (le wagonnet la traverse) et sol.
const TUNNEL_X := Vector2(519, 595)
const TUNNEL_FLOOR := 409.0
## Footer : ligne du sol pour le scarabée et le mineur.
const GROUND_Y := 600.0   ## pieds du scarabée et du mineur ; footer_home_front masque ce qui est devant

var amb: HomeAmbience
var _cart: Texture2D = load("res://assets/ui/home/cart_home.png")
var _beetle: Texture2D = load(SPRITES + "beetle.png")
var _butterfly: Texture2D = load(SPRITES + "butterfly.png")
var _explosion: Texture2D = load(SPRITES + "explosion.png")
var _rock: Texture2D = load(SPRITES + "rock.png")
var _miners: Array[Texture2D] = []
var _next := {}
var _live: Array[Dictionary] = []


func _init(p_amb: HomeAmbience) -> void:
	amb = p_amb
	var i := 0
	for slot in [3, 0, 2, 1]:   # jaune, bleu, vert, rouge ; un sur deux est une femme
		_miners.append(MinerSkins.texture(slot, 0, 0, MinerSkins.body_code(i % 2)))
		i += 1
	for kind: String in SCHEDULE:
		_next[kind] = SCHEDULE[kind][2] + randf() * 2.0


func update(delta: float) -> void:
	for kind: String in _next:
		_next[kind] -= delta
		if _next[kind] <= 0.0:
			_next[kind] = randf_range(SCHEDULE[kind][0], SCHEDULE[kind][1])
			_start(kind)
	var keep: Array[Dictionary] = []
	for e in _live:
		e.age += delta
		if e.kind == "pebbles":
			for p: Dictionary in e.stones:
				if e.age > p.delay:
					p.v.y += 900.0 * delta
					p.p += p.v * delta
					p.rot += p.spin * delta
		if e.age < e.dur:
			keep.append(e)
	_live = keep


## Lance un événement tout de suite (tests, ou plus tard l'animation d'arrivée).
func trigger(kind: String) -> void:
	_start(kind)


func _start(kind: String) -> void:
	var e := {"kind": kind, "age": 0.0, "dir": 1.0 if randf() < 0.5 else -1.0}
	match kind:
		"cart":
			e.dur = 4.2
		"blast":
			e.dur = 1.6
			e.debris = []
			for i in 7:
				e.debris.append({"v": Vector2.from_angle(randf_range(-PI * 0.95, -PI * 0.05)) * randf_range(60, 140),
					"size": randf_range(7.0, 11.0)})
		"beetle":
			e.dur = 13.0
			e.pause_at = randf_range(0.35, 0.65)   # s'arrête un instant en chemin
		"butterfly":
			e.dur = 8.0
			_butterfly_path(e)
		"pebbles":
			e.dur = 2.2
			var x := randf_range(140, 300) if randf() < 0.5 else randf_range(765, 920)
			e.x = x
			e.stones = []
			for i in randi_range(3, 6):
				e.stones.append({"p": Vector2(x + randf_range(-18, 18), -6.0), "v": Vector2(randf_range(-25, 25), 0.0),
					"delay": i * randf_range(0.05, 0.14), "size": randf_range(22.0, 34.0), "rot": randf() * TAU,
					"spin": randf_range(-6, 6), "frame": randi() % 4})
		"miner":
			e.dur = 7.8
			e.tex = _miners[randi() % _miners.size()]
		"flash":
			e.dur = 0.0   # rien à dessiner ici : c'est un gros éclat de cristal
			amb.glint(randi() % HomeAmbience.CRYSTALS.size(), false, true)
			return
	_live.append(e)


## Papillon : entre par un bord, tourne autour d'un groupe de cristaux, ressort.
func _butterfly_path(e: Dictionary) -> void:
	var spots := [[Vector2(117, 324), false], [Vector2(966, 373), false], [Vector2(350, 330), true],
		[Vector2(1850, 330), true]]
	var s: Array = spots[randi() % spots.size()]
	var c: Vector2 = s[0]
	e.footer = s[1]
	var wid := 2172.0 if e.footer else 1060.0
	var u := wid / 1200.0   # écarts exprimés pour une image de 1200 px de large
	var left := c.x < wid * 0.5
	var edge := -80.0 * u if left else wid + 80.0 * u
	e.pts = [Vector2(edge, c.y - randf_range(60, 160) * u),
		c + Vector2(randf_range(-40, 140) * (1 if left else -1), -150) * u,
		c + Vector2(randf_range(-60, 60), -40) * u, Vector2(edge, c.y - randf_range(150, 260) * u)]


static func _bezier(pts: Array, t: float) -> Vector2:
	var u := 1.0 - t
	return pts[0] * u * u * u + pts[1] * 3.0 * u * u * t + pts[2] * 3.0 * u * t * t + pts[3] * t * t * t


func _sprite(ci: Control, tex: Texture2D, col: int, row: int, center: Vector2, size: float, mod := Color.WHITE) -> void:
	ci.draw_texture_rect_region(tex, Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size)),
		Rect2(col * FRAME, row * FRAME, FRAME, FRAME), mod)


## Sprites (passe normale), sous les lanternes.
func draw_solid(ci: Control) -> void:
	_draw_events(ci, false)


## Événements au sol du footer (scarabée, mineur) : dessinés avant le premier plan du footer, qui les masque.
func draw_ground(ci: Control) -> void:
	_draw_events(ci, true)


func _draw_events(ci: Control, ground: bool) -> void:
	var s := amb.scale_k()
	for e in _live:
		if (e.kind in ["beetle", "miner"]) != ground:
			continue
		var k: float = e.age / e.dur
		match e.kind:
			"cart":
				# Au loin, dans l'ouverture éclairée du tunnel : sombre, et fondu aux deux bords.
				var x := lerpf(TUNNEL_X.x, TUNNEL_X.y, k) if e.dir > 0 else lerpf(TUNNEL_X.y, TUNNEL_X.x, k)
				var w := 47.0
				var h := w * _cart.get_height() / _cart.get_width()
				var bob := sin(e.age * 18.0) * 0.6
				var a := smoothstep(0.0, 0.22, k) * smoothstep(1.0, 0.78, k)
				var p := amb.hp(Vector2(x, TUNNEL_FLOOR - h * 0.5 + bob))
				ci.draw_set_transform(p, 0.0, Vector2(s * e.dir, s))
				ci.draw_texture_rect(_cart, Rect2(-w * 0.5, -h * 0.5, w, h), false, Color(0.5, 0.42, 0.4, a))
				ci.draw_set_transform(Vector2.ZERO)
			"blast":
				var f := int(k * 1.6 * 8.0)
				if f < 8:
					_sprite(ci, _explosion, f, 0, amb.hp(HomeAmbience.TUNNEL + Vector2(0, 0)), 130.0 * s)
				for d: Dictionary in e.debris:
					var t: float = e.age
					var dp: Vector2 = HomeAmbience.TUNNEL + Vector2(0, 18) + d.v * t + Vector2(0, 260.0) * t * t
					var da := clampf(1.0 - k * 1.3, 0.0, 1.0)
					if da > 0.0:
						_sprite(ci, _rock, 0, 0, amb.hp(dp), d.size * s * 1.6, Color(0.8, 0.6, 0.45, da))
			"beetle":
				# Traverse le sol du footer, avec une petite pause.
				var span := 2530.0
				var walk := k
				var paused := false
				var pause := 0.08
				if k > e.pause_at and k < e.pause_at + pause:
					walk = e.pause_at
					paused = true
				elif k >= e.pause_at + pause:
					walk = k - pause
				walk /= 1.0 - pause
				var x := -180.0 + span * walk if e.dir > 0 else 2350.0 - span * walk
				var frame := 0 if paused else int(e.age * 8.0) % 4
				_sprite(ci, _beetle, frame, 2 if e.dir > 0 else 1, amb.fp(Vector2(x, GROUND_Y - 70)), 84.0 * s)
			"butterfly":
				var t := ease(k, -1.4)
				var p := _bezier(e.pts, t) + Vector2(sin(e.age * 5.0) * 14.0, sin(e.age * 8.0) * 10.0)
				var ahead := _bezier(e.pts, minf(t + 0.02, 1.0))
				var row := 2 if ahead.x >= p.x else 1
				var sp: Vector2 = amb.fp(p) if e.footer else amb.hp(p)
				_sprite(ci, _butterfly, int(e.age * 12.0) % 4, row, sp, 92.0 * s)
			"pebbles":
				var dust := clampf(1.0 - e.age * 1.5, 0.0, 1.0)
				if dust > 0.0:
					var dp := amb.hp(Vector2(e.x, 8))
					var r: float = (30.0 + e.age * 50.0) * s
					ci.draw_texture_rect(amb.glow_tex(), Rect2(dp - Vector2(r, r), Vector2(r, r) * 2.0), false,
						Color(0.7, 0.62, 0.55, 0.35 * dust))
				for p: Dictionary in e.stones:
					if e.age < p.delay:
						continue
					var a := clampf((455.0 - p.p.y) / 125.0, 0.0, 1.0)   # se perdent dans l'ombre de la grotte
					if a <= 0.0:
						continue
					var c := amb.hp(p.p)
					ci.draw_set_transform(c, p.rot, Vector2.ONE)
					ci.draw_texture_rect_region(_rock, Rect2(-Vector2.ONE * p.size * s * 0.5, Vector2.ONE * p.size * s),
						Rect2(p.frame * FRAME, 0, FRAME, FRAME), Color(1.0, 0.95, 0.95, a))
					ci.draw_set_transform(Vector2.ZERO)
			"miner":
				_draw_miner(ci, e, s)


## Mineur : sort de derrière les rochers d'un bord du footer, s'arrête, regarde à gauche et à droite, puis repart.
func _draw_miner(ci: Control, e: Dictionary, s: float) -> void:
	var t: float = e.age
	var from_left: bool = e.dir > 0
	var out_x := -200.0 if from_left else 2370.0
	var stop_x := 800.0 if from_left else 1370.0
	var walk_in := 2.2
	var walk_out := 2.2
	var x := stop_x
	var row := 0
	var frame := 0
	if t < walk_in:
		x = lerpf(out_x, stop_x, t / walk_in)
		row = 2 if from_left else 1
		frame = int(t * 8.0) % 4
	elif t > e.dur - walk_out:
		x = lerpf(stop_x, out_x, (t - (e.dur - walk_out)) / walk_out)
		row = 1 if from_left else 2
		frame = int(t * 8.0) % 4
	else:
		var look := t - walk_in
		# face, puis l'autre côté, puis encore l'autre, puis face
		var seq := [0, 1, 2, 1, 0] if from_left else [0, 2, 1, 2, 0]
		row = seq[mini(int(look / 0.68), seq.size() - 1)]
	MinerSkins.draw(ci, e.tex, frame, row, amb.fp(Vector2(x, GROUND_Y - 125)), 150.0 * s)


## Lumières (passe additive).
func draw_add(ci: Control) -> void:
	var s := amb.scale_k()
	for e in _live:
		if e.kind != "blast":
			continue
		var k: float = e.age / e.dur
		var a := pow(1.0 - k, 2.0)
		var c := amb.hp(HomeAmbience.TUNNEL)
		var glow := amb.glow_tex()
		for spec in [[340.0, 0.35], [130.0, 0.7]]:
			var r: float = spec[0] * s * (0.8 + 0.4 * k)
			ci.draw_texture_rect(glow, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false,
				Color(1.0, 0.65, 0.25, spec[1] * a))


func has_ground() -> bool:
	for e in _live:
		if e.kind in ["beetle", "miner"]:
			return true
	return false
