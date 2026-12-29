class_name TasksPanel
extends Control
## Die drei Tagesaufgaben mit Fortschritt und Belohnung, darunter die einmaligen Erfolge.

var _book: CoinBook
var _daily: DailyTasks
var _cards := VBoxContainer.new()
var _achievements := GridContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var veil := ColorRect.new()
	veil.color = Color(0.3, 0.18, 0.1, 0.35)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			hide())
	add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiLook.box(UiLook.CREAM, 40, 26, 18))
	panel.custom_minimum_size = Vector2(900, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := UiLook.label("Heute für dich", 34, UiLook.BROWN, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "×"
	close.add_theme_font_override("font", UiLook.bold())
	close.add_theme_font_size_override("font_size", 36)
	close.custom_minimum_size = Vector2(60, 60)
	UiLook.tint(close, UiLook.CORAL, Color.WHITE, 30, 2)
	close.pressed.connect(hide)
	head.add_child(close)
	_cards.add_theme_constant_override("separation", 12)
	column.add_child(_cards)
	column.add_child(UiLook.label("Besondere Erfolge", 22, UiLook.BROWN, true))
	_achievements.columns = 3
	_achievements.add_theme_constant_override("h_separation", 12)
	_achievements.add_theme_constant_override("v_separation", 8)
	column.add_child(_achievements)


func use(book: CoinBook, daily: DailyTasks) -> void:
	_book = book
	_daily = daily
	daily.changed.connect(refresh)


func open() -> void:
	visible = true
	refresh()


func refresh() -> void:
	if not visible:
		return
	for box: Node in [_cards, _achievements]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	for task in _daily.tasks:
		_cards.add_child(_card(task))
	for id: String in CoinBook.ACHIEVEMENTS:
		_achievements.add_child(_achievement(CoinBook.ACHIEVEMENTS[id], _book.has_done(id)))


func _card(task: DailyTasks.Task) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiLook.box(Color.WHITE, 28, 12, 6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)
	row.add_child(UiLook.picture(task.data.icon, 84))
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 4)
	row.add_child(middle)
	middle.add_child(UiLook.label(task.data.title, 24, UiLook.BROWN, true))
	middle.add_child(UiLook.label(task.data.description, 18, UiLook.SOFT_BROWN))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	middle.add_child(line)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = task.data.target
	bar.step = 0.01
	bar.value = task.progress
	bar.custom_minimum_size = Vector2(0, 18)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", UiLook.box(UiLook.SAND, 9, 0, 0))
	bar.add_theme_stylebox_override("fill", UiLook.box(UiLook.TEAL if task.is_done() else UiLook.GOLD, 9, 0, 0))
	line.add_child(bar)
	line.add_child(UiLook.label(progress_text(task), 18, UiLook.BROWN, true))
	var button := Button.new()
	button.name = "Claim"
	button.custom_minimum_size = Vector2(160, 62)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override("font", UiLook.bold())
	if task.claimed:
		button.text = "Erledigt"
		button.disabled = true
		UiLook.tint(button, UiLook.SAND, UiLook.SOFT_BROWN)
	else:
		button.text = "%d abholen" % task.data.coins() if task.is_done() else "%d" % task.data.coins()
		button.icon = UiLook.icon("coin")
		button.expand_icon = true
		button.disabled = not task.is_done()
		UiLook.tint(button, UiLook.TEAL if task.is_done() else UiLook.CREAM, Color.WHITE if task.is_done() else UiLook.BROWN)
	button.pressed.connect(func() -> void: _daily.claim(task))
	row.add_child(button)
	return card


## Sekunden als Minuten, alles andere als Anzahl.
static func progress_text(task: DailyTasks.Task) -> String:
	if task.data.deed == &"playing":
		var seconds := floori(task.progress)
		return "%d:%02d von %d Minuten" % [seconds / 60, seconds % 60, roundi(task.data.target / 60.0)]
	return "%d von %d" % [floori(task.progress), roundi(task.data.target)]


func _achievement(entry: Array, done: bool) -> Control:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", UiLook.box(Color("fbe3a4") if done else UiLook.SAND, 18, 8, 0))
	var text := UiLook.label(("%s" if done else "%s · " + str(entry[1])) % entry[0], 15, UiLook.BROWN if done else UiLook.SOFT_BROWN, done)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(text)
	return box
