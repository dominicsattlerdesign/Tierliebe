extends WaterActivity
## Schwimmt von Flocke zu Flocke und saugt sie ein, an der Oberflaeche, unterwegs oder am Boden.

signal eaten(item: ItemData)

## Vom Koerper bis vor das Maul, und wie weit er noch heransaugen kann.
const REACH := 0.62
const SUCKS_FROM := 0.75
## Dann ist das Stueck im Maul (Sekunden im Clip eat_bite).
const SWALLOWED_AT := 0.30


func wish() -> float:
	if not world.feeding.has_food() or needs.value(&"hunger") > 85.0:
		return 0.0
	return remap(needs.value(&"hunger"), 0.0, 85.0, 0.95, 0.3)


func can_be_interrupted() -> bool:
	return false


func run() -> void:
	var feeding := world.feeding as FishFeeding
	var item := feeding.food
	var misses := 0
	pet.react(&"curious", 4.0)
	while feeding.has_food() and not cancelled and misses < 6:
		var bit := feeding.nearest_bit(pet.mouth_position())
		if not bit.wet:
			await wait(0.2)
			continue
		if not await _reach(bit):
			misses += 1
			continue
		if not is_instance_valid(bit.node) or not bit in feeding.bits:
			continue
		if pet.mouth_position().distance_to(bit.node.position) > SUCKS_FROM:
			misses += 1
			continue
		pet.life.act(&"eat_bite")
		var last := await _suck_in(bit)
		for need in item.effects:
			needs.add(need, item.effects[need] / FishFeeding.BITS)
		if last:
			eaten.emit(item)
		await act_done()
	if misses == 0 and not cancelled:
		pet.react(&"happy", 4.0)
		await perform(&"joy")
	elif misses >= 6:
		# Etwas liegt, wo er nicht hinkommt: Es loest sich auf, statt ewig zu locken
		feeding.clear_food()


## Bis vor das Stueck, die Nase darauf gerichtet.
func _reach(bit: FishFeeding.Bit) -> bool:
	var goal := bit.node.position
	var here := pet.model.position
	var yaw := toward(here, goal) if Vector2(goal.x - here.x, goal.z - here.z).length() > 0.25 else pet.model.rotation.y
	var limit := water.size / 2.0 - Vector2.ONE * 0.9
	var best := Vector3.ZERO
	var nose_up := 0.0
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2, PI]:
		var way := Vector3(sin(yaw + turn), 0, cos(yaw + turn))
		var level := clampf(goal.y + 0.05, water.lowest() + 0.05, water.highest())
		nose_up = clampf(asin(clampf((goal.y - level) / REACH, -0.75, 0.75)), -0.85, 0.85)
		best = goal - way * REACH * cos(nose_up)
		best.y = level
		if absf(best.x) < limit.x and absf(best.z) < limit.y:
			yaw += turn
			break
	return await swim_to(best, yaw, true, needs.is_low(&"hunger"), here.distance_to(best) < 0.8, nose_up)


func _suck_in(bit: FishFeeding.Bit) -> bool:
	var time := 0.0
	var patience := 3.0
	while pet.life.current_act() != &"eat_bite" and patience > 0.0:
		patience -= await brain.ticked
	while time < SWALLOWED_AT and is_instance_valid(bit.node):
		time += await brain.ticked
		bit.node.position = bit.node.position.lerp(pet.mouth_position() + pet.model.basis.z * 0.04, clampf(time / SWALLOWED_AT, 0.0, 1.0) ** 2)
	return (world.feeding as FishFeeding).swallow(bit) if bit in (world.feeding as FishFeeding).bits else false
