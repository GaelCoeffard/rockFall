extends Control
## Écran provisoire de la phase 0 : vérifie que le projet se lance sur PC et sur Android.
## Sera remplacé par le menu principal (phase 3).


func _ready() -> void:
	var label := Label.new()
	label.text = "RockFall\nversion %s\n\nPhase 0 : socle du projet" % ProjectSettings.get_setting("application/config/version")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 40)
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(label)
