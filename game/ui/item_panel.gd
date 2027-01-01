class_name ItemPanel
extends Control
## Grosses Fenster fuer Shop und Inventar: oben die Abteilung (Wohnzimmer, Hamster, Tiere), dann Reiter je Kategorie,
## darunter Karten mit Bild, Text und Knopf.

signal closed
signal said(text: String)
## Aus dem Inventar benutzen: Futter, Spielzeug, Pflege in die Hand oder Moebel aufstellen.
signal use_wanted(item: ItemData)
signal rename_wanted(pet: PetBook.Entry)
signal visit_wanted(pet: PetBook.Entry)

const PETS := &"pets"
## Mindestbreite einer Karte und der Abstand dazwischen.
const CARD_WIDTH := 236.0
const GAP := 16.0

const NEED_ICONS: Dictionary[StringName, String] = {
	&"hunger": "bowl_dry", &"thirst": "drop", &"energy": "moon", &"joy": "star", &"cleanliness": "brush", &"affection": "heart", &"water": "drop", &"warmth": "warmth",
}

var inventory: Inventory
var shop: Shop
var book: PetBook
## Wie viele Stueck davon irgendwo stehen; setzt der Raum.
var count_placed: Callable = func(_item: ItemData) -> int: return 0
## Laedt ein neues Tier im Hintergrund, bevor es gekauft wird; false = gerade nicht. Setzt der Raum.
var fetch: Callable = func(_item: PetItemData) -> bool: return true
var habitats: Array[HabitatData] = []
## true = einkaufen, false = eigene Sachen ansehen.
var selling := true

var category := ItemData.Category.FOOD
var habitat: StringName = &"living_room"

var _panel: PanelContainer
var _card_width := CARD_WIDTH
var _title: Label
var _coins: Label
var _departments := HBoxContainer.new()
var _tabs := HBoxContainer.new()
var _grid := GridContainer.new()
var _scroll := ScrollContainer.new()
var _empty: Label
var _refreshing := false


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
	center.add_child(panel)
	_panel = panel
	_fit_screen()
	get_viewport().size_changed.connect(func() -> void:
		_fit_screen()
		refresh_soon())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	column.add_child(head)
	_title = UiLook.label("", 36, UiLook.BROWN, true)
	head.add_child(_title)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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

	for row: HBoxContainer in [_departments, _tabs]:
		row.add_theme_constant_override("separation", 8)
		column.add_child(row)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	_scroll.add_child(margin)
	_grid.add_theme_constant_override("h_separation", int(GAP))
	_grid.add_theme_constant_override("v_separation", int(GAP))
	margin.add_child(_grid)
	_empty = UiLook.label("Hier ist noch nichts. Schau doch mal im Shop vorbei!", 24, UiLook.SOFT_BROWN)
	margin.add_child(_empty)
	inventory.changed.connect(refresh_soon)
	inventory.equipped_changed.connect(refresh_soon.unbind(2))
	inventory.coins_changed.connect(refresh_soon.unbind(1))
	visible = false


## Nutzt den Bildschirm aus; die Karten fuellen die Breite, egal wie viele es sind.
func _fit_screen() -> void:
	var screen := get_viewport().get_visible_rect().size
	_panel.custom_minimum_size = Vector2(minf(screen.x - 56.0, 1400.0), minf(screen.y - 48.0, 760.0))
	var wide := _panel.custom_minimum_size.x - 52.0 - 16.0 - 14.0
	_grid.columns = int((wide + GAP) / (CARD_WIDTH + GAP))
	_card_width = (wide - GAP * (_grid.columns - 1)) / _grid.columns


func open(sell: bool, new_category := category, new_habitat := habitat) -> void:
	selling = sell
	category = new_category
	habitat = new_habitat
	visible = true
	_scroll.scroll_vertical = 0
	refresh()


func close() -> void:
	visible = false
	closed.emit()


## Ein Kauf meldet viele Aenderungen auf einmal; das Fenster baut sich danach nur einmal neu auf.
func refresh_soon() -> void:
	if visible and not _refreshing:
		_refreshing = true
		refresh.call_deferred()


func refresh() -> void:
	_refreshing = false
	if not visible:
		return
	_title.text = "Shop" if selling else "Meine Sachen"
	_coins.text = str(inventory.coins)
	for box: Node in [_departments, _tabs, _grid]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var tabs: Array[ItemData.Category] = [ItemData.Category.PET]
	for entry in habitats:
		_add_tab(_departments, entry.title, entry.id == habitat, UiLook.CORAL, func() -> void: open(selling, entry.categories[0], entry.id))
		if entry.id == habitat:
			tabs = entry.categories
	_add_tab(_departments, "Tier-Shop" if selling else "Tiere", habitat == PETS, UiLook.CORAL, func() -> void: open(selling, ItemData.Category.PET, PETS))
	for tab in tabs:
		_add_tab(_tabs, ItemData.CATEGORY_NAMES[tab], tab == category, UiLook.TEAL, func() -> void: open(selling, tab))
	for item in Catalog.in_category(category, habitat):
		if item.for_sale if selling else inventory.owns(item.id):
			if item is PetItemData and not selling:
				# Jedes Tier bekommt seine eigene Karte
				for pet in book.of_species(item.animal().id):
					_grid.add_child(_card(item, pet))
			else:
				_grid.add_child(_card(item))
	_empty.visible = _grid.get_child_count() == 0


func _add_tab(to: HBoxContainer, text: String, chosen: bool, color: Color, pressed: Callable) -> void:
	var tab := Button.new()
	tab.text = text
	tab.custom_minimum_size.y = 52
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Elf Abteilungen und acht Reiter muessen nebeneinander passen
	tab.add_theme_font_size_override("font_size", 18)
	UiLook.tint(tab, color if chosen else UiLook.SAND, Color.WHITE if chosen else UiLook.BROWN, 26, 8)
	tab.pressed.connect(pressed)
	to.add_child(tab)


func _card(item: ItemData, pet: PetBook.Entry = null) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(_card_width, 324)
	card.add_theme_stylebox_override("panel", UiLook.box(Color.WHITE, 26, 14, 5))
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var picture := UiLook.picture(item.icon if pet == null else (item as PetItemData).animal().portrait_of(pet), 118)
	column.add_child(picture)
	var title := UiLook.label(item.title, 20, UiLook.BROWN, true)
	if pet != null:
		title.text = pet.name
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var text := UiLook.label(item.title if pet != null else item.description, 15, UiLook.SOFT_BROWN)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.custom_minimum_size.x = 210
	column.add_child(text)
	column.add_child(_effects(item))
	column.add_child(_button(item, pet))
	if pet != null:
		var rename := Button.new()
		rename.text = "Name und Farben" if (item as PetItemData).animal().has_choice() else "Umbenennen"
		rename.custom_minimum_size.y = 46
		UiLook.tint(rename, UiLook.SAND, UiLook.BROWN, 23, 6)
		rename.add_theme_font_size_override("font_size", 18)
		rename.pressed.connect(func() -> void: rename_wanted.emit(pet))
		column.add_child(rename)
	return card


func _effects(item: ItemData) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.custom_minimum_size.y = 28
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if item.is_consumable():
		row.add_child(UiLook.label("%d ×" % (item.portions if selling else inventory.count(item.id)), 17, UiLook.SOFT_BROWN, true))
	if item is PetItemData and selling and item.several and inventory.owns(item.id):
		row.add_child(UiLook.label("Du hast schon %d" % inventory.count(item.id), 17, UiLook.TEAL, true))
	for need in item.effects:
		row.add_child(UiLook.picture(UiLook.icon(NEED_ICONS[need]), 24))
		# Pflege wirkt je Meter; dort sagt eine Zahl nichts
		if item.category != ItemData.Category.CARE:
			row.add_child(UiLook.label("+%d" % roundi(item.effects[need]), 17, UiLook.TEAL, true))
	return row


func _button(item: ItemData, pet: PetBook.Entry = null) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = 50
	button.add_theme_font_override("font", UiLook.bold())
	if selling:
		_buy_button(button, item)
	elif pet != null:
		UiLook.tint(button, UiLook.TEAL, Color.WHITE, 25, 8)
		button.text = "Besuchen"
		button.pressed.connect(func() -> void: visit_wanted.emit(pet))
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
	if item is PetItemData and shop.check(item) == Shop.Result.OK:
		close()
		if not await fetch.call(item):
			return
	match shop.buy(item):
		Shop.Result.OK:
			said.emit("%s gehört jetzt dir!" % item.title)
			if item is SurfaceData:
				_decorate(item)
		Shop.Result.TOO_EXPENSIVE:
			said.emit("Dafür fehlen noch %d Münzen." % (shop.price_of(item) - inventory.coins))
		Shop.Result.NOT_NOW:
			said.emit(shop.hindrance.call(item))


## Tapete und Boden gleich verwenden und den Blick aufs Zimmer freigeben.
func _decorate(item: ItemData) -> void:
	inventory.equip(item)
	close()


func _word(item: ItemData, key: StringName) -> String:
	for entry in habitats:
		if entry.id == item.habitat:
			return entry.word(key)
	return HabitatData.WORDS[key]


func _own_button(button: Button, item: ItemData) -> void:
	UiLook.tint(button, UiLook.TEAL, Color.WHITE, 25, 8)
	if inventory.is_equipped(item):
		var collar := item.slot == &"collar"
		button.text = "Ablegen" if collar else _word(item, &"in_use") if item is BeddingData or item is HousingData or item is TechData else "Ist im Zimmer" if item is SurfaceData else "Steht im Raum"
		button.disabled = not collar
		UiLook.tint(button, UiLook.CORAL, Color.WHITE, 25, 8)
		button.pressed.connect(func() -> void: inventory.unequip(item.slot))
	elif item is SurfaceData:
		button.text = "Verwenden"
		button.pressed.connect(_decorate.bind(item))
	elif item is BeddingData:
		button.text = "Benutzen"
		button.pressed.connect(func() -> void: use_wanted.emit(item))
	elif item.slot != &"":
		button.text = "Anlegen" if item.slot == &"collar" else "Aufstellen"
		button.pressed.connect(func() -> void: inventory.equip(item))
	elif item is FurnitureData:
		var left := inventory.count(item.id) - int(count_placed.call(item))
		button.text = "Aufstellen" if left > 0 else "Steht im Raum" if item.habitat == &"living_room" else _word(item, &"standing")
		button.disabled = left <= 0
		button.pressed.connect(func() -> void: use_wanted.emit(item))
	else:
		button.text = "Benutzen"
		button.pressed.connect(func() -> void: use_wanted.emit(item))
