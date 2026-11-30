class_name Haptics
extends RefCounted
## Vibrations (phase 7) : courtes impulsions sur téléphone, selon le réglage « Vibrations ».
## Sans effet sur PC. Sur Android, l'export doit déclarer la permission VIBRATE (export_presets.cfg).

const TAP := 12          ## appui sur un bouton d'action
const COLLECT := 18      ## cristal ramassé
const SECURE := 45       ## butin sécurisé
const EXPLOSION := 70    ## dynamite qui explose près du joueur
const DEATH := 160       ## le joueur meurt

## Dernière impulsion demandée (ms), pour les tests et le PC (où rien ne vibre).
static var last_pulse := 0


static func pulse(ms: int, amplitude: float = -1.0) -> void:
	if not bool(Settings.get_value("vibration")):
		return
	last_pulse = ms
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, amplitude)
