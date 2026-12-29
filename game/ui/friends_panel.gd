class_name FriendsPanel
extends Control
## Zeigt, wie gut sich ein Tier mit jedem anderen versteht: Bild, Name, Wert, Stufe. Neue Tiere tauchen von selbst auf.

signal closed
## Das Tier soll anders heissen.
signal rename_wanted(home: PetHome)
## Die beiden sollen sich besuchen.
signal meeting_wanted(a: StringName, b: StringName)

const STAGE_COLORS: Array[Color] = [Color("cdb9a2"), Color("f2bc4b"), Color("7fb7a4"), Color("5f9ea2"), Color("f0708a")]

var relationships: Relationships
var homes: Array[PetHome] = []
var shown: StringName

var _chooser := HFlowContainer.new()
var _cards := VBoxContainer.new()
var _rename := Button.new()
var _title: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(0.3, 0.18, 0.1, 0.35)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiLook.box(UiLook.CREAM, 40, 26, 18))
	panel.custom_minimum_size = Vector2(980, 640)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	column.add_child(head)
	_title = UiLook.label("", 34, UiLook.BROWN, true)
	head.add_child(_title)
	var rename := _rename
	rename.custom_minimum_size.y = 52
	rename.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rename.add_theme_font_size_override("font_size", 18)
	UiLook.tint(rename, UiLook.SAND, UiLook.BROWN, 26, 10)
	rename.pressed.connect(func() -> void: rename_wanted.emit(_home(shown)))
	head.add_child(rename)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	_chooser.alignment = FlowContainer.ALIGNMENT_END
	head.add_child(_chooser)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.add_theme_font_override("font", UiLook.bold())
	close_button.add_theme_font_size_override("font_size", 36)
	close_button.custom_minimum_size = Vector2(60, 60)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiLook.tint(close_button, UiLook.CORAL, Color.WHITE, 30, 2)
	close_button.pressed.connect(close)
	head.add_child(close_button)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	scroll.add_child(margin)
	_cards.add_theme_constant_override("separation", 16)
	margin.add_child(_cards)
	relationships.changed.connect(refresh.unbind(2))
	visible = false


func open(animal: StringName) -> void:
	shown = animal
	visible = true
	refresh()


func close() -> void:
	visible = false
	closed.emit()


func _home(animal: StringName) -> PetHome:
	for home in homes:
		if home.id == animal:
			return home
	return null


func refresh() -> void:
	if not visible:
		return
	for box: Node in [_chooser, _cards]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_rename.text = "Name und Farben" if _home(shown).animal.has_choice() else "Umbenennen"
	_title.text = "Freunde von %s" % _home(shown).pet_name
	# Viele Tiere: kleinere Bilder in mehreren Reihen
	var size := 76.0 if homes.size() <= 5 else 52.0
	var gap := 10 if homes.size() <= 5 else 6
	_chooser.add_theme_constant_override("h_separation", gap)
	_chooser.add_theme_constant_override("v_separation", gap)
	_chooser.custom_minimum_size.x = minf(homes.size(), 5.0 if size > 60.0 else 7.0) * (size + gap)
	for home in homes if homes.size() > 1 else []:
		var button := Button.new()
		button.custom_minimum_size = Vector2.ONE * size
		button.tooltip_text = home.pet_name
		button.icon = home.portrait
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiLook.tint(button, UiLook.GOLD if home.id == shown else UiLook.SAND, UiLook.BROWN, roundi(size / 2.0), 7 if size > 60.0 else 5)
		button.pressed.connect(func() -> void: open(home.id))
		_chooser.add_child(button)
	var pairs := relationships.of(shown)
	pairs.sort_custom(func(one: Relationships.Pair, two: Relationships.Pair) -> bool: return one.value > two.value)
	for pair in pairs:
		_cards.add_child(_card(pair))
	if pairs.is_empty():
		var alone := UiLook.label("Noch wohnt hier niemand sonst. Im Tier-Shop wartet vielleicht ein neuer Freund!", 24, UiLook.SOFT_BROWN)
		alone.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_cards.add_child(alone)


func _card(pair: Relationships.Pair) -> Control:
	var friend := _home(pair.other(shown))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiLook.box(Color.WHITE, 30, 16, 6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	row.add_child(UiLook.picture(friend.portrait, 112))
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 8)
	row.add_child(middle)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	middle.add_child(top)
	top.add_child(UiLook.label(friend.pet_name, 28, UiLook.BROWN, true))
	var color := STAGE_COLORS[pair.stage()]
	var badge := PanelContainer.new()
	badge.name = "Stage"
	var look := UiLook.box(color, 16, 6, 0)
	look.content_margin_left = 16
	look.content_margin_right = 16
	badge.add_theme_stylebox_override("panel", look)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_child(UiLook.label(Relationships.STAGE_NAMES[pair.stage()], 18, UiLook.BROWN if pair.stage() < 2 else Color.WHITE, true))
	top.add_child(badge)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	middle.add_child(line)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = Relationships.MOST
	bar.value = pair.value
	bar.custom_minimum_size = Vector2(0, 20)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", UiLook.box(UiLook.SAND, 10, 0, 0))
	bar.add_theme_stylebox_override("fill", UiLook.box(color if pair.stage() > 0 else UiLook.GOLD, 10, 0, 0))
	line.add_child(bar)
	line.add_child(UiLook.picture(UiLook.icon("heart"), 28))
	var number := UiLook.label("%d / 100" % roundi(pair.value), 22, UiLook.BROWN, true)
	number.custom_minimum_size.x = 96
	line.add_child(number)
	middle.add_child(UiLook.label(_story(pair), 18, UiLook.SOFT_BROWN))
	var button := Button.new()
	button.text = "Besuchen"
	button.custom_minimum_size = Vector2(150, 64)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override("font", UiLook.bold())
	UiLook.tint(button, UiLook.TEAL, Color.WHITE)
	button.pressed.connect(func() -> void:
		close()
		meeting_wanted.emit(pair.a, pair.b))
	row.add_child(button)
	return card


func _story(pair: Relationships.Pair) -> String:
	if pair.good_meetings == 0:
		return "Sie sind sich noch nicht begegnet."
	var since := maxf(Time.get_unix_time_from_system() - pair.last_met, 0.0)
	var when := "gerade eben" if since < 90.0 else "vor %d Minuten" % roundi(since / 60.0) if since < 5400.0 else "vor %d Stunden" % roundi(since / 3600.0) if since < 129600.0 else "vor %d Tagen" % roundi(since / 86400.0)
	return "%s · zuletzt %s" % ["1 schöne Begegnung" if pair.good_meetings == 1 else "%d schöne Begegnungen" % pair.good_meetings, when]
