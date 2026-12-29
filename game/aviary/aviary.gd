class_name Aviary
extends Enclosure
## Die Voliere als Zuhause: drei Groessen, Boden zum Laufen und Luft zum Fliegen. Was drin haengt und worauf man
## sitzen kann, steht in FurnitureData. Welcher Vogel darin lebt, steht wie bei jedem Tier in AnimalData.

## Hoehe der Voliere, fuer die HabitatData.view gemacht ist.
const VIEW_HEIGHT := 1.42

## Innenhoehe in den Metern des Vogels.
var height := 4.4

var flyer: PetFlyer:
	get: return pet.walker as PetFlyer


func connect_parts(camera: Camera3D) -> void:
	super(camera)
	flyer.seats = seats
	var grip := PerchGrip.new()
	grip.name = "PerchGrip"
	grip.flyer = flyer
	pet.skeleton.add_child.call_deferred(grip)


func _make_map() -> RoomMap:
	return AviaryMap.new(size, height, animal.walk_radius)


func _measure() -> void:
	super()
	height = housing.inside.y / scale_in_room


func _use_size() -> void:
	super()
	furnishing.ceiling = height


func view() -> CameraView:
	var fitted := super()
	var k := maxf(housing.inside.y / VIEW_HEIGHT, 1.0) / maxf(pow(housing.inside.x / view_for, 0.85), 1.0)
	if k > 1.0:
		for length: StringName in [&"distance", &"max_distance", &"decorate_distance"]:
			fitted.set(length, fitted.get(length) * k)
	return fitted


## Alle freien Sitzplaetze.
func seats() -> Array[PetFlyer.Seat]:
	var out: Array[PetFlyer.Seat] = []
	for piece in furnishing.placed:
		for i in piece.data.perches.size():
			out.append(PetFlyer.Seat.of(piece, i))
	return out


## Antippen: Schaukel, Spielzeug oder Stange.
func tapped(from: Vector3, direction: Vector3) -> bool:
	if not pet.touch(from, direction).is_empty():
		return false
	var hit := furnishing.pick(from, direction)
	if hit.is_empty():
		return false
	var piece: Furnishing.Placed = hit.piece
	if piece.data.role == &"swing":
		care.ride_swing()
	elif piece.data.role == &"toy":
		care.use_toys()
	elif not piece.data.perches.is_empty():
		if care.is_asleep():
			care.wake()
			return true
		var at := from + direction * float(hit.distance)
		var best := 0
		for i in piece.data.perches.size():
			if (piece.node.transform * piece.data.perches[i]).distance_to(at) < (piece.node.transform * piece.data.perches[best]).distance_to(at):
				best = i
		brain.find(^"Flutter").ask(PetFlyer.Seat.of(piece, best))
		if brain.is_doing(^"Flutter"):
			brain._requested = brain.find(^"Flutter")
			brain.interrupt()
		brain.request(^"Flutter")
	else:
		return false
	return true
