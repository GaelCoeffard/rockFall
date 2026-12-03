class_name BevelStyle
extends StyleBox
## Bouton « en relief » de la page d'accueil (doré, gris pierre, vert) : liseré sombre, lèvre inférieure
## plus foncée, face colorée avec un reflet clair en haut, et un halo pour les boutons importants.
## Tout est fait de StyleBoxFlat empilées : aucune image, la taille s'adapte au bouton. Les coins sont coupés
## en biseau (corner_detail = 1), comme sur la maquette.

enum Kind { GOLD, STONE, GREEN }
const PALETTES := {
	Kind.GOLD: {"rim": Color(0.36, 0.17, 0.02), "lip": Color(0.78, 0.4, 0.04), "face": Color(1.0, 0.7, 0.12),
		"light": Color(1.0, 0.9, 0.45), "edge": Color(1.0, 0.95, 0.6), "glow": Color(1.0, 0.75, 0.2, 0.45),
		"outline": Color(0.42, 0.18, 0.02)},
	Kind.STONE: {"rim": Color(0.07, 0.06, 0.1), "lip": Color(0.2, 0.19, 0.26), "face": Color(0.33, 0.32, 0.42),
		"light": Color(0.47, 0.46, 0.57), "edge": Color(0.6, 0.6, 0.7), "glow": Color(0, 0, 0, 0),
		"outline": Color(0.08, 0.07, 0.12)},
	Kind.GREEN: {"rim": Color(0.06, 0.22, 0.02), "lip": Color(0.18, 0.5, 0.05), "face": Color(0.35, 0.78, 0.1),
		"light": Color(0.62, 0.95, 0.3), "edge": Color(0.85, 1.0, 0.45), "glow": Color(0.95, 0.9, 0.25, 0.5),
		"outline": Color(0.08, 0.28, 0.02)},
}

var radius := 22
var _glow := StyleBoxFlat.new()
var _rim := StyleBoxFlat.new()
var _lip := StyleBoxFlat.new()
var _face := StyleBoxFlat.new()
var _shine := StyleBoxFlat.new()
var _pressed := false


## state : "normal", "hover", "pressed", "disabled".
static func make(kind: Kind, state: String, p_radius := 22, margin_left := 26.0) -> BevelStyle:
	var s := BevelStyle.new()
	s.radius = p_radius
	s._pressed = state == "pressed"
	var p: Dictionary = PALETTES[kind]
	var face: Color = p.face
	var light: Color = p.light
	var lip: Color = p.lip
	match state:
		"hover":
			face = face.lightened(0.1)
			light = light.lightened(0.1)
		"pressed":
			face = face.darkened(0.12)
			light = light.darkened(0.1)
		"disabled":
			face = Color(face.get_luminance(), face.get_luminance(), face.get_luminance()).darkened(0.35)
			light = face.lightened(0.15)
			lip = lip.darkened(0.3)
	s._glow.bg_color = Color(0, 0, 0, 0)
	s._glow.shadow_color = p.glow if state != "disabled" else Color(0, 0, 0, 0)
	s._glow.shadow_size = 12
	s._rim.bg_color = p.rim
	s._rim.shadow_color = Color(0, 0, 0, 0.45)
	s._rim.shadow_size = 4
	s._rim.shadow_offset = Vector2(0, 4)
	s._lip.bg_color = lip
	s._face.bg_color = face
	s._face.border_color = p.edge if state != "disabled" else face.lightened(0.2)
	s._face.border_width_top = 3
	s._face.border_width_left = 2
	s._face.border_width_right = 2
	s._shine.bg_color = Color(light, 0.75)
	var r := {s._glow: p_radius, s._rim: p_radius, s._lip: p_radius - 2, s._face: p_radius - 3}
	for sb: StyleBoxFlat in r:
		sb.set_corner_radius_all(r[sb])
	s._shine.corner_radius_top_left = p_radius - 7
	s._shine.corner_radius_top_right = p_radius - 7
	s._shine.corner_radius_bottom_left = 8
	s._shine.corner_radius_bottom_right = 8
	for sb: StyleBoxFlat in [s._glow, s._rim, s._lip, s._face, s._shine]:
		sb.corner_detail = 1   # coin coupé en biseau
		sb.anti_aliasing = true
	s.content_margin_left = margin_left
	s.content_margin_right = 26
	s.content_margin_top = 8 if not s._pressed else 12
	s.content_margin_bottom = 16 if not s._pressed else 12
	return s


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var drop := 4.0 if _pressed else 0.0
	if _glow.shadow_color.a > 0.0 and not _pressed:
		_glow.draw(to_canvas_item, rect)
	_rim.draw(to_canvas_item, rect)
	var inner := rect.grow(-3.0)
	_lip.draw(to_canvas_item, inner)
	var face := Rect2(inner.position + Vector2(0, drop), inner.size - Vector2(0, (4.0 if _pressed else 9.0) + drop))
	_face.draw(to_canvas_item, face)
	var shine := Rect2(face.position + Vector2(6, 4), Vector2(face.size.x - 12, face.size.y * 0.42))
	_shine.draw(to_canvas_item, shine)
