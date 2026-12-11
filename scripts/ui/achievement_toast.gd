class_name AchievementToast
extends CanvasLayer
## Notification discrète d'un succès débloqué (07/12) : un bandeau glisse du haut de l'écran, reste quelques
## secondes puis repart. Créé une fois par Main, au-dessus de tous les écrans (menus et parties) ; il lit la file
## Achievements.pending et montre les succès un par un. Ne capte aucun toucher.

const SHOW_TIME := 2.8
const HEIGHT := 112.0

var _panel: PanelContainer
var _title: Label
var _head: Label   ## « Succès débloqué ! », remis à chaque affichage (la langue peut avoir changé)
var _medal: Control
var _busy := false


func _ready() -> void:
	layer = 90
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := HomeKit.inset(Color(0.1, 0.08, 0.14, 0.95), 18, 14)
	sb.border_color = Color(1.0, 0.72, 0.15)
	sb.set_border_width_all(4)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 14
	sb.content_margin_right = 22
	_panel.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	_panel.add_child(row)
	_medal = Control.new()
	_medal.custom_minimum_size = Vector2(92, 92)
	_medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_medal.draw.connect(func() -> void: draw_medal(_medal, _medal.size * 0.5, 40.0, true))
	row.add_child(_medal)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	_head = HomeKit.text(Lang.t("Succès débloqué !"), 24, HomeKit.VALUE)
	_head.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.02))
	col.add_child(_head)
	_title = HomeKit.text("", 34)
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(_title)
	_panel.visible = false
	add_child(_panel)


func _process(_delta: float) -> void:
	if _busy or Achievements.pending.is_empty():
		return
	_show(Achievements.pending.pop_front())


func _show(id: String) -> void:
	_busy = true
	_head.text = Lang.t("Succès débloqué !")
	_title.text = Achievements.title_of(id)
	var vp := get_viewport().get_visible_rect().size
	var inset := SafeArea.insets(get_viewport())
	var w := minf(640.0, vp.x - 40.0)
	_panel.size = Vector2(w, HEIGHT)
	var x := (vp.x - w) * 0.5
	var y := 16.0 + inset.position.y
	_panel.position = Vector2(x, -HEIGHT - 30.0)
	_panel.visible = true
	_medal.queue_redraw()
	SfxPlayer.play("collect_big")
	var tw := create_tween()
	tw.tween_property(_panel, "position:y", y, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(SHOW_TIME)
	tw.tween_property(_panel, "position:y", -HEIGHT - 30.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_panel.visible = false
		_busy = false)


## Médaille d'un succès : disque doré avec une étoile et deux rubans ; grise et cadenassée s'il est verrouillé.
static func draw_medal(ci: CanvasItem, c: Vector2, r: float, unlocked: bool) -> void:
	var ribbon := [Color(0.85, 0.2, 0.25), Color(0.2, 0.45, 0.9)] if unlocked else [Color(0.3, 0.28, 0.34), Color(0.36, 0.34, 0.4)]
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var top := c + Vector2(sx * r * 0.25, r * 0.4)
		ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-r * 0.28, 0), top + Vector2(r * 0.28, 0),
			top + Vector2(sx * r * 0.2 + r * 0.25, r * 0.95), top + Vector2(sx * r * 0.2, r * 0.75),
			top + Vector2(sx * r * 0.2 - r * 0.25, r * 0.95)]), ribbon[i])
	var rim := Color(1.0, 0.72, 0.15) if unlocked else Color(0.42, 0.4, 0.48)
	var face := Color(1.0, 0.85, 0.3) if unlocked else Color(0.22, 0.2, 0.27)
	ci.draw_circle(c, r, Color(0.35, 0.18, 0.02) if unlocked else Color(0.12, 0.11, 0.15))
	ci.draw_circle(c, r * 0.9, rim)
	ci.draw_circle(c, r * 0.72, face)
	if unlocked:
		ci.draw_arc(c, r * 0.6, PI * 1.1, PI * 1.6, 10, Color(1, 1, 0.85, 0.7), r * 0.08, true)
	StarRow.draw_star(ci, c, r * 0.48, unlocked)
	if not unlocked:
		ProfileMenu._draw_lock(ci, c + Vector2(r * 0.62, r * 0.55), r * 0.3)
