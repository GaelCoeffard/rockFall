class_name UnlockAnnounce
extends Control
## Annonce d'une tenue ou d'un couvre-chef débloqué (09/12), affichée par GameScreen sur l'écran de fin d'un
## niveau solo : le personnage du joueur (son genre) tourne sur lui-même en marchant, vêtu du nouvel élément,
## devant des rayons dorés. « Porter » l'équipe tout de suite, « Continuer » passe à l'annonce suivante ou
## referme. items : liste de MinerSkins.new_unlocks().

signal finished

const WIDTH := 600.0
const STAGE := Vector2(320, 330)
const TURN := [0, 2, 3, 1]   ## lignes de la planche : face, droite, dos, gauche
const TURN_TIME := 1.4
const WALK_FPS := 7.0

var _items: Array
var _index := 0
var _col: VBoxContainer
var _stage: Control
var _look := 0
var _time := 0.0


func _init(items: Array) -> void:
	name = "UnlockAnnounce"
	_items = items
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.04, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_col = VBoxContainer.new()
	_col.custom_minimum_size.x = WIDTH
	_col.add_theme_constant_override("separation", 0)
	center.add_child(_col)
	resized.connect(func() -> void: _col.custom_minimum_size.x = minf(WIDTH, size.x - HomeKit.SIDE * 2))


func _ready() -> void:
	_show_item()


func _process(delta: float) -> void:
	_time += delta
	if _stage != null:
		_stage.queue_redraw()


func _show_item() -> void:
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	var item: Dictionary = _items[_index]
	var costume: bool = item.kind == "costume"
	var entry: Dictionary = (MinerSkins.COSTUMES if costume else MinerSkins.HELMETS)[int(item.index)]
	_look = look_for(item)
	_time = 0.0

	var plate := HomeKit.title_plate(Lang.t("Nouvelle tenue !") if costume else Lang.t("Nouveau chapeau !"))
	plate.z_index = 1
	_col.add_child(plate)
	plate.add_theme_constant_override("margin_bottom", -26)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	var panel := HomeKit.stone_panel(box, 40)
	_col.add_child(panel)
	_stage = Control.new()
	_stage.custom_minimum_size = STAGE
	_stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.draw.connect(_draw_stage)
	box.add_child(_stage)
	var t := HomeKit.text(Lang.t(str(entry.name)), 44, HomeKit.VALUE)
	t.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.02))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var why := HomeKit.text(reason_text(MinerSkins.unlock_of("costume" if costume else "helmet", int(item.index))), 26, Color(0.85, 0.83, 0.92))
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(why)
	if _items.size() > 1:
		var n := HomeKit.text("%d / %d" % [_index + 1, _items.size()], 22, Color(0.6, 0.58, 0.68))
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(n)
	box.add_child(HomeKit.separator())
	var wear := _button(Lang.t("Porter"), BevelStyle.Kind.GREEN)
	wear.name = "Wear"
	wear.pressed.connect(func() -> void:
		equip(item)
		_next())
	box.add_child(wear)
	var later := _button(Lang.t("Continuer"), BevelStyle.Kind.STONE)
	later.name = "Continue"
	later.pressed.connect(_next)
	box.add_child(later)
	if not DisplayServer.is_touchscreen_available():
		wear.grab_focus.call_deferred()
	# Apparition : le panneau grossit depuis le centre.
	_col.pivot_offset = Vector2(_col.custom_minimum_size.x * 0.5, 300)
	_col.scale = Vector2(0.6, 0.6)
	_col.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_col, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_col, "modulate:a", 1.0, 0.2)
	SfxPlayer.play("collect_big")


func _button(t: String, kind: BevelStyle.Kind) -> Button:
	var b := HomeKit.button(t, kind, 80)
	b.add_theme_font_size_override("font_size", 34)
	return b


func _next() -> void:
	_index += 1
	if _index < _items.size():
		_show_item()
		return
	finished.emit()
	queue_free()


## Rayons dorés tournants, halo, puis le personnage qui marche en tournant sur lui-même.
func _draw_stage() -> void:
	var c := STAGE * 0.5 + Vector2(0, -6)
	var rays := 14
	var spin := _time * 0.35
	for i in rays:
		var a := spin + TAU * i / rays
		var w := 0.09
		var r := STAGE.y * 0.62
		_stage.draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - w) * r,
			c + Vector2.from_angle(a + w) * r]), Color(1.0, 0.8, 0.25, 0.16))
	for i in 6:
		_stage.draw_circle(c, 130.0 - i * 18.0, Color(1.0, 0.75, 0.3, 0.05))
	var sparkle := 8
	for i in sparkle:
		var a := -_time * 0.6 + TAU * i / sparkle
		var p := c + Vector2.from_angle(a) * (118.0 + 10.0 * sin(_time * 3.0 + i))
		var s := 5.0 + 3.0 * sin(_time * 5.0 + i * 1.7)
		StarRow.draw_star(_stage, p, s, true)
	var row: int = TURN[int(_time / TURN_TIME) % TURN.size()]
	var col := int(_time * WALK_FPS) % 4
	var size := 250.0
	var feet := Vector2(c.x, STAGE.y - 18.0)
	_stage.draw_set_transform(Vector2.ZERO)
	# ombre au sol
	_stage.draw_set_transform(feet, 0.0, Vector2(1.0, 0.28))
	_stage.draw_circle(Vector2.ZERO, 62.0, Color(0, 0, 0, 0.35))
	_stage.draw_set_transform(Vector2.ZERO)
	var center := feet - Vector2(0, size * (MinerSkins.OLD_FEET / 128.0 - 0.5))
	MinerSkins.draw(_stage, MinerSkins.skin_texture(MinerSkins.SOLO, _look), col, row, center, size)


## Tenue montrée pour l'élément : la nouvelle tenue avec le couvre-chef porté, ou le nouveau couvre-chef avec
## la tenue portée (le mineur si c'est une tenue complète) ; toujours avec le corps du joueur.
static func look_for(item: Dictionary) -> int:
	var body := MinerSkins.selected_body()
	if item.kind == "costume":
		return MinerSkins.code(int(item.index), MinerSkins.selected_helmet(), body)
	var c := MinerSkins.selected_costume()
	if MinerSkins.COSTUMES[c].get("full", false):
		c = 0
	return MinerSkins.code(c, int(item.index), body)


## Équipe l'élément (Prefs « costume » / « helmet ») ; un couvre-chef enlève une tenue complète.
static func equip(item: Dictionary) -> void:
	var look := look_for(item)
	Prefs.set_value("costume", MinerSkins.costume_of(look))
	if not MinerSkins.COSTUMES[MinerSkins.costume_of(look)].get("full", false):
		Prefs.set_value("helmet", MinerSkins.helmet_of(look))


## Ce qui a débloqué l'élément, en clair.
static func reason_text(u: Array) -> String:
	if u.is_empty():
		return ""
	match str(u[0]):
		"tuto":
			return Lang.t("Tutoriel terminé : bravo !")
		"stars":
			return Lang.t("%d étoiles gagnées dans l'Aventure : bravo !") % int(u[1])
		"levels":
			return Lang.t("%d niveaux de l'Aventure terminés : bravo !") % int(u[1])
	return MinerSkins.unlock_text(u)
