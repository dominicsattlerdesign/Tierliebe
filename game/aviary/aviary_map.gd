class_name AviaryMap
extends RoomMap
## Boden und Luftraum einer Voliere. Zu Fuss gilt RoomMap, geflogen wird durch air.

## Was so hoch haengt, darunter laeuft der Papagei durch.
const WALK_UNDER := 1.1
## Halbe Spannweite: So weit bleiben Fliegende vom Gitter weg.
const WINGS := 0.56

var air: AirSpace


func _init(room_size: Vector2, height: float, walk_radius: float) -> void:
	air = AirSpace.new(room_size, height, WINGS)
	super(room_size, walk_radius)


func set_obstacles(obstacles: Array, gates: Array = []) -> void:
	super(obstacles.filter(func(box: Array) -> bool: return box.size() < 5 or box[4] < WALK_UNDER), gates)
	air.set_obstacles(obstacles)


## Zum Landen braucht er Platz fuer die Fluegel, deshalb nicht dicht am Gitter.
func random_point() -> Vector2:
	var half := size / 2.0 - Vector2.ONE * (WINGS + 0.06)
	for i in 40:
		var at := Vector2(randf_range(-half.x, half.x), randf_range(-half.y, half.y))
		if is_free(at):
			return at
	return super()
