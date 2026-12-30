extends OutdoorActivity
## Macht es sich auf der Wiese gemuetlich, in der Sonne oder unter einem Baum: erst sitzen und schauen, dann legen.

func _init() -> void:
	likes = 0.2
	pause = 70.0


func wish() -> float:
	return super() + (0.08 if needs.value(&"energy") < 55.0 and outing.is_outside and _clock > _quiet_until else 0.0)


func run() -> void:
	rest_after()
	var spots: Array = GardenLayout.SHADE if randf() < 0.35 else GardenLayout.SUN
	var spot: Vector2 = here(spots.pick_random()) + Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)) / outing.zoom
	if not await walk_to(world.map.nearest_free(spot)):
		return
	if not await look_at_point(camera_spot() + Vector2(randf_range(-3, 3), 0)):
		return
	if not await posture(&"sit") or not await wait(randf_range(3.0, 6.0)):
		return
	pet.react(&"happy", 8.0)
	if pet.life.player.has_animation(&"lie"):
		if await posture(&"lie") and pet.life._gesture_player.has_animation(&"purr") and randf() < 0.5:
			pet.life.gesture(&"purr")
		await wait(randf_range(9.0, 18.0))
	else:
		# Wer nur schlafend liegt, doest ein wenig
		if await posture(&"sleep"):
			var left := randf_range(12.0, 20.0)
			while left > 0.0 and not cancelled:
				var tick: float = await brain.ticked
				left -= tick
				needs.add(&"energy", 0.25 * tick)
		pet.life.go_to(&"stand")
		while pet.life.posture != &"stand" or pet.life.is_acting():
			await brain.ticked
	needs.add(&"joy", 3.0)
