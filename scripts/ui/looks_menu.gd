class_name LooksMenu
extends Control
## « Mon mineur » (personnalisation, phase 8) : choix de la tenue (MinerSkins, Prefs « skin ») et du chapeau,
## débloqué par les étoiles de l'Aventure. Aperçu animé du mineur P1 ; le chapeau est enregistré (Prefs « look »)
## et vu en ligne. La tenue n'est pour l'instant montrée qu'en local (pas encore transmise en ligne).

signal back_requested

var _look := 0
var _skin := 0
var _skin_label: Label
var _preview: Control
var _caption: Label
var _choose: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_look = Looks.selected()
	_skin = MinerSkins.selected()
	UiKit.background(self)
	var box := UiKit.column(self, 18)
	box.add_child(UiKit.title("Mon mineur", 60))
	var stars := UiKit.label("★ %d étoiles gagnées dans l'Aventure" % Adventure.total_stars(), 28, UiKit.ACCENT)
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(stars)
	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(0, 420)
	_preview.draw.connect(_draw_preview)
	box.add_child(_preview)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 14)
	var sprev := UiKit.button("<")
	sprev.custom_minimum_size = Vector2(110, 96)
	sprev.pressed.connect(func() -> void: _set_skin(posmod(_skin - 1, MinerSkins.SKINS.size())))
	srow.add_child(sprev)
	_skin_label = UiKit.label("", 32, Color.WHITE)
	_skin_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	srow.add_child(_skin_label)
	var snext := UiKit.button(">")
	snext.custom_minimum_size = Vector2(110, 96)
	snext.pressed.connect(func() -> void: _set_skin(posmod(_skin + 1, MinerSkins.SKINS.size())))
	srow.add_child(snext)
	box.add_child(srow)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var prev := UiKit.button("<")
	prev.custom_minimum_size = Vector2(110, 96)
	prev.pressed.connect(func() -> void: _show(posmod(_look - 1, Looks.COUNT)))
	row.add_child(prev)
	_caption = UiKit.label("", 32, UiKit.ACCENT)
	_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_caption)
	var next := UiKit.button(">")
	next.custom_minimum_size = Vector2(110, 96)
	next.pressed.connect(func() -> void: _show(posmod(_look + 1, Looks.COUNT)))
	row.add_child(next)
	box.add_child(row)
	_choose = UiKit.button("Choisir", true)
	_choose.pressed.connect(func() -> void:
		Prefs.set_value("look", _look)
		_show(_look))
	box.add_child(_choose)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(filler)
	var back := UiKit.button("Retour")
	back.pressed.connect(func() -> void: back_requested.emit())
	box.add_child(back)
	_set_skin(_skin)
	_show(_look)


## Tenue : enregistrée tout de suite (toutes sont libres).
func _set_skin(skin: int) -> void:
	_skin = skin
	Prefs.set_value("skin", skin)
	_skin_label.text = "Tenue : %s" % MinerSkins.SKINS[skin].name
	if _caption != null:
		_show(_look)


func _process(_delta: float) -> void:
	_preview.queue_redraw()


func _show(look: int) -> void:
	_look = look
	var open := Looks.unlocked(look)
	var current := Looks.selected() == look
	_caption.text = Looks.NAMES[look] if open else "%s\n(%d étoiles)" % [Looks.NAMES[look], Looks.STARS_NEEDED[look]]
	if not MinerSkins.allows_hats(_skin) and look > 0:
		_caption.text += "\n(pas avec cette tenue)"
	_choose.disabled = not open or current
	_choose.text = "Choisi" if current else ("Choisir" if open else "Verrouillé")


func _draw_preview() -> void:
	var s := 300.0
	var c := Vector2(_preview.size.x * 0.5, _preview.size.y * 0.58)
	_preview.draw_circle(c, s * 0.62, Color(0.2, 0.7, 1.0, 0.12))
	var frame := int(Time.get_ticks_msec() / 160.0) % 4
	var size := s * 1.2
	var tint := Color.WHITE if Looks.unlocked(_look) else Color(0.35, 0.35, 0.4)
	MinerSkins.draw(_preview, MinerSkins.skin_texture(0, _skin), frame, 0, c + Vector2(0, -s * 0.08), size, tint)
	if MinerSkins.allows_hats(_skin):
		Looks.draw(_preview, _look, c + Vector2(0, -s * 0.6 - MinerSkins.hat_lift(size)), s, Cell.Dir.DOWN, 1.0 if Looks.unlocked(_look) else 0.4)
