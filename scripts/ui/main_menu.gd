class_name MainMenu
extends Control
## Menu principal provisoire (CdC §18) : logo, pseudo, salons (phase 4), hors ligne, réglages, version.

signal offline_requested


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiKit.background(self)
	var box := UiKit.column(self, 26)
	box.add_child(UiKit.title("RockFall", 96))
	var sub := UiKit.label("Ruée vers les cristaux", 32)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	box.add_child(_spacer(40))
	box.add_child(UiKit.label("Pseudo", 28))
	var name_edit := LineEdit.new()
	name_edit.text = str(Prefs.get_value("name", "Mineur"))
	name_edit.max_length = 16
	name_edit.custom_minimum_size = Vector2(0, 80)
	name_edit.add_theme_font_size_override("font_size", 34)
	name_edit.text_changed.connect(func(t: String) -> void: Prefs.set_value("name", t.strip_edges()))
	box.add_child(name_edit)
	box.add_child(_spacer(20))
	var offline := UiKit.button("Hors ligne", true)
	offline.pressed.connect(func() -> void: offline_requested.emit())
	box.add_child(offline)
	for text in ["Créer un salon", "Rejoindre par code", "Aventure solo", "Réglages"]:
		var b := UiKit.button(text)
		b.disabled = true
		b.tooltip_text = "Bientôt disponible"
		box.add_child(b)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(filler)
	var version := UiKit.label("version %s — en ligne à venir (phase 4)" % ProjectSettings.get_setting("application/config/version"), 22, Color(0.7, 0.65, 0.6))
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(version)


func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
