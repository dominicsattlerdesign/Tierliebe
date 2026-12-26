extends PetActivity
## Nichts Besonderes: stehen, sitzen, sich umsehen.

var _sit_next := false


func wish() -> float:
	return 0.12 if needs.is_low(&"energy") or needs.is_low(&"joy") else 0.08


func run() -> void:
	_sit_next = not _sit_next or needs.is_low(&"energy")
	if _sit_next:
		await posture(&"sit")
	else:
		await posture(&"stand")
	if needs.value(&"energy") < 45.0 and randf() < 0.7:
		pet.life.gesture(&"yawn")
	await wait(randf_range(5.0, 10.0))
