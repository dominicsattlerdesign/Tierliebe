class_name TrickTray
extends PanelContainer
## Leiste ueber den Pflegeknoepfen mit allen Kunststuecken eines Tiers und wie weit es damit ist.

signal wanted(trick: TrickData)

var _row := HBoxContainer.new()
var _home: PetHome


func _init() -> void:
	add_theme_stylebox_override("panel", UiLook.box(UiLook.CREAM, 30, 12))
	_row.add_theme_constant_override("separation", 10)
	add_child(_row)
	visible = false


func open(home: PetHome) -> void:
	_home = home
	visible = true
	refresh()


func refresh() -> void:
	if not visible:
		return
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	var practice := _home.brain.get_node(^"Tricks") as PracticeTricks
	for trick in _home.animal.tricks:
		_row.add_child(_tile(trick, practice))
	reset_size()


func _tile(trick: TrickData, practice: PracticeTricks) -> Control:
	var open_yet := practice.is_open(trick)
	var tile := Button.new()
	tile.custom_minimum_size = Vector2(118, 138)
	tile.icon = trick.icon
	tile.expand_icon = true
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tile.text = "%s\n " % trick.title
	tile.add_theme_font_size_override("font_size", 16)
	UiLook.tint(tile, Color.WHITE if open_yet else UiLook.SAND, UiLook.BROWN, 22, 8)
	if not open_yet:
		tile.add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0.45))
	tile.pressed.connect(func() -> void: wanted.emit(trick))
	# Ein Punkt je gelungenem Versuch; sind alle da, sitzt der Trick
	var dots := HBoxContainer.new()
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dots.offset_top = -30
	dots.offset_bottom = -8
	var done: int = practice.progress.get(trick.id, 0)
	if practice.knows(trick):
		dots.add_child(UiLook.picture(UiLook.icon("star"), 22))
	else:
		for i in trick.practice:
			var dot := Panel.new()
			dot.custom_minimum_size = Vector2(12, 12)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.add_theme_stylebox_override("panel", UiLook.box(UiLook.TEAL if i < done else Color("e0cdb0"), 6, 0, 0))
			dots.add_child(dot)
	tile.add_child(dots)
	return tile
