extends OutdoorActivity
## Geht zu einem Beet und schnuppert an den Blumen.

var _last := -1


func _init() -> void:
	likes = 0.22
	pause = 45.0


func run() -> void:
	rest_after()
	var order := range(GardenLayout.FLOWERS.size())
	order.erase(_last)
	order.sort_custom(func(a: int, b: int) -> bool: return here(GardenLayout.FLOWERS[a][0]).distance_to(pet.spot()) < here(GardenLayout.FLOWERS[b][0]).distance_to(pet.spot()))
	var pick: int = order[randi() % 3]
	_last = pick
	var flower: Vector2 = here(GardenLayout.FLOWERS[pick][1])
	var stand := here(GardenLayout.FLOWERS[pick][0])
	# Bis dicht an den Rand des Beets
	stand = stand.move_toward(flower, maxf(stand.distance_to(flower) - pet.animal.eat_reach - 0.42 / outing.zoom * 0.5, 0.0))
	if not await walk_to(world.map.nearest_free(stand)):
		return
	if not await look_at_point(flower):
		return
	var eyes := gaze()
	if eyes != null:
		eyes.watch_thing(func() -> Vector3: return Vector3(flower.x, 0.0, flower.y) * outing.zoom + Vector3.UP * 0.3)
	pet.react(&"curious", 6.0)
	if await wait(1.2) and await show([&"sniff", &"ear_twitch_L"]):
		await wait(randf_range(1.5, 3.0))
	if eyes != null:
		eyes.rest()
	if not cancelled:
		needs.add(&"joy", 4.0)
		pet.react(&"happy", 4.0)
