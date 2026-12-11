class_name HudBar
extends Control
## Bandeau du haut pendant la partie, d'après la maquette (phase 6) :
## butin transporté et sécurisé du joueur suivi, chronomètre, puis une carte par mineur dans l'ordre du classement
## (visage à sa couleur, rang, butin, score sécurisé ; couronne pour le premier).
## Tout est dessiné en code ; update() est appelé à chaque image par GameScreen.

const HEIGHT := 214.0
const ORDINALS := ["1er", "2e", "3e", "4e"]   ## traduits à l'affichage (voir _i18n)

var sim: GameSimulation
var focus: Miner
var _ranking: Array = []
var _art: ArtSet
var right_reserve := 0.0   ## place laissée à droite de la 1re ligne (bouton pause de GameScreen)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art = ArtSet.get_set()


func update(p_sim: GameSimulation, p_focus: Miner) -> void:
	sim = p_sim
	focus = p_focus
	_ranking = sim.mode.ranking(sim) if sim != null else []
	queue_redraw()


func _text(pos: Vector2, text: String, fs: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var font := UiKit.bold()
	draw_string_outline(font, pos, text, align, width, fs, 8, Color(0.05, 0.03, 0.06))
	draw_string(font, pos, text, align, width, fs, col)


func _pill(r: Rect2, border: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.03, 0.07, 0.9)
	sb.border_color = Color(border, 0.9)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(r.size.y * 0.5))
	draw_style_box(sb, r)


static func lock_icon(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_arc(c + Vector2(0, -s * 0.12), s * 0.26, PI, TAU, 16, col.darkened(0.2), s * 0.12)
	var body := Rect2(c + Vector2(-s * 0.4, -s * 0.12), Vector2(s * 0.8, s * 0.6))
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(s * 0.12))
	sb.border_color = col.darkened(0.45)
	sb.set_border_width_all(maxi(2, int(s * 0.06)))
	ci.draw_style_box(sb, body)
	ci.draw_circle(c + Vector2(0, s * 0.12), s * 0.08, col.darkened(0.6))


static func clock_icon(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_arc(c, s * 0.4, 0, TAU, 24, col, s * 0.1, true)
	ci.draw_rect(Rect2(c + Vector2(-s * 0.1, -s * 0.62), Vector2(s * 0.2, s * 0.14)), col)
	ci.draw_line(c, c + Vector2(0, -s * 0.26), col, s * 0.08)
	ci.draw_line(c, c + Vector2(s * 0.18, 0), col, s * 0.08)


func _gem(c: Vector2, s: float) -> void:
	draw_texture_rect_region(_art.crystals[Cell.Obj.SAPPHIRE], Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), ArtSet.region(0))


func _draw() -> void:
	var w := size.x
	# fond : bandeau sombre qui se fond dans la grotte
	draw_rect(Rect2(0, 0, w, HEIGHT - 24), Color(0.03, 0.02, 0.05, 0.88))
	for k in 24:
		draw_rect(Rect2(0, HEIGHT - 24 + k, w, 1), Color(0.03, 0.02, 0.05, 0.88 * (1.0 - k / 24.0)))
	if sim == null or focus == null:
		return
	# Ligne 1 : butin et score sécurisé du joueur suivi, chronomètre
	var pill := Rect2(14, 12, w * 0.5 - 24, 62)
	_pill(pill, Color(0.3, 0.7, 1.0))
	_gem(pill.position + Vector2(36, 31), 46)
	_text(pill.position + Vector2(64, 44), str(focus.carried), 34, Color.WHITE)
	lock_icon(self, pill.position + Vector2(pill.size.x * 0.55, 30), 40, Color(0.55, 0.85, 0.25))
	_text(pill.position + Vector2(pill.size.x * 0.55 + 26, 44), str(focus.secured), 34, Color.WHITE)
	@warning_ignore("integer_division")
	var seconds := (sim.mode.remaining_ticks(sim) + GameConfig.TICK_RATE - 1) / GameConfig.TICK_RATE
	var urgent := seconds <= 30
	var tp := Rect2(w * 0.5 + 10, 12, w * 0.5 - 24 - right_reserve, 62)
	_pill(tp, Color(1, 0.35, 0.3) if urgent else Color(0.3, 0.7, 1.0))
	clock_icon(self, tp.position + Vector2(40, 33), 44, Color(1, 0.45, 0.35) if urgent else Color(0.45, 0.85, 1.0))
	@warning_ignore("integer_division")
	_text(tp.position + Vector2(72, 46), "%02d:%02d" % [seconds / 60, seconds % 60], 40,
		Color(1, 0.5, 0.4) if urgent else Color.WHITE)
	if not focus.alive:
		_text(tp.position + Vector2(tp.size.x - 18, 44), "…", 34, Color(1, 0.6, 0.5), HORIZONTAL_ALIGNMENT_RIGHT)
	# Ligne 2 : cartes du classement
	var n := maxi(1, _ranking.size())
	var gap := 10.0
	var cw := minf((w - 28 - gap * (n - 1)) / n, 220.0)
	var x0 := (w - (cw * n + gap * (n - 1))) * 0.5
	for i in _ranking.size():
		var m: Miner = _ranking[i]
		var col: Color = GameConfig.PLAYER_COLORS[m.slot % GameConfig.PLAYER_COLORS.size()]
		var r := Rect2(x0 + i * (cw + gap), 92, cw, 100)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.04, 0.08, 0.92)
		sb.border_color = col
		sb.set_border_width_all(4 if m == focus else 2)
		sb.set_corner_radius_all(16)
		sb.shadow_color = Color(col, 0.45 if m == focus else 0.2)
		sb.shadow_size = 8
		draw_style_box(sb, r)
		var face := Rect2(r.position + Vector2(6, 8), Vector2(52, 52))
		draw_texture_rect_region(MinerSkins.miner_texture(m.slot, m.id), face, MinerSkins.region_from_old(Rect2(26, 6, 76, 76)),
			Color(1, 1, 1, 1.0 if m.alive and not m.left else 0.4))
		_text(r.position + Vector2(64, 34), Lang.t(ORDINALS[mini(i, 3)]), 26, Color.WHITE)
		_text(r.position + Vector2(64, 34), "P%d" % (m.slot + 1), 26, col, HORIZONTAL_ALIGNMENT_RIGHT,
			r.size.x - 74)
		var y := r.position.y + 84
		_gem(Vector2(r.position.x + 20, y - 10), 26)
		_text(Vector2(r.position.x + 34, y), str(m.carried), 26, Color.WHITE)
		lock_icon(self, Vector2(r.position.x + r.size.x * 0.56, y - 12), 24, Color(0.55, 0.85, 0.25))
		_text(Vector2(r.position.x + r.size.x * 0.56 + 16, y), str(m.secured), 26, Color.WHITE)
		if i == 0 and m.secured > 0:
			_crown(Vector2(r.end.x - 26, r.position.y + 4))
		if m.out:
			_text(r.position + Vector2(0, 64), Lang.t("ÉLIMINÉ"), 22, Color(1, 0.4, 0.35), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	# Ligne 3 (phase 8) : objectif du mode (quota, vies, sortie…)
	# (Aventure, porte ouverte : étoiles du seuil des 3 étoiles devant le compteur)
	var goal := sim.mode.objective_text(sim, focus)
	if goal != "":
		var font := UiKit.bold()
		var stars: Array = sim.mode.objective_stars(sim, focus)
		var sw := 0.0 if stars.is_empty() else int(stars[1]) * 26.0 + 8.0
		var tw := font.get_string_size(goal, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var gr := Rect2((w - tw - sw) * 0.5 - 20, HEIGHT - 16, tw + sw + 40, 38)
		var reached := not stars.is_empty() and int(stars[0]) > 0
		_pill(gr, Color(1.0, 0.8, 0.15) if reached else (Color(0.55, 0.85, 0.3) if sim.exit_open else UiKit.ACCENT))
		for i in (0 if stars.is_empty() else int(stars[1])):
			StarRow.draw_star(self, Vector2(gr.position.x + 32 + i * 26, gr.position.y + 19), 12, reached)
		_text(Vector2(gr.position.x + 20 + sw, gr.position.y + 28), goal, 24,
			Color(1.0, 0.88, 0.4) if reached else Color.WHITE)


func _crown(c: Vector2) -> void:
	var pts := PackedVector2Array([c + Vector2(-20, 10), c + Vector2(-22, -12), c + Vector2(-10, -2), c + Vector2(0, -18),
		c + Vector2(10, -2), c + Vector2(22, -12), c + Vector2(20, 10)])
	draw_colored_polygon(pts, Color(1.0, 0.78, 0.15))
	pts.append(pts[0])
	draw_polyline(pts, Color(0.55, 0.3, 0.02), 3)


## Rangs (ORDINALS), pour l'outil d'extraction (tools/i18n_extract.gd).
static func _i18n() -> void:
	Lang.mark("1er")
	Lang.mark("2e")
	Lang.mark("3e")
	Lang.mark("4e")
