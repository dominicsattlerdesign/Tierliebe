class_name Shop
extends Node
## Verkauft Gegenstaende gegen Spielmuenzen.

signal bought(item: ItemData)

enum Result { OK, TOO_EXPENSIVE, ALREADY_OWNED, NOT_FOR_SALE, NOT_NOW }

## Wer nichts mehr zu fuettern hat und sich nichts leisten kann, bekommt dieses Futter geschenkt.
@export var gift_foods: Array[StringName] = [&"food_dry", &"ham_food_mix", &"fish_food_simple", &"bird_food_seeds", &"pig_food_pellets", &"cat_food_dry", &"dog_food_dry", &"ter_food_eggs"]

## Davon darf man mehrere haben.
const MANY: Array[ItemData.Category] = [ItemData.Category.FURNITURE, ItemData.Category.DECOR, ItemData.Category.PLANT, ItemData.Category.PERCH, ItemData.Category.CLIMB]

@export var inventory: Inventory

## Wie oft man von etwas eins haben darf, das man sonst nur einmal kauft: einmal je Terrarium. Setzt der Raum.
var homes_for: Callable = func(_item: ItemData) -> int: return 1
## Sagt, warum etwas gerade nicht gekauft werden kann (Satz fuer das Kind), sonst "". Setzt der Raum.
var hindrance: Callable = func(_item: ItemData) -> String: return ""


func price_of(item: ItemData) -> int:
	return 0 if item.id in gift_foods and _needs_gift(item) else item.price


func check(item: ItemData) -> Result:
	if item == null or not item.for_sale:
		return Result.NOT_FOR_SALE
	if not item.is_consumable() and not item.category in MANY and not (item is PetItemData and item.several) and inventory.count(item.id) >= homes_for.call(item):
		return Result.ALREADY_OWNED
	if inventory.coins < price_of(item):
		return Result.TOO_EXPENSIVE
	return Result.OK if hindrance.call(item) == "" else Result.NOT_NOW


## Bezahlt und legt den Gegenstand ins Inventar, beides oder keins von beidem.
func buy(item: ItemData) -> Result:
	var result := check(item)
	if result == Result.OK and inventory.pay(price_of(item)):
		inventory.add(item.id, maxi(item.portions, 1))
		bought.emit(item)
	return result


func _needs_gift(item: ItemData) -> bool:
	return inventory.coins < item.price and inventory.owned(ItemData.Category.FOOD, item.habitat).is_empty()
