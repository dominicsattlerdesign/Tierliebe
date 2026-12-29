extends OutdoorActivity
## Entdeckt einen Schmetterling: schaut ihm nach, folgt ihm ein Stueck und huepft oder schleicht. Erwischt wird keiner.

## Weiter laeuft es ihm auf einmal nicht nach.
const FOLLOWS := 6.0


func _init() -> void:
	likes = 0.22
	pause = 55.0


func wish() -> float:
	return super() if outing.garden.is_built() and not world.is_dusk_or_night() else 0.0


func run() -> void:
	rest_after()
	var flier := outing.garden.butterflies.nearest(pet.model.global_position)
	var where := func() -> Vector2:
		var at := outing.home.to_local(flier.node.global_position)
		return Vector2(at.x, at.z)
	var eyes := gaze()
	if eyes != null:
		eyes.watch_thing(func() -> Vector3: return flier.node.global_position)
	pet.react(&"curious", 7.0)
	if await look_at_point(where.call()) and await wait(randf_range(1.0, 2.5)):
		for i in randi_range(2, 3):
			var there: Vector2 = where.call()
			var close := 1.5
			if pet.spot().distance_to(there) > close + 0.5:
				if not await walk_to(world.map.nearest_free(world.map.keep_inside(pet.spot().move_toward(there, minf(FOLLOWS, pet.spot().distance_to(there) - close)))), NAN, false, i > 0):
					break
			if not await look_at_point(where.call()):
				break
			if pet.life.player.has_animation(&"sneak") and world.map.is_free(pet.spot().move_toward(where.call(), 0.9)):
				if not await perform_moving(&"sneak", preload("res://game/pet/activities/stalk.gd").crept):
					break
			if randf() < 0.6 and not await show([&"bat", &"play"]):
				break
			if not await wait(randf_range(0.8, 2.0)):
				break
	if eyes != null:
		eyes.rest()
	if not cancelled:
		needs.add(&"joy", 6.0)
		pet.react(&"happy", 4.0)
