class_name ItemTray
extends PanelContainer
## Leiste ueber den Pflegeknoepfen: zeigt, was man von einer Sorte besitzt. Antippen oder in den Raum ziehen.

## Der Finger ist unten; so laesst sich das Ding gleich herausziehen.
signal picked(item: ItemData)
signal shop_wanted(category: ItemData.Category)

## Gezeigte Sorten; mehrere nur beim Einrichten.
var categories: Array[ItemData.Category] = [ItemData.Category.FOOD]
var habitat: StringName = &"living_room"
var inventory: Inventory
## Beim Spielen: nur Spielzeug, das man in die Hand nimmt. Beim Einrichten: nur solches, das man aufstellt.
var for_playing := false
## Fuer Moebel: wie viele noch im Lager sind.
var amount_of: Callable = func(item: ItemData) -> int: return inventory.count(item.id)

var _row := HBoxContainer.new()


func _init() -> void:
	add_theme_stylebox_override("panel", UiLook.box(UiLook.CREAM, 30, 12))
	_row.add_theme_constant_override("separation", 10)
	add_child(_row)
	visible = false


func open(new_categories: Array[ItemData.Category]) -> void:
	categories = new_categories
	visible = true
	refresh()


func refresh() -> void:
	if not visible:
		return
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	for category in categories:
		for item in inventory.owned(category, habitat):
			var amount: int = amount_of.call(item)
			if amount > 0 and (category != ItemData.Category.TOY or item is ToyData == for_playing):
				_row.add_child(_tile(item, amount))
	var more := Button.new()
	more.custom_minimum_size = Vector2(92, 104)
	more.text = "Zum\nShop"
	more.add_theme_font_size_override("font_size", 18)
	UiLook.tint(more, UiLook.SAND)
	more.pressed.connect(func() -> void: shop_wanted.emit(categories[0]))
	_row.add_child(more)
	reset_size()


func _tile(item: ItemData, amount: int) -> Button:
	var tile := Button.new()
	tile.custom_minimum_size = Vector2(104, 104)
	tile.tooltip_text = item.title
	tile.icon = item.icon
	tile.expand_icon = true
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiLook.tint(tile, Color.WHITE, UiLook.BROWN, 22, 8)
	tile.button_down.connect(func() -> void: picked.emit(item))
	if item.is_consumable() or amount > 1:
		var badge := UiLook.label(str(amount), 17, Color.WHITE, true)
		badge.add_theme_stylebox_override("normal", UiLook.box(UiLook.TEAL, 13, 5, 0))
		badge.custom_minimum_size = Vector2(27, 0)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		badge.position += Vector2(5, -5)
		tile.add_child(badge)
	return tile
