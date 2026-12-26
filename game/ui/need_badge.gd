class_name NeedBadge
extends Control
## Runde Anzeige fuer ein Beduerfnis: Der Ring ist voll, wenn es dem Tier gut geht.

const RADIUS := 33.0

var need: NeedData

var _shown := 0.0
var _goal := 0.0
var _time := 0.0
var _text: Label


func _init(data: NeedData) -> void:
	need = data
	custom_minimum_size = Vector2(88, 98)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var picture := UiLook.picture(need.icon, 42)
	picture.position = Vector2(44 - 21, 37 - 21)
	add_child(picture)
	_text = UiLook.label(need.title, 14, UiLook.BROWN, true)
	_text.add_theme_color_override("font_outline_color", UiLook.CREAM)
	_text.add_theme_constant_override("outline_size", 6)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.position = Vector2(-10, 75)
	_text.size = Vector2(108, 20)
	add_child(_text)


func show_value(value: float, at_once := false) -> void:
	_goal = value
	if at_once:
		_shown = value


func _process(delta: float) -> void:
	_time += delta
	var before := _shown
	_shown = lerpf(_shown, _goal, 1.0 - exp(-4.0 * delta))
	if absf(before - _shown) > 0.01 or _goal < need.low_below:
		queue_redraw()


func _draw() -> void:
	var center := Vector2(44, 37)
	var low := _goal < need.low_below
	var beat := 1.0 + (0.04 * sin(_time * 4.0) if low else 0.0)
	draw_circle(center + Vector2(0, 3), (RADIUS + 3) * beat, Color(0.35, 0.2, 0.1, 0.16), true, -1.0, true)
	draw_circle(center, (RADIUS + 3) * beat, UiLook.CREAM, true, -1.0, true)
	draw_arc(center, RADIUS - 3, 0, TAU, 64, UiLook.SAND, 7.0, true)
	if _shown > 0.5:
		var color := UiLook.CORAL.darkened(0.05) if low else need.color
		var end := -PI / 2 + TAU * _shown / 100.0
		draw_arc(center, RADIUS - 3, -PI / 2, end, 64, color, 7.0, true)
		for angle: float in [-PI / 2, end]:
			draw_circle(center + Vector2.from_angle(angle) * (RADIUS - 3), 3.5, color, true, -1.0, true)
