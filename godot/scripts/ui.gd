class_name UI
extends RefCounted
## Styles partagés de l'interface (couleurs, textes, boutons) : tous les menus
## ont la même allure, et le bouton sélectionné à la manette se voit bien.

const OCHRE := Color(0.93, 0.66, 0.3)
const PANEL := Color(0.05, 0.04, 0.03, 0.92)
const TEXT := Color(1, 1, 1, 0.92)
const MUTED := Color(1, 1, 1, 0.6)


static func label(text: String, font_size := 22, color := TEXT, outline := true) -> Label:
	var result := Label.new()
	result.text = text
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	if outline:
		result.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		result.add_theme_constant_override("outline_size", 6)
	return result


static func button(text: String, action: Callable, font_size := 24) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size = Vector2(0, 50)
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_stylebox_override("normal", box(Color(0.1, 0.08, 0.06, 0.85)))
	result.add_theme_stylebox_override("hover", box(Color(0.2, 0.14, 0.08, 0.95)))
	result.add_theme_stylebox_override("pressed", box(Color(0.3, 0.2, 0.1, 1.0)))
	result.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), OCHRE, 3))
	result.add_theme_color_override("font_focus_color", OCHRE)
	result.add_theme_color_override("font_hover_color", OCHRE)
	result.pressed.connect(action)
	return result


static func box(color: Color, border := Color(0, 0, 0, 0), border_width := 0, radius := 4) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = color
	result.border_color = border
	result.set_border_width_all(border_width)
	result.set_corner_radius_all(radius)
	result.content_margin_left = 16
	result.content_margin_right = 16
	result.content_margin_top = 8
	result.content_margin_bottom = 8
	return result


## Fond des panneaux (dialogues, options) : sombre, liseré ocre en haut.
static func panel_box() -> StyleBoxFlat:
	var result := box(PANEL, OCHRE, 0, 6)
	result.border_width_top = 3
	result.content_margin_left = 28
	result.content_margin_right = 28
	result.content_margin_top = 20
	result.content_margin_bottom = 20
	return result


static func place(control: Control, preset: Control.LayoutPreset, left: float, top: float, right: float, bottom: float) -> void:
	control.set_anchors_preset(preset)
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom
