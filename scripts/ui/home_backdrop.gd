class_name HomeBackdrop
extends Control
## Fond de la page d'accueil : la paroi rocheuse répétée verticalement sur toute la hauteur, le décor de
## la mine (header) en haut et le sol aux cristaux (footer) en bas, tous deux fondus dans la roche.
## Les images couvrent la largeur ; sur un écran très large, elles sont rognées au lieu de déborder.

const DIR := "res://assets/ui/home/"
const HEADER_MAX := 0.46   ## part maximale de la hauteur de l'écran pour le header
const FOOTER_MAX := 0.24

const FADE_SHADER := """
shader_type canvas_item;
uniform float rect_h = 1.0;
uniform float fade_in_end = 0.0;    // fondu en haut : transparent en 0, opaque à partir de fade_in_end
uniform float fade_out_start = 1.0; // fondu en bas : opaque jusqu'à fade_out_start, transparent en 1
varying float ly;
void vertex() { ly = VERTEX.y / rect_h; }
void fragment() {
	float a = fade_in_end > 0.0 ? smoothstep(0.0, fade_in_end, ly) : 1.0;
	a *= fade_out_start < 1.0 ? 1.0 - smoothstep(fade_out_start, 1.0, ly) : 1.0;
	COLOR.a *= a;
}
"""

var rock: Texture2D = load(DIR + "rock_texture.png")
var header: Texture2D
var footer: Texture2D = load(DIR + "footer.png")
var header_layer := _Layer.new()
var footer_layer := _Layer.new()
var header_height := 0.0   ## hauteur affichée du header (pour placer le logo)
var animated := false


## header_file : image du haut, dans assets/ui/home/ (chaque page peut avoir la sienne).
## p_animated : décor vivant (HomeAmbience) ; le header est alors la version sans lanternes, qui sont redessinées
## à part pour se balancer.
func _init(header_file := "header.png", p_animated := false) -> void:
	animated = p_animated and header_file == "header.png"
	# Accueil animé : décor plus haut (header prolongé vers le bas, footer vers le haut), lanternes à part.
	header = load(DIR + ("header_big_nolanterns.png" if animated else header_file))
	if animated:
		footer = load(DIR + "footer_home.png")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var shader := Shader.new()
	shader.code = FADE_SHADER
	for layer: _Layer in [header_layer, footer_layer]:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		layer.material = mat
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	header_layer.tex = header
	footer_layer.tex = footer
	# Header : fondu sur son dernier quart ; footer : fondu sur son premier tiers (de haut en bas, inversé).
	_set_fade(header_layer, 0.0, 0.8 if animated else 0.72)
	_set_fade(footer_layer, 0.22 if animated else 0.38, 1.0)
	if animated:
		add_child(HomeAmbience.new(self))
	resized.connect(_layout)
	_layout()


func _set_fade(layer: _Layer, in_end: float, out_start: float) -> void:
	var mat := layer.material as ShaderMaterial
	mat.set_shader_parameter("fade_in_end", in_end)
	mat.set_shader_parameter("fade_out_start", out_start)


## Accueil : sur un écran plus haut que 16:9 (téléphones 20:9), le header et le footer grandissent avec la
## hauteur pour ne pas laisser de grand vide autour des menus ; ils sont alors un peu rognés sur les côtés
## (au plus SIDE_CROP de chaque côté, pour garder les lanternes et les cristaux).
const HEADER_TALL := 0.62   ## part de la hauteur visée pour le grand header de l'accueil
const FOOTER_TALL := 0.2
const SIDE_CROP := 0.05


func _layout() -> void:
	# le grand header de l'accueil passe derrière le pseudo et le panneau : jamais rogné en hauteur
	header_height = _place(header_layer, 1.0 if animated else HEADER_MAX, 0.3, HEADER_TALL if animated else 0.0)
	var fh := _place(footer_layer, FOOTER_MAX, 0.7, FOOTER_TALL if animated else 0.0)
	footer_layer.position.y = size.y - fh
	queue_redraw()


## Couvre la largeur ; si l'image devient trop haute, on n'en garde qu'une bande (ancrée par anchor_y).
## Retourne la hauteur affichée.
func _place(layer: _Layer, max_part: float, anchor_y: float, tall := 0.0) -> float:
	var ts := layer.tex.get_size()
	var k := size.x / ts.x
	var h := ts.y * k
	var src := Rect2(Vector2.ZERO, ts)
	var cap := maxf(size.y * max_part, 1.0)
	if tall > 0.0 and h < size.y * tall:
		# grandir avec la hauteur, en rognant un peu les côtés
		var k2 := minf(size.y * tall / ts.y, size.x / (ts.x * (1.0 - 2.0 * SIDE_CROP)))
		var w := size.x / k2
		src = Rect2((ts.x - w) * 0.5, 0, w, ts.y)
		h = ts.y * k2
	elif h > cap:
		var keep := cap / k
		src = Rect2(0, (ts.y - keep) * anchor_y, ts.x, keep)
		h = cap
	layer.position = Vector2.ZERO
	layer.size = Vector2(size.x, h)
	layer.src = src
	(layer.material as ShaderMaterial).set_shader_parameter("rect_h", h)
	layer.queue_redraw()
	return h


func _draw() -> void:
	# Roche répétée : mise à l'échelle sur la largeur, puis carrelée verticalement.
	var k := size.x / rock.get_width()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	draw_texture_rect(rock, Rect2(Vector2.ZERO, size / k), true)
	draw_set_transform(Vector2.ZERO)


class _Layer:
	extends Control
	var tex: Texture2D
	var src := Rect2()

	func _draw() -> void:
		paint(self, tex)

	## Dessine t (l'image du calque, ou une image calée dessus comme le premier plan du footer) sur ci.
	func paint(ci: CanvasItem, t: Texture2D) -> void:
		ci.draw_texture_rect_region(t, Rect2(Vector2.ZERO, size), src)

	## Point de l'image -> coordonnées locales du calque.
	func map(p: Vector2) -> Vector2:
		return (p - src.position) * (size.x / src.size.x)
