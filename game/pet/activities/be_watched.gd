extends WaterActivity
## Das Kind schaut zu: Er kommt an die Scheibe, zeigt Kunststuecke und fuehlt sich gesehen.

signal shown

const TRICKS: Array[StringName] = [&"inspect", &"bubbles", &"joy"]
## Zuneigung und Freude je Sekunde.
const AFFECTION := 0.7
const JOY := 0.35


func can_be_interrupted() -> bool:
	return false


func run() -> void:
	var spot := world.spot_near_player()
	if not await swim_to(water.nearest_open(Vector3(spot.x, water.in_layer(water.depth * 0.5), spot.y)), NAN, false, true):
		return
	await look_at_point(camera_spot())
	pet.react(&"happy", 12.0)
	for trick in TRICKS:
		if cancelled or needs.is_low(&"energy") and trick == &"joy":
			break
		pet.life.act(trick)
		var left := 3.6
		while left > 0.0 and not cancelled:
			var delta: float = await brain.ticked
			left -= delta
			needs.add(&"affection", AFFECTION * delta)
			needs.add(&"joy", JOY * delta)
	shown.emit()
