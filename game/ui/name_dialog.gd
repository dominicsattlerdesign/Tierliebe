class_name NameDialog
extends Control
## Fragt nach dem Namen eines Tiers und, wo es etwas auszusuchen gibt, nach seinen Farben; eins nach dem anderen.
## Sitzt oben, damit die Handytastatur darunter Platz hat.

## Alle Fragen sind beantwortet.
signal finished

const FALLBACK: Array[String] = ["Flocke", "Kiki", "Momo", "Lotte", "Keks", "Nala", "Pip", "Luna"]

var book: PetBook

var _queue: Array = []
var _ideas: Array[String] = []
var _idea := 0
var _picture: TextureRect
var _title: Label
var _kind: Label
var _field := LineEdit.new()
var _close: Button
var _done: Button
## Zeilen mit Farbknoepfen; weichen der Handytastatur.
var _colors := VBoxContainer.new()
## Die Farben beim Oeffnen: Das Kreuz stellt sie wieder her.
var _before: Array[StringName] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(0.3, 0.18, 0.1, 0.35)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = 26
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiLook.box(UiLook.CREAM, 40, 24, 18))
	panel.custom_minimum_size.x = 760
	holder.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	panel.add_child(row)
	_picture = UiLook.picture(null, 168)
	row.add_child(_picture)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	row.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_title = UiLook.label("", 30, UiLook.BROWN, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_close = _button("×", UiLook.CORAL, 60)
	_close.pressed.connect(_cancel)
	head.add_child(_close)
	_kind = UiLook.label("", 20, UiLook.SOFT_BROWN)
	column.add_child(_kind)
	_field.max_length = PetBook.LONGEST
	_field.custom_minimum_size.y = 64
	_field.select_all_on_focus = true
	_field.context_menu_enabled = false
	_field.add_theme_font_override("font", UiLook.bold())
	_field.add_theme_font_size_override("font_size", 30)
	_field.add_theme_color_override("font_color", UiLook.BROWN)
	_field.add_theme_color_override("font_selected_color", Color.WHITE)
	_field.add_theme_color_override("selection_color", UiLook.TEAL)
	_field.add_theme_color_override("caret_color", UiLook.CORAL)
	for state: String in ["normal", "focus"]:
		_field.add_theme_stylebox_override(state, UiLook.box(Color.WHITE, 22, 14, 4))
	_field.text_changed.connect(func(text: String) -> void: _done.disabled = PetBook.tidy(text) == "")
	_field.text_submitted.connect(func(_text: String) -> void: _confirm())
	column.add_child(_field)
	_colors.add_theme_constant_override("separation", 4)
	column.add_child(_colors)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	var idea := _button("Vorschlag", UiLook.SAND, 0)
	idea.add_theme_color_override("font_color", UiLook.BROWN)
	idea.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	idea.pressed.connect(_suggest)
	buttons.add_child(idea)
	_done = _button("Fertig", UiLook.TEAL, 0)
	_done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_done.pressed.connect(_confirm)
	buttons.add_child(_done)
	visible = false


## pet bekommt einen Namen. can_cancel = es hat schon einen, das Fenster darf einfach wieder zu.
func ask(pet: PetBook.Entry, animal: AnimalData, can_cancel := false) -> void:
	_queue.append([pet, animal, can_cancel])
	if not visible:
		_show()


## Uebernimmt fuer alle, die noch gefragt wuerden, den vorgeschlagenen Namen.
func accept_all() -> void:
	while visible:
		_confirm()


func _show() -> void:
	var pet: PetBook.Entry = _queue[0][0]
	var animal: AnimalData = _queue[0][1]
	visible = true
	_before = [pet.coat, pet.eyes]
	_show_colors()
	_title.text = "Wie soll dein Tier heißen?"
	_kind.text = animal.title
	_close.visible = _queue[0][2]
	_ideas.assign(animal.name_ideas if not animal.name_ideas.is_empty() else FALLBACK)
	_idea = _ideas.find(pet.name)
	_field.text = pet.name
	_done.disabled = false


func _show_colors() -> void:
	var pet: PetBook.Entry = _queue[0][0]
	var animal: AnimalData = _queue[0][1]
	_picture.texture = animal.portrait_of(pet)
	for child in _colors.get_children():
		_colors.remove_child(child)
		child.queue_free()
	if not animal.has_choice():
		return
	var coat := LookData.find(animal.coats, pet.coat)
	var eyes := LookData.find(animal.eye_colors, pet.eyes)
	_add_row("Fell", animal.coats, coat, func(look: LookData) -> void: _paint(look.id, pet.eyes))
	_add_row("Augen", animal.eye_colors, eyes, func(look: LookData) -> void: _paint(pet.coat, look.id))


func _add_row(title: String, looks: Array[LookData], chosen: LookData, wear: Callable) -> void:
	_colors.add_child(UiLook.label("%s: %s" % [title, chosen.title], 20, UiLook.SOFT_BROWN))
	var row := HBoxContainer.new()
	row.name = title
	row.add_theme_constant_override("separation", 8)
	_colors.add_child(row)
	for look in looks:
		var button := Swatch.new(look)
		button.chosen = look == chosen
		button.pressed.connect(func() -> void: wear.call(look))
		row.add_child(button)


## Das Tier im Zimmer traegt die Farbe sofort.
func _paint(coat: StringName, eyes: StringName) -> void:
	book.paint(_queue[0][0], coat, eyes)
	_show_colors()


func _process(_delta: float) -> void:
	if visible:
		var typing := DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and DisplayServer.virtual_keyboard_get_height() > 0
		_colors.visible = _colors.get_child_count() > 0 and not typing


func _cancel() -> void:
	book.paint(_queue[0][0], _before[0], _before[1])
	_next()


func _suggest() -> void:
	_idea = (_idea + 1) % _ideas.size()
	_field.text = _ideas[_idea]
	_field.release_focus()
	_done.disabled = false


func _confirm() -> void:
	if book.rename(_queue[0][0], _field.text):
		_next()


func _next() -> void:
	_queue.pop_front()
	_field.release_focus()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	if not _queue.is_empty():
		_show()
		return
	visible = false
	finished.emit()


func _button(text: String, color: Color, width: float) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 60)
	button.add_theme_font_override("font", UiLook.bold())
	button.add_theme_font_size_override("font_size", 36 if text == "×" else 24)
	UiLook.tint(button, color, Color.WHITE, 30, 2 if text == "×" else 12)
	return button
