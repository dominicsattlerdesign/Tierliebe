class_name Swatch
extends Button
## Runder Farbknopf: eine Grundfarbe, dazu bis zu zwei weitere als Tortenstuecke. Gewaehlt = Ring in Tuerkis.

const SIZE := 54.0

var look: LookData
var chosen := false:
	set(value):
		chosen = value
		queue_redraw()


func _init(what: LookData) -> void:
	look = what
	tooltip_text = look.title
	custom_minimum_size = Vector2.ONE * SIZE
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _draw() -> void:
	var middle := size / 2.0
	var round := SIZE / 2.0 - 7.0
	if chosen:
		draw_circle(middle, SIZE / 2.0, UiLook.TEAL, true, -1.0, true)
		draw_circle(middle, SIZE / 2.0 - 4.0, UiLook.CREAM, true, -1.0, true)
	else:
		draw_circle(middle, round + 2.0, UiLook.SAND.darkened(0.12), true, -1.0, true)
	draw_circle(middle, round, look.swatch[0], true, -1.0, true)
	for i in range(1, look.swatch.size()):
		var wide := PI / (look.swatch.size() - 1)
		var from := -PI * 0.25 + wide * (i - 1)
		var piece := PackedVector2Array([middle])
		for step in 17:
			piece.append(middle + Vector2.from_angle(from + wide * step / 16.0) * round)
		draw_colored_polygon(piece, look.swatch[i])
