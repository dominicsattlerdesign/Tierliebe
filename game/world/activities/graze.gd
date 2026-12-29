extends OutdoorActivity
## Grast: senkt den Kopf, rupft ein paar Halme, geht ein Stueck weiter. Das stillt nur den kleinen Hunger.

const FULL := 60.0


func _init() -> void:
	likes = 0.2
	pause = 40.0


func run() -> void:
	rest_after()
	for i in randi_range(1, 3):
		var spot := pet.spot() + Vector2.from_angle(pet.model.rotation.y * -1.0 + PI / 2 + randf_range(-0.9, 0.9)) * randf_range(0.8, 2.2) if i > 0 else world.map.random_point()
		if not await walk_to(world.map.nearest_free(world.map.keep_inside(spot))):
			return
		if not await perform(&"graze"):
			return
		needs.add(&"hunger", minf(2.5, maxf(FULL - needs.value(&"hunger"), 0.0)))
		needs.add(&"joy", 1.5)
