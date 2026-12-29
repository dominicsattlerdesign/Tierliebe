extends "res://game/pet/activities/visit_player.gd"
## Draussen setzt sich der Vogel zum Gruessen auf den Platz, der dem Kind am naechsten ist, statt auf den Boden.


func _approach(asked: bool) -> bool:
	var aviary := world.home as Aviary
	if not aviary.is_away():
		return await super(asked)
	var flyer := pet.walker as PetFlyer
	var near := world.spot_near_player()
	flyer.go_near(Vector3(near.x, 4.0, near.y))
	var ok: bool = await flyer.finished
	return ok and not cancelled
