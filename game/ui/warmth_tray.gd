class_name WarmthTray
extends PanelContainer
## Die Waermelampe einstellen: ein Thermometer mit dem Wohlfuehlbereich und zwei Knoepfe.

signal turned(degrees: float)
signal done

const STEP := 2.0

var _home: Terrarium
var _sun := UiLook.label("", 24, UiLook.BROWN, true)
var _shade := UiLook.label("", 17, UiLook.SOFT_BROWN)
var _verdict := UiLook.label("", 20, UiLook.TEAL, true)
var _scale := Control.new()


func _init() -> void:
	add_theme_stylebox_override("panel", UiLook.box(UiLook.CREAM, 30, 14))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	add_child(row)
	row.add_child(_button("Kühler", UiLook.CREAM, func() -> void: turned.emit(-STEP)))
	var middle := VBoxContainer.new()
	middle.custom_minimum_size.x = 330
	middle.add_theme_constant_override("separation", 4)
	row.add_child(middle)
	for label: Label in [_sun, _verdict, _shade]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_sun)
	_scale.custom_minimum_size.y = 34
	_scale.draw.connect(_draw_scale)
	middle.add_child(_scale)
	middle.add_child(_verdict)
	middle.add_child(_shade)
	row.add_child(_button("Wärmer", UiLook.CORAL, func() -> void: turned.emit(STEP)))
	row.add_child(_button("Fertig", UiLook.TEAL, func() -> void: done.emit()))
	visible = false


func open(home: Terrarium) -> void:
	_home = home
	if not home.heat_changed.is_connected(_refresh):
		home.heat_changed.connect(_refresh)
	visible = true
	refresh()


func refresh() -> void:
	if visible:
		_refresh(_home.heat)


func _refresh(_degrees: float) -> void:
	if not visible or _home == null:
		return
	_sun.text = "Sonnenplatz %d °C" % roundi(_home.heat)
	_shade.text = "Schattenplatz %d °C" % roundi(_home.shade_degrees())
	_verdict.text = "Etwas zu kühl" if _home.is_too_cold() else "Etwas zu warm" if _home.is_too_hot() else "Genau richtig"
	_verdict.add_theme_color_override("font_color", Color("4f8fb8") if _home.is_too_cold() else UiLook.CORAL.darkened(0.1) if _home.is_too_hot() else UiLook.TEAL)
	_scale.queue_redraw()


func _button(text: String, color: Color, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.name = text
	button.custom_minimum_size = Vector2(132, 78)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override("font", UiLook.bold())
	UiLook.tint(button, color, UiLook.BROWN if color == UiLook.CREAM else Color.WHITE)
	button.pressed.connect(pressed)
	return button


## Ein Strich von kuehl nach warm, der Wohlfuehlbereich gruen, darauf der Stand der Lampe.
func _draw_scale() -> void:
	if _home == null:
		return
	var wide := _scale.size.x - 30.0
	var at := func(degrees: float) -> Vector2: return Vector2(15.0 + wide * inverse_lerp(Terrarium.COOLEST, Terrarium.HOTTEST, degrees), 18.0)
	for i in 32:
		var share := i / 31.0
		_scale.draw_circle(at.call(lerpf(Terrarium.COOLEST, Terrarium.HOTTEST, share)), 7.0, Color("8fc4e3").lerp(Color("f08a5d"), share), true, -1.0, true)
	_scale.draw_line(at.call(Terrarium.COZY.x), at.call(Terrarium.COZY.y), Color("7fbf6a"), 15.0, true)
	_scale.draw_circle(at.call(_home.heat), 14.0, Color.WHITE, true, -1.0, true)
	_scale.draw_circle(at.call(_home.heat), 9.5, UiLook.BROWN, true, -1.0, true)
