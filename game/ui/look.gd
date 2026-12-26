class_name UiLook
## Farben, Schrift und runde Formen der Oberflaeche, passend zum Raum.

const CREAM := Color("fff8ec")
const SAND := Color("f3dfc3")
const BROWN := Color("6b4a35")
const SOFT_BROWN := Color("9a7a62")
const CORAL := Color("ec8c78")
const TEAL := Color("5f9ea2")
const GOLD := Color("f2bc4b")

static var _theme: Theme


static func theme() -> Theme:
	if _theme != null:
		return _theme
	_theme = Theme.new()
	_theme.default_font = load("res://game/fonts/fredoka_400.ttf")
	_theme.default_font_size = 22
	_theme.set_color("font_color", "Label", BROWN)
	_theme.set_stylebox("panel", "PanelContainer", box(CREAM, 28, 18))
	button_style(_theme, "Button", CREAM, BROWN)
	for state: String in ["scroll", "scroll_focus"]:
		_theme.set_stylebox(state, "VScrollBar", box(Color(SAND, 0.6), 6, 4, 0))
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		_theme.set_stylebox(state, "VScrollBar", box(CORAL.lightened(0.25), 6, 4, 0))
	return _theme


static func bold() -> Font:
	return load("res://game/fonts/fredoka_600.ttf")


static func box(color: Color, radius := 24, padding := 14, shadow := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.corner_detail = 12
	style.set_content_margin_all(padding)
	if shadow > 0:
		style.shadow_color = Color(0.35, 0.2, 0.1, 0.18)
		style.shadow_size = shadow
		style.shadow_offset = Vector2(0, shadow * 0.4)
	return style


static func button_style(theme_to: Theme, type: String, color: Color, text: Color) -> void:
	theme_to.set_stylebox("normal", type, box(color, 24, 12, 6))
	theme_to.set_stylebox("hover", type, box(color.lightened(0.12), 24, 12, 8))
	theme_to.set_stylebox("pressed", type, box(color.darkened(0.08), 24, 12, 2))
	theme_to.set_stylebox("disabled", type, box(color.lerp(SAND, 0.7), 24, 12, 0))
	theme_to.set_stylebox("focus", type, StyleBoxEmpty.new())
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme_to.set_color(state, type, text)
	theme_to.set_color("font_disabled_color", type, SOFT_BROWN)


## Faerbt einen einzelnen Knopf.
static func tint(button: Button, color: Color, text := BROWN, radius := 24, padding := 12) -> void:
	for state: Array in [["normal", color, 6], ["hover", color.lightened(0.12), 8], ["pressed", color.darkened(0.08), 2], ["disabled", color.lerp(SAND, 0.7), 0]]:
		button.add_theme_stylebox_override(state[0], box(state[1], radius, padding, state[2]))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, text)


static func label(text: String, size := 22, color := BROWN, strong := false) -> Label:
	var out := Label.new()
	out.text = text
	out.add_theme_font_size_override("font_size", size)
	out.add_theme_color_override("font_color", color)
	if strong:
		out.add_theme_font_override("font", bold())
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


static func picture(texture: Texture2D, size: float) -> TextureRect:
	var out := TextureRect.new()
	out.texture = texture
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	out.custom_minimum_size = Vector2(size, size)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


static func icon(icon_name: String) -> Texture2D:
	return load("res://game/icons/%s.png" % icon_name)


## Kurzes Aufploppen, damit sich Knoepfe lebendig anfuehlen.
static func pop(control: Control, strength := 1.12) -> void:
	control.pivot_offset = control.size / 2.0
	var tween := control.create_tween()
	tween.tween_property(control, "scale", Vector2.ONE * strength, 0.08)
	tween.tween_property(control, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
