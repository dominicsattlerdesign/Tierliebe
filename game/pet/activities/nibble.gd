extends WaterActivity
## Zupft an den Wasserpflanzen.

@export var likes := 0.17
@export var pause := 28.0

var _quiet_until := 10.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func _plants() -> Array[Furnishing.Placed]:
	return world.furnishing.placed.filter(func(piece: Furnishing.Placed) -> bool: return piece.data.category == ItemData.Category.PLANT and not piece.data.floats)


func wish() -> float:
	return likes if _clock > _quiet_until and not needs.is_low(&"energy") and not _plants().is_empty() else 0.0


func run() -> void:
	_quiet_until = _clock + pause * randf_range(0.7, 1.4)
	var plants := _plants()
	if plants.is_empty():
		return
	var plant: Furnishing.Placed = plants.pick_random()
	var leaf := Vector3(plant.spot.x, randf_range(0.35, 0.85) * plant.bounds.end.y, plant.spot.y)
	var way := (Vector3(pet.model.position.x, 0, pet.model.position.z) - Vector3(leaf.x, 0, leaf.z)).normalized()
	if way == Vector3.ZERO:
		way = Vector3.BACK
	var beside := water.contain(leaf + way * (pet.animal.eat_reach + 0.12))
	if not await swim_to(water.nearest_open(beside), toward(beside, leaf)):
		return
	for i in randi_range(2, 3):
		if not await perform(&"eat_bite") or not await wait(0.3):
			return
	needs.add(&"joy", 1.5)
