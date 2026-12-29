class_name LookEditor
extends Control
## Hier sucht man sich das Aussehen eines Tiers aus, vor dem Kauf und spaeter wieder: links das Tier zum Drehen, rechts
## je Bereich eine Reihe Farben. Kennt keine Tierart; die Bereiche stehen in AnimalData.looks.

## Fertig; leer = nichts gekauft oder nichts geaendert.
signal closed(look: Dictionary[StringName, StringName])

var _stage := LookStage.new()
var _title: Label
var _text: Label
var _rows := VBoxContainer.new()
var _done: Button
var _animal: AnimalData
var _look: Dictionary[StringName, StringName] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back := ColorRect.new()
	back.color = Color("f6e6cf")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.offset_right = -600
	add_child(_stage)
	var hint := UiLook.label("Zieh, um es von allen Seiten anzuschauen", 20, UiLook.SOFT_BROWN)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_right = -600
	hint.offset_top = -52
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiLook.box(UiLook.CREAM, 40, 26, 18))
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -600
	panel.offset_right = -28
	panel.offset_top = 28
	panel.offset_bottom = -28
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_title = UiLook.label("", 32, UiLook.BROWN, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(_title)
	var cancel := _button("×", UiLook.CORAL, 36)
	cancel.custom_minimum_size.x = 60
	cancel.pressed.connect(func() -> void: _close({}))
	head.add_child(cancel)
	_text = UiLook.label("", 20, UiLook.SOFT_BROWN)
	column.add_child(_text)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	var surprise := _button("Überrasch mich", UiLook.SAND, 22)
	surprise.add_theme_color_override("font_color", UiLook.BROWN)
	surprise.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surprise.pressed.connect(_surprise)
	buttons.add_child(surprise)
	_done = _button("Fertig", UiLook.TEAL, 24)
	_done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_done.add_theme_constant_override("icon_max_width", 28)
	_done.pressed.connect(func() -> void: _close(_look))
	buttons.add_child(_done)
	visible = false


## Vor dem Kauf. Liefert die Wahl, leer = doch nicht. Das Modell muss schon geladen sein (PetLoader).
func choose(item: PetItemData, price: int) -> Dictionary[StringName, StringName]:
	_open(item.animal(), {}, "Dein neues Tier", "%s: Wie soll es aussehen?" % item.title)
	_done.text = "Kaufen  %d" % price if price > 0 else "Geschenk"
	_done.icon = UiLook.icon("coin")
	return await closed


## Spaeter umgestalten. Leer = alles bleibt, wie es war.
func change(pet: PetBook.Entry, animal: AnimalData) -> Dictionary[StringName, StringName]:
	_open(animal, pet.look, pet.name, animal.title)
	_done.text = "Fertig"
	_done.icon = null
	return await closed


func _open(animal: AnimalData, look: Dictionary[StringName, StringName], title: String, text: String) -> void:
	_animal = animal
	_look = {}
	var worn := animal.looks_of(look)
	for part in worn:
		_look[part] = worn[part].id
	_title.text = title
	_text.text = text
	visible = true
	# Das Zimmer liegt ganz verdeckt dahinter und muss so lange nicht gezeichnet werden
	get_viewport().disable_3d = true
	_stage.show_animal(animal)
	_show_look()


func _close(look: Dictionary[StringName, StringName]) -> void:
	visible = false
	get_viewport().disable_3d = false
	_stage.show_animal(null)
	closed.emit(look)


func pick(part: StringName, choice: StringName) -> void:
	_look[part] = choice
	_show_look()


func _surprise() -> void:
	var before := _look.duplicate()
	while _look == before:
		for part in _animal.looks:
			if randf() < part.surprise:
				_look[part.id] = part.choices.pick_random().id
			else:
				_look[part.id] = _look[part.like] if part.like != &"" else part.choices[0].id
	_show_look()


func _show_look() -> void:
	var worn := _animal.looks_of(_look)
	_stage.wear(worn)
	var scroll := _rows.get_parent() as ScrollContainer
	var seen := scroll.scroll_vertical
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for part in _animal.looks:
		_rows.add_child(UiLook.label("%s: %s" % [part.title, worn[part.id].title], 20, UiLook.SOFT_BROWN))
		var row := HFlowContainer.new()
		row.name = part.id
		row.add_theme_constant_override("h_separation", 3)
		_rows.add_child(row)
		for look in part.choices:
			var button := Swatch.new(look)
			button.chosen = look == worn[part.id]
			button.pressed.connect(pick.bind(part.id, look.id))
			row.add_child(button)
	# Bei vielen Bereichen bleibt man da, wo man gerade aussucht
	await get_tree().process_frame
	scroll.scroll_vertical = seen


func _button(text: String, color: Color, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 60
	button.add_theme_font_override("font", UiLook.bold())
	button.add_theme_font_size_override("font_size", font_size)
	UiLook.tint(button, color, Color.WHITE, 30, 2 if text == "×" else 12)
	return button
