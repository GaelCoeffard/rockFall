class_name ButtonPulse
extends Control
## Bouton Solo vivant, sans le bouger : sa face verte s'éclaire et s'assombrit lentement, et de petites
## étincelles dorées apparaissent sur son contour. Tout en mode additif, par-dessus le bouton.

const SHADER := """
shader_type canvas_item;
render_mode blend_add, unshaded;
uniform vec2 rect_size = vec2(100.0);
uniform float radius = 19.0;
uniform float glow = 0.0;
void fragment() {
	vec2 p = UV * rect_size;
	float dx = min(p.x - 3.0, rect_size.x - 3.0 - p.x);
	float dy = min(p.y - 3.0, rect_size.y - 12.0 - p.y);
	float inside = step(0.0, dx) * step(0.0, dy) * step(radius, dx + dy);
	// plus clair au centre qu'aux bords, comme une lumière derrière la pierre
	float center = 1.0 - smoothstep(0.0, 1.0, abs(UV.x - 0.5) * 2.0) * 0.5;
	COLOR = vec4(vec3(0.55, 1.0, 0.3) * glow * inside * center, 1.0);
}
"""

const PERIOD := 2.8

var radius := 22.0
var _t := 0.0
var _face := ColorRect.new()
var _sparks: Array[Dictionary] = []   ## {u (0..1 le long du contour), age, life, size}
var _next := 0.5


static func add_to(button: Control, p_radius := 22) -> ButtonPulse:
	var b := ButtonPulse.new()
	b.radius = p_radius
	button.add_child(b)
	return b


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("radius", radius - 3.0)
	_face.material = mat
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_face)
	_face.resized.connect(func() -> void: mat.set_shader_parameter("rect_size", _face.size))
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	var pressed := (get_parent() as BaseButton).button_pressed if get_parent() is BaseButton else false
	var g := 0.5 - 0.5 * cos(_t * TAU / PERIOD)
	(_face.material as ShaderMaterial).set_shader_parameter("glow", 0.0 if pressed else 0.03 + 0.09 * g)
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(0.25, 0.7)
		_sparks.append({"u": randf(), "age": 0.0, "life": randf_range(0.5, 0.8), "size": randf_range(14.0, 22.0)})
	var keep: Array[Dictionary] = []
	for s in _sparks:
		s.age += delta
		if s.age < s.life:
			keep.append(s)
	_sparks = keep
	queue_redraw()


## Point du contour du bouton (rectangle de la face, sans les coins coupés), u de 0 à 1.
func _edge(u: float) -> Vector2:
	var r := Rect2(Vector2(3 + radius * 0.5, 4), size - Vector2(6 + radius, 14))
	var per := 2.0 * (r.size.x + r.size.y)
	var d := u * per
	if d < r.size.x:
		return r.position + Vector2(d, 0)
	d -= r.size.x
	if d < r.size.y:
		return r.position + Vector2(r.size.x, d)
	d -= r.size.y
	if d < r.size.x:
		return r.position + Vector2(r.size.x - d, r.size.y)
	d -= r.size.x
	return r.position + Vector2(0, r.size.y - d)


func _draw() -> void:
	for s in _sparks:
		var a := sin(s.age / s.life * PI)
		var p := _edge(s.u)
		var r: float = s.size * (0.4 + 0.6 * a)
		draw_circle(p, r * 0.45, Color(1.0, 0.85, 0.35, 0.3 * a))
		var pts := PackedVector2Array()
		for i in 8:
			pts.append(p + Vector2.from_angle(i * PI / 4.0 + s.age) * (r if i % 2 == 0 else r * 0.15))
		draw_colored_polygon(pts, Color(1.0, 0.95, 0.6, 0.9 * a))
