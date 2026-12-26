class_name ItemPanel
extends Control
## Grosses Fenster fuer Shop und Inventar: Reiter je Kategorie, darunter Karten mit Bild, Text und Knopf.

signal closed
signal said(text: String)
## Aus dem Inventar benutzen: Futter, Spielzeug, Pflege in die Hand oder Moebel aufstellen.
signal use_wanted(item: ItemData)

const NEED_ICONS: Dictionary[StringName, String] = {
	&"hunger": "bowl_dry", &"thirst": "drop", &"energy": "moon", &"joy": "star", &"cleanliness": "brush", &"affection": "heart",
}

var inventory: Inventory
var shop: Shop
var furnishing: Furnishing
## true = einkaufen, false = eigene Sachen ansehen.
var selling := true

var _category := ItemData.Category.FOOD
var _title: Label
var _coins: Label
var _tabs := HBoxContainer.new()
var _grid := GridContainer.new()
var _scroll := ScrollContainer.new()
var _empty: Label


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
	panel.custom_minimum_size = Vector2(1120, 690)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	column.add_child(head)
	_title = UiLook.label("", 36, UiLook.BROWN, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	head.add_child(UiLook.picture(UiLook.icon("coin"), 40))
	_coins = UiLook.label("", 28, UiLook.BROWN, true)
	head.add_child(_coins)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.add_theme_font_override("font", UiLook.bold())
	close_button.add_theme_font_size_override("font_size", 36)
	close_button.custom_minimum_size = Vector2(60, 60)
	UiLook.tint(close_button, UiLook.CORAL, Color.WHITE, 30, 2)
	close_button.pressed.connect(close)
	head.add_child(close_button)

	_tabs.add_theme_constant_override("separation", 10)
	column.add_child(_tabs)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	_scroll.add_child(margin)
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 16)
	margin.add_child(_grid)
	_empty = UiLook.label("Hier ist noch nichts. Schau doch mal im Shop vorbei!", 24, UiLook.SOFT_BROWN)
	margin.add_child(_empty)
	inventory.changed.connect(refresh)
	inventory.equipped_changed.connect(refresh.unbind(2))
	inventory.coins_changed.connect(refresh.unbind(1))
	visible = false


func open(sell: bool, category := _category) -> void:
	selling = sell
	_category = category
	visible = true
	_scroll.scroll_vertical = 0
	refresh()


func close() -> void:
	visible = false
	closed.emit()


func refresh() -> void:
	if not visible:
		return
	_title.text = "Shop" if selling else "Meine Sachen"
	_coins.text = str(inventory.coins)
	for box: Node in [_tabs, _grid]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	for category: ItemData.Category in ItemData.CATEGORY_NAMES:
		var tab := Button.new()
		tab.text = ItemData.CATEGORY_NAMES[category]
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 52
		var chosen := category == _category
		UiLook.tint(tab, UiLook.TEAL if chosen else UiLook.SAND, Color.WHITE if chosen else UiLook.BROWN, 26, 8)
		tab.pressed.connect(func() -> void: open(selling, category))
		_tabs.add_child(tab)
	for item in Catalog.in_category(_category):
		if item.for_sale if selling else inventory.owns(item.id):
			_grid.add_child(_card(item))
	_empty.visible = _grid.get_child_count() == 0


func _card(item: ItemData) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(246, 324)
	card.add_theme_stylebox_override("panel", UiLook.box(Color.WHITE, 26, 14, 5))
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var picture := UiLook.picture(item.icon, 118)
	column.add_child(picture)
	var title := UiLook.label(item.title, 20, UiLook.BROWN, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var text := UiLook.label(item.description, 15, UiLook.SOFT_BROWN)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.custom_minimum_size.x = 210
	column.add_child(text)
	column.add_child(_effects(item))
	column.add_child(_button(item))
	return card


func _effects(item: ItemData) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.custom_minimum_size.y = 28
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if item.is_consumable():
		row.add_child(UiLook.label("%d ×" % (item.portions if selling else inventory.count(item.id)), 17, UiLook.SOFT_BROWN, true))
	for need in item.effects:
		row.add_child(UiLook.picture(UiLook.icon(NEED_ICONS[need]), 24))
		# Pflege wirkt je Meter; dort sagt eine Zahl nichts
		if item.category != ItemData.Category.CARE:
			row.add_child(UiLook.label("+%d" % roundi(item.effects[need]), 17, UiLook.TEAL, true))
	return row


func _button(item: ItemData) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = 50
	button.add_theme_font_override("font", UiLook.bold())
	if selling:
		_buy_button(button, item)
	else:
		_own_button(button, item)
	return button


func _buy_button(button: Button, item: ItemData) -> void:
	var state := shop.check(item)
	if state == Shop.Result.ALREADY_OWNED:
		button.text = "Gehört dir"
		button.disabled = true
		return
	var price := shop.price_of(item)
	button.text = "Geschenk" if price == 0 else str(price)
	button.icon = UiLook.icon("coin")
	button.add_theme_constant_override("icon_max_width", 28)
	var affordable := state == Shop.Result.OK
	UiLook.tint(button, UiLook.GOLD if affordable else UiLook.SAND, UiLook.BROWN if affordable else UiLook.SOFT_BROWN, 25, 8)
	button.pressed.connect(_buy.bind(item))


func _buy(item: ItemData) -> void:
	match shop.buy(item):
		Shop.Result.OK:
			said.emit("%s gehört jetzt dir!" % item.title)
			if item is SurfaceData:
				_decorate(item)
		Shop.Result.TOO_EXPENSIVE:
			said.emit("Dafür fehlen noch %d Münzen." % (shop.price_of(item) - inventory.coins))


## Tapete und Boden gleich verwenden und den Blick aufs Zimmer freigeben.
func _decorate(item: ItemData) -> void:
	inventory.equip(item)
	close()


func _own_button(button: Button, item: ItemData) -> void:
	UiLook.tint(button, UiLook.TEAL, Color.WHITE, 25, 8)
	if inventory.is_equipped(item):
		var collar := item.slot == &"collar"
		button.text = "Ablegen" if collar else "Ist im Zimmer" if item is SurfaceData else "Steht im Raum"
		button.disabled = not collar
		UiLook.tint(button, UiLook.CORAL, Color.WHITE, 25, 8)
		button.pressed.connect(func() -> void: inventory.unequip(item.slot))
	elif item is SurfaceData:
		button.text = "Verwenden"
		button.pressed.connect(_decorate.bind(item))
	elif item.slot != &"":
		button.text = "Anlegen" if item.slot == &"collar" else "Aufstellen"
		button.pressed.connect(func() -> void: inventory.equip(item))
	elif item is FurnitureData:
		var left := inventory.count(item.id) - furnishing.count(item.id)
		button.text = "Aufstellen" if left > 0 else "Steht im Raum"
		button.disabled = left <= 0
		button.pressed.connect(func() -> void: use_wanted.emit(item))
	else:
		button.text = "Benutzen"
		button.pressed.connect(func() -> void: use_wanted.emit(item))
