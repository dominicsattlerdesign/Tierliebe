extends PetActivity
## Rennt zum Spielzeug und spielt damit. Ohne Spielzeug tollt ein froehliches Tier auch allein herum.

signal played(item: ItemData)

## Runden, die es auf Wunsch des Kindes spielt.
@export var rounds := 2

var _asked := false
var _quiet_until := 0.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func ask() -> void:
	_asked = true


func wish() -> float:
	if _clock < _quiet_until or needs.value(&"energy") < 45.0 or needs.is_low(&"hunger") or needs.is_low(&"thirst"):
		return 0.0
	return 0.2 if needs.value(&"joy") > 60.0 and world.toys.has_toy() else 0.0


func run() -> void:
	var asked := _asked
	_asked = false
	_quiet_until = _clock + 45.0
	if not world.toys.has_toy():
		await perform(&"play")
		return
	for i in rounds if asked else 1:
		if not world.toys.has_toy():
			return
		# Erst schauen, wo das Spielzeug zur Ruhe kommt
		await wait(0.4)
		var reach := 0.62
		var toy := world.toys.spot()
		var yaw := PetWalker.yaw_to(pet.spot(), toy)
		if pet.spot().distance_to(toy) > reach + 0.15 or not world.map.is_free(pet.spot()):
			if not await walk_to(_beside(toy, reach), NAN, false, true):
				return
			yaw = PetWalker.yaw_to(pet.spot(), world.toys.spot())
		pet.walker.face(yaw)
		if not await pet.walker.finished or cancelled:
			return
		world.toys.nudge_after(1.9, pet.model.global_basis.z)
		pet.react(&"happy", 6.0)
		if not await perform(&"play"):
			return
		var item := world.toys.item
		if item == null:
			return
		for need in item.effects:
			needs.add(need, item.effects[need] / rounds)
		needs.add(&"energy", -2.5)
		if i == 0 or not asked:
			played.emit(item)
	if asked and not cancelled:
		await perform(&"joy")


func _beside(toy: Vector2, reach: float) -> Vector2:
	var back := (pet.spot() - toy).normalized()
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, PI]:
		var at := toy + back.rotated(turn) * reach
		if world.map.is_free(at):
			return at
	return world.map.nearest_free(toy)
