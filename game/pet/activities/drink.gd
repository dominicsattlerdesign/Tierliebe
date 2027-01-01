extends PetActivity
## Geht zum Wasser und trinkt.

signal drunk

const SIPS := 3
const POINTS_PER_SIP := 18.0


func wish() -> float:
	if not world.feeding.has_water() or needs.value(&"thirst") > 80.0:
		return 0.0
	return remap(needs.value(&"thirst"), 0.0, 80.0, 0.93, 0.2)


func can_be_interrupted() -> bool:
	return false


func run() -> void:
	if not world.feeding.has_water():
		return
	var place := world.water_spot(pet.animal.drink_reach)
	if place.is_empty():
		# Da ist gerade jemand anders. Im Weg stehen bleiben darf es nicht, sonst warten zwei aufeinander
		if await walk_to(world.waiting_spot()):
			await wait(1.5)
		return
	if not await walk_to(place.spot, place.yaw, true, needs.is_low(&"thirst")):
		return
	pet.life.drink(SIPS)
	var sip := func(_left: int) -> void:
		if world.feeding.drink_some(0.2):
			needs.add(&"thirst", POINTS_PER_SIP)
			for need in world.feeding.water_bowl_item().effects:
				needs.add(need, world.feeding.water_bowl_item().effects[need] / SIPS)
	pet.life.sip_taken.connect(sip)
	await act_done()
	pet.life.sip_taken.disconnect(sip)
	drunk.emit()
	if not cancelled:
		await wait(1.5)
