class_name ShineSweep
extends ColorRect
## Reflet lumineux qui traverse un bouton BevelStyle en diagonale, toutes les 6 à 10 s. Un shader additif
## découpe la face du bouton (coins en biseau) : rien ne déborde, aucune image. Le bouton reste immobile.

const SHADER := """
shader_type canvas_item;
render_mode blend_add, unshaded;
uniform vec2 rect_size = vec2(100.0);
uniform float radius = 19.0;
uniform float pos = -1.0;   // position de la bande, de -0.3 (avant la gauche) à 1.3 (après la droite)
void fragment() {
	vec2 p = UV * rect_size;
	// face du bouton (BevelStyle : marge 3, lèvre de 9 en bas), coins coupés à 45°
	float dx = min(p.x - 3.0, rect_size.x - 3.0 - p.x);
	float dy = min(p.y - 3.0, rect_size.y - 12.0 - p.y);
	float inside = step(0.0, dx) * step(0.0, dy) * step(radius, dx + dy);
	float d = (p.x + (rect_size.y - p.y) * 0.55) / rect_size.x - pos;
	float band = smoothstep(0.11, 0.0, abs(d)) * 0.6 + smoothstep(0.025, 0.0, abs(d + 0.06)) * 0.45;
	COLOR = vec4(vec3(1.0, 0.96, 0.8) * band * inside, 1.0);
}
"""

static var _shader: Shader

const DURATION := 0.85

signal started

var follows := false   ## reflet déclenché par un autre bouton (follow()), pas par sa propre minuterie

var _wait := 0.0
var _run := -1.0


## first_delay : attente avant le premier reflet (pour décaler deux boutons voisins).
static func add_to(button: Control, radius := 22, first_delay := 2.0) -> ShineSweep:
	var s := ShineSweep.new()
	s._wait = first_delay
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("radius", float(radius - 3))
	s.material = mat
	button.add_child(s)
	return s


## Ce reflet passe juste après celui de leader (deux boutons voisins : la lumière les traverse à la suite).
func follow(leader: ShineSweep, lag := 0.3) -> void:
	follows = true
	_wait = INF
	leader.started.connect(func() -> void: _wait = lag)


func _ready() -> void:
	color = Color.WHITE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	resized.connect(func() -> void: (material as ShaderMaterial).set_shader_parameter("rect_size", size))


func _process(delta: float) -> void:
	var button := get_parent() as BaseButton
	if _run < 0.0:
		_wait -= delta
		if _wait <= 0.0 and (button == null or not button.disabled):
			_run = 0.0
			visible = true
			started.emit()
		return
	_run += delta
	var k := _run / DURATION
	(material as ShaderMaterial).set_shader_parameter("pos", lerpf(-0.3, 1.3, ease(k, -1.6)))
	if k >= 1.0:
		_run = -1.0
		visible = false
		_wait = INF if follows else randf_range(6.0, 10.0)
