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
