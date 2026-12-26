class_name Shop
extends Node
## Verkauft Gegenstaende gegen Spielmuenzen.

signal bought(item: ItemData)

enum Result { OK, TOO_EXPENSIVE, ALREADY_OWNED, NOT_FOR_SALE }

## Wer nichts mehr zu fuettern hat und sich nichts leisten kann, bekommt dieses Futter geschenkt.
@export var gift_food: StringName = &"food_dry"

@export var inventory: Inventory


func price_of(item: ItemData) -> int:
	return 0 if item.id == gift_food and _needs_gift(item) else item.price


func check(item: ItemData) -> Result:
	if item == null or not item.for_sale:
		return Result.NOT_FOR_SALE
	if not item.is_consumable() and item.category != ItemData.Category.FURNITURE and inventory.owns(item.id):
		return Result.ALREADY_OWNED
	return Result.OK if inventory.coins >= price_of(item) else Result.TOO_EXPENSIVE


## Bezahlt und legt den Gegenstand ins Inventar, beides oder keins von beidem.
func buy(item: ItemData) -> Result:
	var result := check(item)
	if result == Result.OK and inventory.pay(price_of(item)):
		inventory.add(item.id, maxi(item.portions, 1))
		bought.emit(item)
	return result


func _needs_gift(item: ItemData) -> bool:
	return inventory.coins < item.price and inventory.owned(ItemData.Category.FOOD).is_empty()
