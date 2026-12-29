class_name SaveMigration
## Bringt alte Spielstaende auf den heutigen Stand. Je Version ein Schritt; was ein Schritt nicht kennt, bleibt, wie es ist.

## Das Wohnzimmer bis Version 1.
const OLD_ROOM := Vector2(8.8, 7.0)
## Was naeher als so an einer Wand stand, steht auch im grossen Zimmer an ihr (Meter).
const NEAR_WALL := 0.8
## So genau muss etwas an seinem alten Anfangsplatz stehen, um an den neuen zu kommen. Gehege ruecken beim Wechsel auf
## eine groessere Ausfuehrung etwas, deshalb gilt fuer sie mehr.
const SAME_SPOT := 0.15
const SAME_SPOT_HOUSING := 1.0

## Anfangsplaetze bis Version 1: Moebel -> x, z.
const OLD_START: Dictionary[StringName, Vector2] = {
	&"sofa": Vector2(-1.5, -2.72), &"lamp": Vector2(0.85, -3.05), &"shelf": Vector2(2.1, -3.18), &"rug_round": Vector2(-0.1, 0.2),
	&"dresser": Vector2(-3.9, 0.3), &"plant": Vector2(-3.95, -3.05), &"food_mat": Vector2(-3.85, 2.15),
	&"bed_basic": Vector2(3.42, -1.6), &"bed_premium": Vector2(3.42, -1.6), &"armchair": Vector2(3.3, 1.75),
}
## Aufgabe des Geheges -> wo es bis Version 1 von selbst hinkam.
const OLD_HOUSING: Dictionary[StringName, Vector2] = {
	&"cage": Vector2(-1.0, 2.78), &"tank": Vector2(1.2, 3.0), &"aviary": Vector2(1.6, -2.0),
}


## room = das heutige Zimmer, start = seine Anfangseinrichtung [id, x, z, Grad], housing = Aufgabe -> [Ort, Drehung].
static func upgrade(saved: Dictionary, room: Vector2, start: Array, housing: Dictionary) -> Dictionary:
	if saved.is_empty() or int(saved.get("version", 1)) >= SaveFile.VERSION:
		return saved
	var out := saved.duplicate(true)
	if out.get("furniture") is Dictionary and out.furniture.get("placed") is Array:
		out.furniture.placed = _spread(out.furniture.placed, room, start, housing)
	return out


## Verteilt die Einrichtung im groesseren Zimmer. Nichts geht verloren und nichts steht ineinander.
static func _spread(placed: Array, room: Vector2, start: Array, housing: Dictionary) -> Array:
	var plan := Furnishing.new()
	plan.room_size = room
	var out := []
	# Erst, was einen festen Platz hat, dann der Rest drumherum
	var later := []
	for entry: Variant in placed:
		if not entry is Dictionary:
			continue
		var data := Catalog.find(StringName(str(entry.get("id", "")))) as FurnitureData
		var spot := Vector2(float(entry.get("x", 0.0)), float(entry.get("z", 0.0)))
		var turn := float(entry.get("yaw", 0.0))
		var home := _new_home(data, spot, turn, start, housing) if data != null else []
		if home.is_empty() or not plan.fits(data, home[0], deg_to_rad(home[1])):
			later.append([entry, data, spot, turn])
		else:
			out.append(_put(plan, entry, data, home[0], home[1]))
	for rest: Array in later:
		var data: FurnitureData = rest[1]
		if data == null:
			out.append(rest[0])
			continue
		var yaw := deg_to_rad(rest[3])
		var spot := plan.clamp_to_room(data, _shifted(data, rest[2], yaw, room), yaw)
		if not plan.fits(data, spot, yaw):
			var free := plan.find_space(data, spot, yaw)
			spot = spot if is_nan(free.x) else free
		out.append(_put(plan, rest[0], data, spot, rest[3]))
	plan.free()
	return out


## Stand es noch an seinem Anfangsplatz? Dann [neuer Ort, Grad], sonst leer.
static func _new_home(data: FurnitureData, spot: Vector2, turn: float, start: Array, housing: Dictionary) -> Array:
	if OLD_HOUSING.has(data.role) and housing.has(data.role):
		return housing[data.role] if spot.distance_to(OLD_HOUSING[data.role]) < SAME_SPOT_HOUSING and absf(turn) < 1.0 else []
	if not OLD_START.has(data.id) or spot.distance_to(OLD_START[data.id]) > SAME_SPOT:
		return []
	for entry: Array in start:
		if (Catalog.find(StringName(entry[0])) as FurnitureData).role == data.role and data.role != &"" or StringName(entry[0]) == data.id:
			return [Vector2(entry[1], entry[2]), entry[3]]
	return []


## Was an einer Wand stand, bleibt an ihr; was mitten im Zimmer stand, behaelt seinen Abstand zur Mitte.
static func _shifted(data: FurnitureData, spot: Vector2, yaw: float, room: Vector2) -> Vector2:
	var reach := Vector2.ZERO
	for corner: Vector2 in [data.footprint / 2.0, data.footprint * Vector2(0.5, -0.5)]:
		reach = reach.max(corner.rotated(-yaw).abs())
	for axis in 2:
		if OLD_ROOM[axis] / 2.0 - absf(spot[axis]) - reach[axis] < NEAR_WALL:
			spot[axis] += signf(spot[axis]) * (room[axis] - OLD_ROOM[axis]) / 2.0
	return spot


static func _put(plan: Furnishing, entry: Dictionary, data: FurnitureData, spot: Vector2, turn: float) -> Dictionary:
	var piece := Furnishing.Placed.new()
	piece.data = data
	piece.spot = spot
	piece.yaw = deg_to_rad(turn)
	plan.placed.append(piece)
	var moved := entry.duplicate()
	moved.merge({"x": spot.x, "z": spot.y, "yaw": turn}, true)
	return moved
