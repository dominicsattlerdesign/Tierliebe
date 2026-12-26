extends PetActivity
## Streift durch den Raum. Froehliche Tiere tun das oefter und rennen auch mal.


func wish() -> float:
	if needs.is_low(&"energy"):
		return 0.04
	return remap(needs.value(&"joy"), 0.0, 100.0, 0.03, 0.17)


func run() -> void:
	var lively := needs.value(&"joy") > 70.0 and needs.value(&"energy") > 50.0
	for i in 2 if lively else 1:
		if not await walk_to(world.map.random_point(), NAN, false, lively and randf() < 0.5):
			return
	if lively and randf() < 0.35:
		await perform(&"joy")
	await wait(randf_range(1.0, 3.0))
