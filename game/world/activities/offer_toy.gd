class_name OfferToy
extends OutdoorActivity
## Holt von selbst ein Spielzeug aus dem Korb und legt es dem Kind vor die Fuesse: Es moechte spielen.

## Dieses Tier hat es herausgeholt.
signal offered(toy: LooseToy)

## Lose Spielsachen aus dem Inventar, mit denen es etwas anfangen kann, die aber gerade nirgends liegen; setzt der Raum.
var in_basket: Callable = func() -> Array[ToyData]: return [] as Array[ToyData]
## Legt ein Spielzeug auf die Wiese; setzt der Raum.
var take_out: Callable = func(_toy: ToyData, _at: Vector3) -> LooseToy: return null


func _init() -> void:
	likes = 0.19
	pause = 130.0


func _basket() -> Furnishing.Placed:
	return outing.mirror.find_role(&"toy_basket")


func wish() -> float:
	return super() if needs.value(&"energy") > 50.0 and outing.home.is_visited and _basket() != null and not in_basket.call().is_empty() else 0.0


func run() -> void:
	rest_after()
	var basket := _basket()
	if basket == null:
		return
	var place := world.beside(basket, pet.animal.eat_reach)
	if not await walk_to(place.spot, place.yaw, true, true) or not await perform(&"sniff"):
		return
	var choice: Array[ToyData] = in_basket.call()
	if choice.is_empty():
		return
	var toy: LooseToy = take_out.call(choice.pick_random(), outing.home.to_global(pet.model.position + Vector3.UP * 0.4))
	if toy == null:
		return
	var chase := brain.get_node_or_null(^"ChaseToy") as ChaseToy
	if chase != null and await chase.bring(toy, self):
		offered.emit(toy)
		await perform(&"bark")
