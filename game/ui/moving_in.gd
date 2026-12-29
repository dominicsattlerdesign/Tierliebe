class_name MovingIn
extends Control
## Zeigt, dass ein neues Tier unterwegs ist, waehrend sein Modell im Hintergrund laedt.

const DOTS := 3

var _picture: TextureRect
var _title: Label
var _dots: Array[TextureRect] = []
var _clock := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Schluckt Tipper, damit niemand zweimal kauft
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color(0.3, 0.18, 0.1, 0.35)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiLook.box(UiLook.CREAM, 40, 30, 18))
	panel.custom_minimum_size.x = 420
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	_picture = UiLook.picture(null, 190)
	column.add_child(_picture)
	_title = UiLook.label("", 28, UiLook.BROWN, true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	for i in DOTS:
		var dot := UiLook.picture(UiLook.icon("heart"), 34)
		_dots.append(dot)
		row.add_child(dot)
	visible = false


func open(item: PetItemData) -> void:
	_picture.texture = item.icon
	_title.text = "%s zieht gleich ein …" % item.title
	_clock = 0.0
	visible = true


func close() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	for i in DOTS:
		var beat := maxf(sin(_clock * 5.0 - i * 0.8), 0.0)
		_dots[i].pivot_offset = _dots[i].size / 2.0
		_dots[i].scale = Vector2.ONE * (0.8 + 0.35 * beat)
