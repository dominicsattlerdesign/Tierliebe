class_name FlightMap
extends AviaryMap
## Boden und Luftraum des Wohnzimmers in den Metern des Papageis. Was im Weg ist, liest es aus der Einrichtung.

var scale_in_room := 1.0


func _init(room_size: Vector2, height: float, walk_radius: float, new_scale: float) -> void:
	scale_in_room = new_scale
	super(room_size / new_scale, height / new_scale, walk_radius)
	air = RoomAir.new(size, height / new_scale)


## own = die Voliere, aus der er kommt; door_in und door_out: Punkte beiderseits ihrer Tuer.
func read(room: Furnishing, own: Furnishing.Placed, door_in: Vector3, door_out: Vector3) -> void:
	var on_floor := room.obstacles().map(func(box: Array) -> Array: return _small(box))
	set_obstacles(on_floor)
	var solid: Array = []
	for piece in room.placed:
		if piece.data.flat:
			continue
		for part in piece.data.solid_parts(piece.bounds):
			var middle := part.get_center()
			solid.append(_small([piece.beside(Vector2(middle.x, middle.z)), Vector2(part.size.x, part.size.z), piece.yaw, part.end.y, maxf(part.position.y, 0.0)]))
	air.set_obstacles(solid)
	var sky := air as RoomAir
	sky.cage = _small([own.spot, Vector2(own.bounds.size.x, own.bounds.size.z), own.yaw, own.bounds.end.y])
	sky.door_inside = door_in
	sky.door_outside = door_out


func _small(box: Array) -> Array:
	var out := [box[0] / scale_in_room, box[1] / scale_in_room, box[2], box[3] / scale_in_room]
	if box.size() > 4:
		out.append(box[4] / scale_in_room)
	return out
