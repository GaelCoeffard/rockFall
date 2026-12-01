class_name Looks
extends RefCounted
## Personnalisation (phase 8) : un chapeau posé sur le casque du mineur, dessiné en code (aucune planche).
## Les couleurs P1–P4 restent celles des places (lisibilité, CdC §3) : le chapeau s'ajoute par-dessus.
## Chaque chapeau se débloque avec les étoiles de l'Aventure ; le choix est gardé dans les préférences
## (« look ») et montré aux autres joueurs en ligne.

const COUNT := 7
const NAMES := ["Casque seul", "Hélice", "Plume", "Chapeau d'explorateur", "Antennes", "Couronne",
	"Auréole de cristal"]
const STARS_NEEDED: Array[int] = [0, 3, 8, 15, 24, 34, 45]


static func selected() -> int:
	var look := int(Prefs.get_value("look", 0))
	return look if look >= 0 and look < COUNT and unlocked(look) else 0


static func unlocked(look: int) -> bool:
	return Adventure.total_stars() >= STARS_NEEDED[clampi(look, 0, COUNT - 1)]


## Dessine le chapeau look sur un casque dont le sommet est en top (centre horizontal), pour une case de
## s pixels. facing : direction du mineur (le chapeau suit le profil).
static func draw(ci: CanvasItem, look: int, top: Vector2, s: float, facing: int = Cell.Dir.DOWN, alpha := 1.0) -> void:
	var k := s / 64.0
	var side := 0.0
	if facing == Cell.Dir.LEFT:
		side = -1.0
	elif facing == Cell.Dir.RIGHT:
		side = 1.0
	var outline := Color(0.12, 0.06, 0.04, alpha)
	match look:
		1:   # hélice qui tourne
			ci.draw_line(top + Vector2(0, 6) * k, top + Vector2(0, -10) * k, Color(0.2, 0.2, 0.25, alpha), 3 * k)
			var spin := Time.get_ticks_msec() / 1000.0 * 12.0
			var span := absf(cos(spin)) * 20.0 + 4.0
			for sx in [-1.0, 1.0]:
				var tip: Vector2 = top + Vector2(sx * span, -11) * k
				ci.draw_colored_polygon(PackedVector2Array([top + Vector2(0, -13) * k, tip + Vector2(0, -3) * k,
					tip + Vector2(0, 3) * k, top + Vector2(0, -9) * k]),
					Color(1.0, 0.3, 0.3, alpha) if sx < 0 else Color(1.0, 0.85, 0.2, alpha))
			ci.draw_circle(top + Vector2(0, -11) * k, 3.5 * k, Color(0.3, 0.6, 1.0, alpha))
		2:   # plume
			var base := top + Vector2(6 - side * 6, 2) * k
			var tip := base + Vector2(14 - side * 14, -30) * k
			var pts := PackedVector2Array()
			for i in 9:
				var f := i / 8.0
				pts.append(base.lerp(tip, f) + Vector2(sin(f * PI) * 7, 0) * k)
			for i in range(8, -1, -1):
				var f := i / 8.0
				pts.append(base.lerp(tip, f) - Vector2(sin(f * PI) * 7, 0) * k)
			ci.draw_colored_polygon(pts, Color(0.2, 0.85, 0.55, alpha))
			ci.draw_polyline(pts, outline, 1.5 * k)
			ci.draw_line(base, tip, Color(0.95, 1, 0.9, alpha), 2 * k)
		3:   # chapeau d'explorateur
			var brim := PackedVector2Array()
			for i in 17:
				var a := TAU * i / 16.0
				brim.append(top + Vector2(cos(a) * 32, 8 + sin(a) * 7) * k)
			ci.draw_colored_polygon(brim, Color(0.78, 0.62, 0.36, alpha))
			ci.draw_polyline(brim, outline, 2 * k)
			var crown := PackedVector2Array([top + Vector2(-18, 8) * k, top + Vector2(-15, -10) * k,
				top + Vector2(15, -10) * k, top + Vector2(18, 8) * k])
			ci.draw_colored_polygon(crown, Color(0.85, 0.7, 0.42, alpha))
			ci.draw_rect(Rect2(top + Vector2(-17, 1) * k, Vector2(34, 6) * k), Color(0.45, 0.27, 0.12, alpha))
			crown.append(crown[0])
			ci.draw_polyline(crown, outline, 2 * k)
		4:   # antennes à boules lumineuses
			for sx in [-1.0, 1.0]:
				var a := top + Vector2(sx * 8, 4) * k
				var b := top + Vector2(sx * 16 + side * 4, -22) * k
				ci.draw_line(a, b, Color(0.15, 0.15, 0.2, alpha), 3 * k)
				ci.draw_circle(b, 6 * k, Color(1.0, 0.45, 0.85, alpha))
				ci.draw_circle(b + Vector2(-2, -2) * k, 2 * k, Color(1, 1, 1, alpha))
		5:   # couronne
			var pts := PackedVector2Array([top + Vector2(-17, 8) * k, top + Vector2(-19, -12) * k,
				top + Vector2(-8, -2) * k, top + Vector2(0, -18) * k, top + Vector2(8, -2) * k,
				top + Vector2(19, -12) * k, top + Vector2(17, 8) * k])
			ci.draw_colored_polygon(pts, Color(1.0, 0.8, 0.15, alpha))
			pts.append(pts[0])
			ci.draw_polyline(pts, Color(0.55, 0.3, 0.02, alpha), 2.5 * k)
			ci.draw_circle(top + Vector2(0, 2) * k, 3.5 * k, Color(0.9, 0.1, 0.2, alpha))
		6:   # auréole de cristaux qui tourne
			var t := Time.get_ticks_msec() / 1000.0
			ci.draw_arc(top + Vector2(0, -8) * k, 22 * k, 0, TAU, 32, Color(0.6, 0.9, 1.0, 0.35 * alpha), 3 * k)
			var cols := [Color(0.3, 0.6, 1.0), Color(0.3, 0.95, 0.5), Color(0.75, 0.4, 1.0), Color(1.0, 0.3, 0.35),
				Color(1.0, 0.85, 0.2)]
			for i in 5:
				var a := t * 2.0 + TAU * i / 5.0
				var c := top + Vector2(cos(a) * 22, -8 + sin(a) * 6) * k
				var r := 5 * k
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.3), c + Vector2(r, 0),
					c + Vector2(0, r * 1.3), c + Vector2(-r, 0)]), Color(cols[i], alpha))
