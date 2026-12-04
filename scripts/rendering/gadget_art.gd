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


## Caisse mystère : caisse de bois (comme les caisses de la phase 6) avec un « ? » doré. gadget > 0 : caisse à
## gadget imposé, même caisse avec l'icône du gadget à la place du « ? ».
static func crate(ci: CanvasItem, c: Vector2, s: float, gadget := 0) -> void:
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
	if gadget > 0:
		ci.draw_circle(c + Vector2(0, 6) * k, 40 * k, Color(0.12, 0.06, 0.16, 0.85))
		icon(ci, gadget, c + Vector2(0, 6) * k, 74 * k)
		return
	var font := UiKit.bold()
	var fs := int(76 * k)
	var w := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := c + Vector2(-w * 0.5, 30 * k)
	var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.006)
	ci.draw_string_outline(font, pos, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(10 * k), Color(0.3, 0.15, 0.02))
	ci.draw_string(font, pos, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.82, 0.2) * pulse)


## Sortie de l'Aventure : planches de Gaël (porte fermée qui rougeoie, porte ouverte à la flèche verte), 16 vignettes
## jouées en boucle à EXIT_FPS. art null (rendu provisoire) : porte de mine dessinée en code.
const EXIT_FPS := 10.0


static func exit_door(ci: CanvasItem, r: Rect2, open: bool, art: ArtSet = null) -> void:
	if art != null:
		var sheet := art.exit_open if open else art.exit_closed
		var frame := int(Time.get_ticks_msec() / 1000.0 * EXIT_FPS) % 16
		ci.draw_texture_rect_region(sheet, r, ArtSet.region(frame))
		return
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



## Mur magique : un mur standard sur lequel scintillent les planches de Gaël (16 vignettes chacune).
## frame : 0-15 = ArtSet.magic_sparkle (en sommeil), 16-31 = ArtSet.magic_active (actif), -1 = simple mur.
## art null (rendu provisoire) : mur dessiné par l'appelant, seules les étincelles sont ajoutées.
const MAGIC_ANIM_S := 16.0 / 12.0       ## durée d'une animation (12 vignettes/s)
const MAGIC_IDLE_PAUSE := Vector2(2.5, 7.5)   ## en sommeil : pause de 2,5 à 7,5 s selon la case
const MAGIC_SPEED_END := 4.0            ## actif : vitesse normale, accélérée vers la fin jusqu'à 4×


static func magic_wall(ci: CanvasItem, art: ArtSet, r: Rect2, cell: Vector2i, frame: int) -> void:
	if art != null:
		ci.draw_texture_rect_region(art.wall_16, r, ArtSet.region16(art.wall_16, cell, ArtSet.WALL_CELLS))
	if frame >= 0:
		var sets := ArtSet.get_set()
		var sheet := sets.magic_active if frame >= 16 else sets.magic_sparkle
		ci.draw_texture_rect_region(sheet, r, ArtSet.region(frame % 16))


## Vignette d'une case de mur magique (voir magic_wall), ou -1 pendant une pause.
## En sommeil (active_s < 0) : planche magic_sparkle, chaque case avec sa propre pause et son propre décalage.
## Actif depuis active_s secondes (sur total_s) : planche magic_active jouée en continu, toutes les cases ensemble,
## à vitesse normale puis de plus en plus vite vers la fin (vitesse 1 + (MAGIC_SPEED_END - 1) × u², u = active_s / total_s).
static func magic_frame(cell: Vector2i, now: float, active_s := -1.0, total_s := 30.0) -> int:
	if active_s < 0.0:
		var h := absi((cell.x * 73856093) ^ (cell.y * 19349663))
		var period := MAGIC_ANIM_S + lerpf(MAGIC_IDLE_PAUSE.x, MAGIC_IDLE_PAUSE.y, (h % 997) / 996.0)
		var phase := fposmod(now + period * ((h / 997) % 1009) / 1009.0, period)
		return int(phase / MAGIC_ANIM_S * 16.0) if phase < MAGIC_ANIM_S else -1
	var t := maxf(total_s, 1.0)
	var u := minf(active_s / t, 1.0)
	var progress := active_s + (MAGIC_SPEED_END - 1.0) * t * u * u * u / 3.0   # intégrale de la vitesse
	return 16 + int(fposmod(progress, MAGIC_ANIM_S) / MAGIC_ANIM_S * 16.0) % 16
