extends PetActivity
## Geht zum gefuellten Napf und frisst.

signal eaten(item: ItemData)

const BITES := 3


func wish() -> float:
	if not world.feeding.has_food() or needs.value(&"hunger") > 85.0:
		return 0.0
	return remap(needs.value(&"hunger"), 0.0, 85.0, 0.95, 0.3)


func can_be_interrupted() -> bool:
	return false


func run() -> void:
	if not world.feeding.has_food():
		return
	var place := world.feeding.food_spot(pet.animal.eat_reach)
	if not await walk_to(place.spot, place.yaw, true, needs.is_low(&"hunger")):
		return
	var item := world.feeding.food
	if item == null:
		return
	pet.life.eat(maxi(roundi(world.feeding.food_level * BITES), 1))
	var bite := func(_left: int) -> void:
		world.feeding.eat_some(1.0 / BITES)
		for need in item.effects:
			needs.add(need, item.effects[need] / BITES)
		var bowl := world.feeding.food_bowl_item()
		for need in bowl.effects:
			needs.add(need, bowl.effects[need] / BITES)
	pet.life.bite_taken.connect(bite)
	await act_done()
	pet.life.bite_taken.disconnect(bite)
	if world.feeding.food_level < 0.05:
		world.feeding.clear_food()
		eaten.emit(item)
	if not cancelled:
		pet.react(&"happy", 4.0)
		await wait(2.5)
