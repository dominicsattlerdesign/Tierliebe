extends OutdoorActivity
## Rennt ausgelassen ueber die Wiese.

func _init() -> void:
	likes = 0.19
	pause = 60.0


func wish() -> float:
	return super() if needs.value(&"energy") > 45.0 and needs.value(&"joy") > 40.0 else 0.0


func run() -> void:
	rest_after()
	pet.react(&"happy", 10.0)
	for i in randi_range(3, 4):
		var goal: Vector2 = here(GardenLayout.SUN.pick_random()) + Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0)) / outing.zoom
		if not await walk_to(world.map.nearest_free(goal), NAN, false, true):
			return
	needs.add(&"energy", -2.0)
	needs.add(&"joy", 6.0)
	await perform(&"joy")
