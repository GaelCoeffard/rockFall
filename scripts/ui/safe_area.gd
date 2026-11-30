class_name SafeArea
extends RefCounted
## Zones sûres (phase 7) : marges à laisser autour de l'écran pour les encoches, les coins arrondis et la
## barre de gestes, en pixels de l'interface (après la mise à l'échelle canvas_items / expand).
## Sur PC, ou sur un téléphone sans encoche, toutes les marges sont nulles.

## Marges forcées pour essayer sur PC (gauche, haut, droite, bas, en pixels de l'interface) ;
## Rect2() = celles de l'appareil. Aussi réglable en ligne de commande : -- --safe-area=0,90,0,60
static var debug_insets := Rect2()
static var _parsed_args := false


## Marges : x = gauche, y = haut, width = droite, height = bas.
static func insets(viewport: Viewport) -> Rect2:
	if not _parsed_args:
		_parsed_args = true
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--safe-area="):
				var v := arg.trim_prefix("--safe-area=").split(",")
				if v.size() == 4:
					debug_insets = Rect2(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
	if debug_insets != Rect2():
		return debug_insets
	if not OS.has_feature("mobile"):
		return Rect2()
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if win.x <= 0 or win.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return Rect2()
	var vis := viewport.get_visible_rect().size
	var k := vis / win
	var left := maxf(0.0, safe.position.x) * k.x
	var top := maxf(0.0, safe.position.y) * k.y
	var right := maxf(0.0, win.x - safe.end.x) * k.x
	var bottom := maxf(0.0, win.y - safe.end.y) * k.y
	return Rect2(left, top, right, bottom)
