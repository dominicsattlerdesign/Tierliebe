extends OutdoorActivity
## Dreht eine Runde am Zaun entlang, schnuppert unterwegs und schaut nach dem Rechten.

const ROUND := [Vector2(9.8, 6.3), Vector2(9.6, 0.4), Vector2(2.0, -6.9), Vector2(-3.0, -6.6), Vector2(-9.6, 0.6), Vector2(-9.4, 6.2), Vector2(-1.0, 6.4)]


func _init() -> void:
	likes = 0.17
	pause = 95.0


func run() -> void:
	rest_after()
	var nearest := 0
	for i in ROUND.size():
		if here(ROUND[i]).distance_to(pet.spot()) < here(ROUND[nearest]).distance_to(pet.spot()):
			nearest = i
	var way := 1 if randf() < 0.5 else -1
	for i in 3:
		if not await walk_to(world.map.nearest_free(here(ROUND[posmod(nearest + way * i, ROUND.size())]))):
			return
		if not await perform(&"sniff" if i != 1 else &"peek"):
			return
	needs.add(&"joy", 2.0)
