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
	header = load(DIR + ("header_nolanterns.png" if animated else header_file))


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
	_set_fade(header_layer, 0.0, 0.72)
	_set_fade(footer_layer, 0.38, 1.0)
	if animated:
		add_child(HomeAmbience.new(self))
	resized.connect(_layout)
	_layout()


func _set_fade(layer: _Layer, in_end: float, out_start: float) -> void:
	var mat := layer.material as ShaderMaterial
	mat.set_shader_parameter("fade_in_end", in_end)
	mat.set_shader_parameter("fade_out_start", out_start)


## Écrans plus hauts que 16:9 (téléphones récents, 20:9) : la page d'accueil allonge le header et le footer au
## lieu de laisser un grand vide de roche autour des menus. On étire seulement une bande sans motif marquant :
## le sol et les rails sous le wagonnet (header), le fond sombre et l'horizon (footer).
const HEADER_BAND := Vector2(612, 736)
const FOOTER_BAND := Vector2(20, 140)
const HEADER_SHARE := 0.62   ## part de la hauteur en trop donnée au header
const FOOTER_SHARE := 0.3


func _layout() -> void:
	var extra := 0.0
	if animated:
		extra = maxf(0.0, size.y - size.x * 1280.0 / 720.0)
	header_layer.band = HEADER_BAND if animated else Vector2.ZERO
	header_layer.extra = extra * HEADER_SHARE
	footer_layer.band = FOOTER_BAND if animated else Vector2.ZERO
	footer_layer.extra = extra * FOOTER_SHARE
	header_height = _place(header_layer, HEADER_MAX, 0.3)
	var fh := _place(footer_layer, FOOTER_MAX, 0.7)
	footer_layer.position.y = size.y - fh
	# fondus calés sur les mêmes lignes de l'image, que la bande soit étirée ou non
	_set_fade(header_layer, 0.0, header_layer.map(Vector2(0, header_layer.src.position.y + header_layer.src.size.y * 0.72)).y / header_height)
	_set_fade(footer_layer, footer_layer.map(Vector2(0, footer_layer.src.position.y + footer_layer.src.size.y * 0.38)).y / fh, 1.0)
	queue_redraw()


## Couvre la largeur ; si l'image devient trop haute, on n'en garde qu'une bande (ancrée par anchor_y).
## Retourne la hauteur affichée.
func _place(layer: _Layer, max_part: float, anchor_y: float) -> float:
	var ts := layer.tex.get_size()
	var k := size.x / ts.x
	var h := ts.y * k
	var src := Rect2(Vector2.ZERO, ts)
	var cap := maxf(size.y * max_part, 1.0)
	if layer.extra > 0.0:
		h += layer.extra   # écran très haut : pas de rognage, la bande étirée absorbe la place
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
	var band := Vector2.ZERO   ## lignes de l'image (début, fin) étirées de `extra` pixels affichés
	var extra := 0.0

	func _draw() -> void:
		paint(self, tex)

	## Dessine tex (le header, ou une image calée dessus comme le premier plan du footer) sur ci, avec l'étirement.
	func paint(ci: CanvasItem, t: Texture2D) -> void:
		if extra <= 0.0 or band == Vector2.ZERO:
			ci.draw_texture_rect_region(t, Rect2(Vector2.ZERO, size), src)
			return
		var rows := [src.position.y, band.x, band.y, src.end.y]
		for i in 3:
			var a: float = rows[i]
			var b: float = rows[i + 1]
			if b <= a:
				continue
			var y0 := map(Vector2(0, a)).y
			var y1 := map(Vector2(0, b)).y
			ci.draw_texture_rect_region(t, Rect2(0, y0, size.x, y1 - y0), Rect2(src.position.x, a, src.size.x, b - a))

	## Point de l'image -> coordonnées locales du calque.
	func map(p: Vector2) -> Vector2:
		var k := size.x / src.size.x
		var y := (p.y - src.position.y) * k
		if extra > 0.0 and band != Vector2.ZERO and p.y > band.x:
			var stretch := ((band.y - band.x) * k + extra) / ((band.y - band.x) * k)
			y = (band.x - src.position.y) * k + (minf(p.y, band.y) - band.x) * k * stretch
			if p.y > band.y:
				y += (p.y - band.y) * k
		return Vector2((p.x - src.position.x) * k, y)
