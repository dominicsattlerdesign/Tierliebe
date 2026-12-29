class_name NameDialog
extends Control
## Fragt nach dem Namen eines Tiers; eins nach dem anderen. Farben und Muster sucht man im LookEditor aus.
## Sitzt oben, damit die Handytastatur darunter Platz hat.

## Alle Fragen sind beantwortet.
signal finished
## Der Name ist bestaetigt, und es soll auch anders aussehen.
signal look_wanted(pet: PetBook.Entry)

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
## Nur beim spaeteren Aendern und nur, wenn es etwas auszusuchen gibt.
var _look: Button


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
	_close.pressed.connect(_next)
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
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	var idea := _button("Vorschlag", UiLook.SAND, 0)
	idea.add_theme_color_override("font_color", UiLook.BROWN)
	idea.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	idea.pressed.connect(_suggest)
	buttons.add_child(idea)
	_look = _button("Farben …", UiLook.CORAL, 0)
	_look.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_look.pressed.connect(func() -> void:
		var pet: PetBook.Entry = _queue[0][0]
		if book.rename(pet, _field.text):
			_next()
			look_wanted.emit(pet))
	buttons.add_child(_look)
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
	_picture.texture = animal.portrait_of(pet)
	_look.visible = animal.has_choice() and _queue[0][2]
	_title.text = "Wie soll dein Tier heißen?"
	_kind.text = animal.title
	_close.visible = _queue[0][2]
	_ideas.assign(animal.name_ideas if not animal.name_ideas.is_empty() else FALLBACK)
	_idea = _ideas.find(pet.name)
	_field.text = pet.name
	_done.disabled = false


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
