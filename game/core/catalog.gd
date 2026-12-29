class_name Catalog
## Kennt alle Gegenstaende: laedt jede .tres aus game/data/items.

const FOLDER := "res://game/data/items"

static var _items: Dictionary[StringName, ItemData] = {}


static func all() -> Array[ItemData]:
	if _items.is_empty():
		for file in ResourceLoader.list_directory(FOLDER):
			var item := load(FOLDER.path_join(file)) as ItemData if file.ends_with(".tres") else null
			if item != null:
				if _items.has(item.id):
					push_warning("Catalog: '%s' gibt es doppelt." % item.id)
				_items[item.id] = item
	var sorted: Array[ItemData] = _items.values()
	sorted.sort_custom(func(a: ItemData, b: ItemData) -> bool:
		return a.price < b.price if a.price != b.price else String(a.id) < String(b.id))
	return sorted


static func find(id: StringName) -> ItemData:
	if _items.is_empty():
		all()
	return _items.get(id)


## Alles einer Sorte, das in diesen Lebensraum passt.
static func in_category(category: ItemData.Category, habitat: StringName = &"living_room") -> Array[ItemData]:
	var found := all().filter(func(item: ItemData) -> bool: return item.category == category and (item.fits_habitat(habitat) or item.made_for == habitat))
	if category == ItemData.Category.SURFACE:
		# Erst alle Tapeten, dann alle Boeden
		return found.filter(func(item: ItemData) -> bool: return item.slot == &"wallpaper") + found.filter(func(item: ItemData) -> bool: return item.slot != &"wallpaper")
	if category == ItemData.Category.TOY:
		# Was eigens fuer dieses Zuhause gemacht ist, zuerst
		return found.filter(func(item: ItemData) -> bool: return item.habitat != ItemData.ANYWHERE) + found.filter(func(item: ItemData) -> bool: return item.habitat == ItemData.ANYWHERE)
	return found
