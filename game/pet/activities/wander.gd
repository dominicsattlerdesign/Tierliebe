extends PetActivity
## Streift durch den Raum. Froehliche Tiere tun das oefter und rennen auch mal.


func wish() -> float:
	if needs.is_low(&"energy"):
		return 0.04
	# Im trueben Wasser mag niemand weit schwimmen
	if needs.is_low(&"water"):
		return 0.07
	var lively := 1.25 if pet.animal.nocturnal and world.is_dusk_or_night() else 1.0
	return remap(needs.value(&"joy"), 0.0, 100.0, 0.03, 0.17) * lively


func run() -> void:
	var lively := needs.value(&"joy") > 70.0 and needs.value(&"energy") > 50.0
	for i in 2 if lively else 1:
		if not await walk_to(world.map.random_point(), NAN, false, lively and randf() < 0.5):
			return
	if lively and randf() < 0.35:
		await perform(&"joy")
	await wait(randf_range(1.0, 3.0))
