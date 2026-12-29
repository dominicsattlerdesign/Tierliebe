class_name BirdActivity
extends PetActivity
## Grundlage fuer Verhalten, die nur ein Vogel in der Voliere kann.

var flyer: PetFlyer:
	get: return pet.walker as PetFlyer
var aviary: Aviary:
	get: return world.home as Aviary


func fly_to(seat: PetFlyer.Seat, toward := Vector2.INF) -> bool:
	if cancelled:
		return false
	flyer.fly_to(seat, camera_spot() if toward == Vector2.INF else toward)
	var ok: bool = await flyer.finished
	return ok and not cancelled


## Irgendein Sitzplatz, moeglichst nicht der, auf dem er schon sitzt; null ohne Stangen.
func some_seat() -> PetFlyer.Seat:
	var all := aviary.seats().filter(func(seat: PetFlyer.Seat) -> bool:
		return flyer.seat == null or seat.piece != flyer.seat.piece or seat.index != flyer.seat.index)
	if all.is_empty():
		return null
	# Auf Aesten, Stangen und Schaukeln sitzt er lieber als auf Sofa und Regal
	var favourites := all.filter(func(seat: PetFlyer.Seat) -> bool: return seat.piece.data.category != ItemData.Category.FURNITURE and seat.piece.data.role != &"aviary")
	return favourites.pick_random() if not favourites.is_empty() and randf() < 0.65 else all.pick_random()
