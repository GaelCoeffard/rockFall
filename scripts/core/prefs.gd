class_name Prefs
extends RefCounted
## Préférences du joueur enregistrées sur l'appareil (user://prefs.cfg) : pseudo, derniers réglages hors ligne.

const PATH := "user://prefs.cfg"


static func get_value(key: String, default: Variant) -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return default
	return cfg.get_value("prefs", key, default)


static func set_value(key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("prefs", key, value)
	cfg.save(PATH)
