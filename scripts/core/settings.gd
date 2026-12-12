class_name Settings
extends RefCounted
## Réglages du joueur (phase 7), enregistrés avec les préférences (user://prefs.cfg) :
## son, commandes tactiles, vibrations, affichage et performances.
## Settings.apply() les applique au moteur (images/s, volumes des bus) ; à appeler au démarrage et à chaque
## changement. Les autres réglages sont lus par les écrans qui en ont besoin (GameScreen, TouchPad…).

const DEFAULTS := {
	"music_volume": 80,       ## %, bus Music
	"sfx_volume": 100,        ## %, bus SFX et UI
	"vibration": true,        ## retours haptiques (Haptics)
	"controls_scale": 70,     ## %, taille du pavé et des boutons
	"left_handed": false,     ## pavé à droite, boutons à gauche
	"floating_pad": true,     ## le pavé apparaît là où le pouce se pose (n'importe où)
	"controls_opacity": 100,  ## %, transparence du pavé (les boutons restent opaques)
	"fps": 60,                ## 60 ou 30 (économie de batterie, petits téléphones)
	"camera_cells": GameConfig.CAMERA_WIDTH_CELLS,   ## cases visibles en largeur : 9, 11 ou 13 (CdC §16)
	"lights": true,           ## éclairage 2D (LightRig) : à couper sur un téléphone peu puissant
	"show_fps": false,        ## compteur de performances en partie (profilage)
	"language": "",           ## "fr", "en" ou vide = langue du système (Lang)
}


static func get_value(key: String) -> Variant:
	return Prefs.get_value("set_" + key, DEFAULTS[key])


static func set_value(key: String, value: Variant) -> void:
	Prefs.set_value("set_" + key, value)
	apply()


static func reset() -> void:
	for key: String in DEFAULTS:
		if key == "language":   # « Par défaut » ne change pas la langue choisie
			continue
		Prefs.set_value("set_" + key, DEFAULTS[key])
	apply()


static func controls_scale() -> float:
	return clampf(float(get_value("controls_scale")) / 100.0, 0.6, 1.6)


static func controls_opacity() -> float:
	return clampf(float(get_value("controls_opacity")) / 100.0, 0.3, 1.0)


static func camera_cells() -> int:
	return clampi(int(get_value("camera_cells")), 7, 15)


## Applique au moteur ce qui en dépend. Jamais appelé sur le serveur dédié (qui fixe ses propres images/s).
static func apply() -> void:
	Lang.apply()
	var fps := int(get_value("fps"))
	Engine.max_fps = 30 if fps == 30 else 60
	_bus_volume("Music", int(get_value("music_volume")))
	_bus_volume("SFX", int(get_value("sfx_volume")))
	_bus_volume("UI", int(get_value("sfx_volume")))


static func _bus_volume(bus_name: String, percent: int) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, percent <= 0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(percent / 100.0, 0.001, 1.0)))
