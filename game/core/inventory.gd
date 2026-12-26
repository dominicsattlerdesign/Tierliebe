class_name Inventory
extends Node
## Muenzen, Besitz und was gerade angelegt oder aufgestellt ist. Verbrauchsware zaehlt in Portionen.

signal changed
signal coins_changed(coins: int)
signal equipped_changed(slot: StringName, item: ItemData)

const MOST_COINS := 999999

var coins := 0

var _counts: Dictionary[StringName, int] = {}
var _equipped: Dictionary[StringName, StringName] = {}
## Gegenstaende aus dem Spielstand, die diese Version nicht kennt; sie bleiben erhalten.
var _unknown := {}


func count(id: StringName) -> int:
	return _counts.get(id, 0)


func owns(id: StringName) -> bool:
	return count(id) > 0


## Alles, was man besitzt, nach Preis sortiert.
func owned(category: ItemData.Category, habitat: StringName = &"living_room") -> Array[ItemData]:
	return Catalog.in_category(category, habitat).filter(func(item: ItemData) -> bool: return owns(item.id))


func add(id: StringName, amount := 1) -> void:
	if amount > 0:
		_counts[id] = count(id) + amount
		changed.emit()


## Nimmt etwas weg; false, wenn nicht genug da ist.
func take(id: StringName, amount := 1) -> bool:
	if amount <= 0 or count(id) < amount:
		return false
	_counts[id] -= amount
	if _counts[id] == 0:
		_counts.erase(id)
	changed.emit()
	return true


func earn(amount: int) -> void:
	if amount > 0:
		coins = mini(coins + amount, MOST_COINS)
		coins_changed.emit(coins)


func pay(amount: int) -> bool:
	if amount < 0 or coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	return true


func equipped(slot: StringName) -> ItemData:
	return Catalog.find(_equipped[slot]) if _equipped.has(slot) else null


func is_equipped(item: ItemData) -> bool:
	return item.slot != &"" and _equipped.get(item.slot, &"") == item.id


func equip(item: ItemData) -> void:
	if item.slot != &"" and owns(item.id):
		_equipped[item.slot] = item.id
		equipped_changed.emit(item.slot, item)


func unequip(slot: StringName) -> void:
	if _equipped.erase(slot):
		equipped_changed.emit(slot, null)


func to_save() -> Dictionary:
	var items := _unknown.duplicate()
	for id in _counts:
		items[String(id)] = _counts[id]
	var worn := {}
	for slot in _equipped:
		worn[String(slot)] = String(_equipped[slot])
	return {"coins": coins, "items": items, "equipped": worn}


func from_save(saved: Dictionary) -> void:
	coins = clampi(int(saved.get("coins", 0)), 0, MOST_COINS)
	_counts.clear()
	_equipped.clear()
	_unknown.clear()
	var items: Dictionary = saved.get("items", {})
	for id: String in items:
		if Catalog.find(id) == null:
			_unknown[id] = items[id]
		elif int(items[id]) > 0:
			_counts[StringName(id)] = int(items[id])
	var worn: Dictionary = saved.get("equipped", {})
	for slot: String in worn:
		if owns(StringName(str(worn[slot]))):
			_equipped[StringName(slot)] = StringName(str(worn[slot]))
	changed.emit()
	coins_changed.emit(coins)
