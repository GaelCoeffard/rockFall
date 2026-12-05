class_name LogoFx
extends Control
## Logo de la page d'accueil vivant, sans le déplacer : un reflet parcourt les lettres dorées (shader posé sur
## le TextureRect du logo, limité aux pixels dorés) et les trois cristaux scintillent chacun à leur rythme
## (étoiles dessinées par ce nœud, en mode additif, par-dessus le logo).

const SHADER := """
shader_type canvas_item;
uniform float pos = -1.0;      // position de la bande de reflet, en largeur de logo
uniform float flash = 0.0;     // éclat global (fin de l'animation d'arrivée)
void fragment() {
	vec4 c = COLOR;   // déjà texture × modulate
	// doré : rouge et vert forts, bleu faible (lettres FALL, manche de la pioche)
	float gold = smoothstep(0.25, 0.45, c.r - c.b) * step(0.35, c.g) * step(c.g, c.r + 0.05);
	float d = UV.x + (1.0 - UV.y) * 0.35 - pos;
	float band = smoothstep(0.07, 0.0, abs(d)) * 1.0 + smoothstep(0.018, 0.0, abs(d + 0.045)) * 0.6;
	c.rgb += vec3(1.0, 0.95, 0.75) * band * gold + c.rgb * flash * 0.35;
	COLOR = c;
}
"""

## Centres des trois cristaux dans l'image du logo (1200×566), et leur teinte.
const CRYSTALS := [[Vector2(425, 140), Color(0.45, 0.8, 1.0)], [Vector2(600, 118), Color(1.0, 0.45, 0.45)],
	[Vector2(765, 140), Color(0.5, 1.0, 0.45)]]
const SWEEP := 1.1

var logo: TextureRect
var _mat := ShaderMaterial.new()
var _wait := 3.0
var _run := -1.0
var _glints: Array[Dictionary] = []   ## {i, age, life, size}
var _next := [1.0, 2.2, 3.1]


static func attach(p_logo: TextureRect) -> LogoFx:
	var fx := LogoFx.new()
	fx.logo = p_logo
	p_logo.add_child(fx)
	return fx


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	logo.material = _mat
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add
	use_parent_material = false


## Reflet tout de suite (animation d'arrivée).
func sweep_now() -> void:
	_wait = 0.0


## Les trois cristaux brillent ensemble (fin de l'animation d'arrivée).
func burst() -> void:
	for i in 3:
		_glints.append({"i": i, "age": -i * 0.08, "life": 0.9, "size": 70.0})
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("flash", v), 1.0, 0.0, 0.6)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _run < 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_run = 0.0
	else:
		_run += delta
		var k := _run / SWEEP
		_mat.set_shader_parameter("pos", lerpf(-0.2, 1.3, ease(k, -1.5)))
		if k >= 1.0:
			_run = -1.0
			_wait = randf_range(6.0, 9.0)
			_mat.set_shader_parameter("pos", -1.0)
	for i in 3:
		_next[i] -= delta
		if _next[i] <= 0.0:
			_next[i] = randf_range(1.6, 3.6)
			_glints.append({"i": i, "age": 0.0, "life": 0.7, "size": randf_range(30.0, 46.0)})
	var keep: Array[Dictionary] = []
	for g in _glints:
		g.age += delta
		if g.age < g.life:
			keep.append(g)
	_glints = keep
	queue_redraw()


## Image du logo -> coordonnées locales (STRETCH_KEEP_ASPECT_CENTERED).
func _map(p: Vector2) -> Vector2:
	var ts := logo.texture.get_size()
	var k := minf(size.x / ts.x, size.y / ts.y)
	return (size - ts * k) * 0.5 + p * k


func _draw() -> void:
	var ts := logo.texture.get_size()
	var k := minf(size.x / ts.x, size.y / ts.y)
	for g in _glints:
		if g.age < 0.0:
			continue
		var c: Array = CRYSTALS[g.i]
		var a := sin(g.age / g.life * PI)
		var p := _map(c[0] + Vector2(-28, -22))   # reflet en haut à gauche de la facette
		var r: float = g.size * k * (0.5 + 0.5 * a)
		draw_circle(p, r * 0.5, Color(c[1], 0.25 * a))
		_star(p, r, 0.3 + g.age * 0.8, Color(1, 1, 1, 0.95 * a))
		_star(p, r * 0.5, 0.3 + g.age * 0.8 + PI / 4.0, Color(c[1], 0.7 * a))


func _star(c: Vector2, r: float, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(c + Vector2.from_angle(rot + i * PI / 4.0) * (r if i % 2 == 0 else r * 0.14))
	draw_colored_polygon(pts, col)
