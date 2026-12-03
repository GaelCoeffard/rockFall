class_name TabbedPanel
extends Container
## Panneau de pierre avec un onglet titre posé à cheval sur son bord supérieur (page d'accueil).
## Enfants : le premier est l'onglet, le second le panneau (PanelContainer).

var tab: Control
var panel: Control


func _init(p_tab: Control, p_panel: Control) -> void:
	tab = p_tab
	panel = p_panel
	add_child(panel)
	add_child(tab)


func _get_minimum_size() -> Vector2:
	var t := tab.get_combined_minimum_size()
	var p := panel.get_combined_minimum_size()
	return Vector2(maxf(t.x, p.x), p.y + t.y * 0.5)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		var t := tab.get_combined_minimum_size()
		fit_child_in_rect(panel, Rect2(0, t.y * 0.5, size.x, size.y - t.y * 0.5))
		fit_child_in_rect(tab, Rect2((size.x - t.x) * 0.5, 0, t.x, t.y))
