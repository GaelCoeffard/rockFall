class_name GadgetArt
extends RefCounted
## Dessins en code des éléments de la phase 8 (pas encore de planche) : icônes des gadgets spéciaux, caisse
## mystère, sortie de l'Aventure, taupe. Partagés par le rendu de la grotte et les boutons.

const COLORS := [Color.WHITE, Color(0.35, 0.8, 1.0), Color(1.0, 0.6, 0.2), Color(1.0, 0.3, 0.35), Color(0.75, 0.45, 1.0)]


static func color(g: int) -> Color:
	return COLORS[clampi(g, 0, COLORS.size() - 1)]


## Icône d'un gadget spécial (Cell.Gadget) centrée en c, de côté s.
static func icon(ci: CanvasItem, g: int, c: Vector2, s: float, alpha := 1.0) -> void:
	var k := s / 64.0
	var ink := Color(0.08, 0.05, 0.08, alpha)
	match g:
		Cell.Gadget.SHIELD:
			var pts := PackedVector2Array([c + Vector2(0, -26) * k, c + Vector2(22, -18) * k, c + Vector2(20, 6) * k,
				c + Vector2(0, 26) * k, c + Vector2(-20, 6) * k, c + Vector2(-22, -18) * k])
			ci.draw_colored_polygon(pts, Color(0.3, 0.7, 1.0, alpha))
			var inner := PackedVector2Array()
			for p in pts:
				inner.append(c + (p - c) * 0.6)
			ci.draw_colored_polygon(inner, Color(0.75, 0.92, 1.0, alpha))
			pts.append(pts[0])
			ci.draw_polyline(pts, ink, 3 * k)
		Cell.Gadget.DRILL:
			ci.draw_rect(Rect2(c + Vector2(-26, -10) * k, Vector2(18, 20) * k), Color(0.95, 0.55, 0.15, alpha))
			ci.draw_rect(Rect2(c + Vector2(-26, -10) * k, Vector2(18, 20) * k), ink, false, 3 * k)
			var cone := PackedVector2Array([c + Vector2(-8, -14) * k, c + Vector2(26, 0) * k, c + Vector2(-8, 14) * k])
			ci.draw_colored_polygon(cone, Color(0.75, 0.78, 0.85, alpha))
			for i in 3:
				var x := -2.0 + i * 8.0
				ci.draw_line(c + Vector2(x, -11 + i * 3.5) * k, c + Vector2(x + 6, 11 - i * 3.5) * k, Color(0.4, 0.42, 0.5, alpha), 2.5 * k)
			cone.append(cone[0])
			ci.draw_polyline(cone, ink, 3 * k)
		Cell.Gadget.MAGNET:
			ci.draw_arc(c + Vector2(0, -2) * k, 16 * k, 0, PI, 24, ink, 17 * k)
			ci.draw_arc(c + Vector2(0, -2) * k, 16 * k, 0, PI, 24, Color(0.9, 0.15, 0.2, alpha), 12 * k)
			for sx in [-1.0, 1.0]:
				ci.draw_rect(Rect2(c + Vector2(sx * 16 - 6, -18) * k, Vector2(12, 16) * k), Color(0.9, 0.15, 0.2, alpha))
				ci.draw_rect(Rect2(c + Vector2(sx * 16 - 6, -26) * k, Vector2(12, 9) * k), Color(0.85, 0.87, 0.92, alpha))
				ci.draw_rect(Rect2(c + Vector2(sx * 16 - 6, -26) * k, Vector2(12, 24) * k), ink, false, 2.5 * k)
		Cell.Gadget.TELEPORT:
			var t := Time.get_ticks_msec() / 1000.0
			for i in 3:
				var r := (24.0 - i * 7.0) * k
				ci.draw_arc(c, r, t * (2 + i) + i, t * (2 + i) + i + TAU * 0.7, 20, Color(0.75, 0.45, 1.0, alpha).lightened(i * 0.2), 4 * k)
			ci.draw_circle(c, 4 * k, Color(1, 0.9, 1, alpha))
		_:
			pass


## Caisse mystère : caisse de bois (comme les caisses de la phase 6) avec un « ? » doré.
static func crate(ci: CanvasItem, c: Vector2, s: float) -> void:
	var k := s / 128.0
	var r := Rect2(c + Vector2(-50, -42) * k, Vector2(100, 96) * k)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.45, 0.3, 0.55)
	sb.border_color = Color(0.2, 0.1, 0.25)
	sb.set_border_width_all(int(maxf(2.0, 5 * k)))
	sb.set_corner_radius_all(int(10 * k))
	ci.draw_style_box(sb, r)
	for yy in [-12.0, 20.0]:
		ci.draw_line(c + Vector2(-46, yy) * k, c + Vector2(46, yy) * k, Color(0.32, 0.2, 0.4), 4 * k)
	var font := UiKit.bold()
	var fs := int(76 * k)
	var w := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := c + Vector2(-w * 0.5, 30 * k)
	var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.006)
	ci.draw_string_outline(font, pos, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(10 * k), Color(0.3, 0.15, 0.02))
	ci.draw_string(font, pos, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.82, 0.2) * pulse)


## Sortie de l'Aventure : porte de mine fermée (planches) ou portail lumineux ouvert.
static func exit_door(ci: CanvasItem, r: Rect2, open: bool) -> void:
	var c := r.get_center()
	var s := r.size.x
	var frame := Color(0.42, 0.26, 0.12)
	ci.draw_rect(Rect2(r.position + Vector2(s * 0.08, s * 0.04), Vector2(s * 0.84, s * 0.92)), frame)
	var inner := Rect2(r.position + Vector2(s * 0.18, s * 0.14), Vector2(s * 0.64, s * 0.82))
	if open:
		var t := Time.get_ticks_msec() / 1000.0
		ci.draw_rect(inner, Color(0.15, 0.9, 0.6))
		for i in 4:
			var rr := s * (0.08 + 0.07 * fmod(t * 1.5 + i * 0.25, 1.0) * 4.0)
			ci.draw_arc(c + Vector2(0, s * 0.06), rr, 0, TAU, 24, Color(0.9, 1.0, 0.9, 0.8 - 0.18 * i), 3)
		ci.draw_circle(c + Vector2(0, s * 0.06), s * 0.12, Color(1, 1, 0.85))
	else:
		ci.draw_rect(inner, Color(0.16, 0.1, 0.08))
		for i in 3:
			var y := inner.position.y + inner.size.y * (0.2 + 0.3 * i)
			ci.draw_line(Vector2(inner.position.x - s * 0.06, y), Vector2(inner.end.x + s * 0.06, y + s * 0.06),
				Color(0.62, 0.42, 0.2), s * 0.1)
	ci.draw_rect(Rect2(r.position + Vector2(s * 0.08, s * 0.04), Vector2(s * 0.84, s * 0.92)), Color(0.2, 0.12, 0.05), false, 3)
	ci.draw_rect(Rect2(r.position + Vector2(s * 0.02, s * 0.0), Vector2(s * 0.96, s * 0.12)), Color(0.55, 0.36, 0.16))


## Taupe : corps brun, museau rose, grosses pattes ; tournée dans sa direction.
static func mole(ci: CanvasItem, p: Vector2, s: float, dir: int) -> void:
	var k := s / 64.0
	var face := Vector2(Cell.DIR_VECTORS[dir]) if dir != Cell.Dir.NONE else Vector2.RIGHT
	var body := Color(0.42, 0.3, 0.24)
	var t := Time.get_ticks_msec() * 0.015
	for sx in [-1.0, 1.0]:
		var paw: Vector2 = p + face * 12 * k + face.orthogonal() * sx * 14 * k + Vector2(0, sin(t + sx) * 2) * k
		ci.draw_circle(paw, 7 * k, Color(0.95, 0.7, 0.65))
	ci.draw_circle(p, 21 * k, body.darkened(0.35))
	ci.draw_circle(p, 19 * k, body)
	ci.draw_circle(p - face * 4 * k + Vector2(-4, -6) * k, 8 * k, body.lightened(0.15))
	var snout := p + face * 18 * k
	ci.draw_circle(snout, 7 * k, Color(1.0, 0.6, 0.7))
	ci.draw_circle(snout + face * 3 * k, 3 * k, Color(0.5, 0.15, 0.2))
	for sx in [-1.0, 1.0]:
		ci.draw_circle(p + face * 8 * k + face.orthogonal() * sx * 7 * k + Vector2(0, -3) * k, 2.2 * k, Color(0.05, 0.03, 0.03))


## Mur fissuré (destructible à la dynamite) : texture fissurée de Gaël (8 x 8 cases, raccordée au mur ordinaire),
## avec un fin cadre orange qui pulse doucement, pour le repérer d'un coup d'œil sur un petit écran.
static func cracked_wall(ci: CanvasItem, art: ArtSet, r: Rect2, cell: Vector2i) -> void:
	ci.draw_texture_rect_region(art.wall_cracked_16, r, ArtSet.region16(art.wall_cracked_16, cell, ArtSet.WALL_CELLS))
	var s := r.size.x
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.004 + r.position.x * 0.01)
	ci.draw_rect(r.grow(-s * 0.04), Color(1.0, 0.6, 0.15, 0.35 * pulse), false, s * 0.04)


## Mur magique : pierre bleu-violet gravée d'une rune (une des trois, selon la case).
## En sommeil : rune éteinte qui respire à peine. Actif : la pierre s'illumine, la rune brille en cyan et des
## étincelles descendent à travers le mur ; il clignote pendant ses 5 dernières secondes (secs_left).
## art null : rendu provisoire sans texture.
static func magic_wall(ci: CanvasItem, art: ArtSet, r: Rect2, cell: Vector2i, active: bool, secs_left := 0.0) -> void:
	var s := r.size.x
	var now := Time.get_ticks_msec() / 1000.0
	var h := absi((cell.x * 73856093) ^ (cell.y * 19349663))
	if art != null:
		ci.draw_texture_rect_region(art.wall_16, r, ArtSet.region16(art.wall_16, cell, ArtSet.WALL_CELLS),
			Color(0.62, 0.56, 1.0))
	else:
		ci.draw_rect(r, Color(0.3, 0.26, 0.52))
	ci.draw_rect(r, Color(0.22, 0.08, 0.45, 0.35))
	var c := r.get_center()
	var k := s / 64.0
	var glyph := _rune(h % 3, c, k)
	var frame_col := Color(0.55, 0.4, 0.95, 0.7)
	if not active:
		var breath := 0.45 + 0.1 * sin(now * 1.5 + h)
		for line in glyph:
			ci.draw_polyline(line, Color(0.08, 0.03, 0.15, 0.8), 6 * k)
			ci.draw_polyline(line, Color(0.7, 0.55, 1.0, breath), 3 * k)
	else:
		var on := 1.0
		if secs_left < 5.0:
			on = 0.35 + 0.65 * float(sin(now * (10.0 + (5.0 - secs_left) * 3.0)) > -0.3)
		var pulse := 0.5 + 0.5 * sin(now * 6.0 + (cell.x + cell.y) * 0.8)
		ci.draw_rect(r, Color(0.55, 0.3, 1.0, (0.25 + 0.2 * pulse) * on))
		for line in glyph:
			ci.draw_polyline(line, Color(0.45, 0.85, 1.0, 0.35 * on), 12 * k)
			ci.draw_polyline(line, Color(0.85, 1.0, 1.0, on), 4 * k)
		for n in 3:
			var f := fposmod(now * 0.9 + n / 3.0 + (h % 97) / 97.0, 1.0)
			var x := r.position.x + s * (0.2 + 0.6 * fposmod(n * 0.37 + (h % 13) / 13.0, 1.0))
			ci.draw_circle(Vector2(x, r.position.y + s * f), (3.5 - 2.0 * f) * k, Color(0.9, 0.95, 1.0, (1.0 - f) * on))
		frame_col = Color(0.6, 0.9, 1.0, (0.6 + 0.4 * pulse) * on)
	ci.draw_rect(r.grow(-s * 0.04), frame_col, false, s * 0.04)


## Tracés d'une rune (case de 64 px de référence, k = échelle) : flèches vers le bas, losange, cercle croisé.
static func _rune(kind: int, c: Vector2, k: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	match kind:
		0:
			for dy in [-10.0, 6.0]:
				out.append(PackedVector2Array([c + Vector2(-12, dy - 4) * k, c + Vector2(0, dy + 6) * k, c + Vector2(12, dy - 4) * k]))
		1:
			out.append(PackedVector2Array([c + Vector2(0, -16) * k, c + Vector2(11, 0) * k, c + Vector2(0, 16) * k,
				c + Vector2(-11, 0) * k, c + Vector2(0, -16) * k]))
			out.append(PackedVector2Array([c + Vector2(0, -22) * k, c + Vector2(0, 22) * k]))
		_:
			var ring := PackedVector2Array()
			for n in 17:
				ring.append(c + Vector2(cos(TAU * n / 16.0), sin(TAU * n / 16.0)) * 13.0 * k)
			out.append(ring)
			out.append(PackedVector2Array([c + Vector2(-18, 0) * k, c + Vector2(18, 0) * k]))
			out.append(PackedVector2Array([c + Vector2(0, -18) * k, c + Vector2(0, 18) * k]))
	return out
