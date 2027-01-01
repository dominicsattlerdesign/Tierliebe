class_name Aviary
extends Enclosure
## Die Voliere als Zuhause: drei Groessen, Boden zum Laufen und Luft zum Fliegen. Was drin haengt und worauf man
## sitzen kann, steht in FurnitureData. Welcher Vogel darin lebt, steht wie bei jedem Tier in AnimalData.
##
## Freiflug: Ist er draussen, legt sich dieser Knoten ueber das ganze Zimmer, und die Einrichtung der Voliere wird
## gegengerechnet, damit sie stehen bleibt. Fuer Vogel, Kamera, Hand und Pflege aendert sich nichts: Sie arbeiten weiter
## in den Koordinaten dieses Knotens, nur Karte (FlightMap) und Sitzplaetze sind andere.

## Er soll nach draussen oder wieder heim; auch als Antwort auf den Knopf.
signal flight_changed
## Er ist wieder in der Voliere.
signal came_home

const ROOM_VIEW: CameraView = preload("res://game/aviary/flight_view.tres")
## Das alles tut er auch draussen; fuer den Rest fliegt er von selbst nach Hause.
const OUTSIDE: Array[StringName] = [&"Rest", &"Flutter", &"VisitPlayer", &"Come", &"Enjoy", &"Mimic", &"Chirp", &"Preen", &"LookAround", &"Stretch", &"Meet", &"ChaseToy"]
## Dafuer verlaesst er die Voliere, wenn er darf.
const LURES: Array[StringName] = [&"Flutter", &"VisitPlayer"]
## Fuer Kleinigkeiten fliegt er nicht nach Hause.
const HOMEWARD := 0.25
## So weit hinter und vor der Tuer (seine Meter) liegen die Punkte, zwischen denen er geradeaus fliegt.
const DOOR_ROOM := 0.62
const DOOR_AHEAD := 1.3
## So viel Abstand haben zwei Voegel auf ihren Stangen.
const SIDE_BY_SIDE := 0.7
const DOOR_OPEN := deg_to_rad(112.0)

## Hoehe der Voliere, fuer die HabitatData.view gemacht ist.
const VIEW_HEIGHT := 1.42

## Innenhoehe in den Metern des Vogels.
var height := 4.4

## Das Kind hat ihn herausgelassen.
var wants_out := false:
	set(value):
		if value != wants_out:
			wants_out = value
			flight_changed.emit()
## Er ist wirklich draussen.
var is_out := false
## Gerade nicht hinaus, etwa solange die Voliere eingerichtet wird.
var stays_in: Callable = func() -> bool: return false

var _flight: FlightMap
var _door_turn := 0.0

var flyer: PetFlyer:
	get: return pet.walker as PetFlyer


func connect_parts(camera: Camera3D) -> void:
	super(camera)
	flyer.seats = seats
	var grip := PerchGrip.new()
	grip.name = "PerchGrip"
	grip.flyer = flyer
	pet.skeleton.add_child.call_deferred(grip)
	brain.go_there = _right_place
	brain.too_far = func(activity: PetActivity) -> float: return HOMEWARD if is_out and wants_out and not activity.name in OUTSIDE and activity.name != &"RideSwing" else 0.0
	stands_in.changed.connect(_on_room_changed)


func _make_map() -> RoomMap:
	return AviaryMap.new(size, height, animal.walk_radius)


func _measure() -> void:
	super()
	height = housing.inside.y / scale_in_room


func _use_size() -> void:
	super()
	furnishing.ceiling = height


func view() -> CameraView:
	if is_out:
		return ROOM_VIEW
	var fitted := super()
	var k := maxf(housing.inside.y / VIEW_HEIGHT, 1.0) / maxf(pow(housing.inside.x / view_for, 0.85), 1.0)
	if k > 1.0:
		for length: StringName in [&"distance", &"max_distance", &"decorate_distance"]:
			fitted.set(length, fitted.get(length) * k)
	return fitted


## Alle Sitzplaetze, dort, wo er gerade ist.
func seats() -> Array[PetFlyer.Seat]:
	var all := seats_of(surroundings(), 1.0 / scale_in_room if is_out else 1.0)
	return all if inmates().size() < 2 else all.filter(is_seat_free)


## Sitzt der andere Vogel dort oder gleich daneben, oder fliegt er gerade dorthin?
func is_seat_free(seat: PetFlyer.Seat) -> bool:
	return not world.fellows().any(func(other: PetHome) -> bool:
		var theirs := (other as Aviary).flyer.place()
		return theirs != null and theirs.is_there() and (theirs.piece == seat.piece and theirs.index == seat.index or theirs.pose().origin.distance_to(seat.pose().origin) < SIDE_BY_SIDE))


static func seats_of(room: Furnishing, zoom: float) -> Array[PetFlyer.Seat]:
	var out: Array[PetFlyer.Seat] = []
	for piece in room.placed:
		for i in piece.data.perches.size():
			out.append(PetFlyer.Seat.of(piece, i, zoom))
	return out


## Antippen: Schaukel, Spielzeug oder Stange.
func tapped(from: Vector3, direction: Vector3) -> bool:
	if super(from, direction):
		return true
	if not pet.touch(from, direction).is_empty():
		return false
	var zoom := scale_in_room if is_out else 1.0
	var hit := surroundings().pick(from * zoom, direction)
	if hit.is_empty():
		return false
	var piece: Furnishing.Placed = hit.piece
	if piece.data.role == &"aviary":
		return false
	if piece.data.role == &"swing":
		care.ride_swing()
	elif piece.data.role == &"toy":
		care.use_toys()
	elif not piece.data.perches.is_empty():
		if care.is_asleep():
			care.wake()
			return true
		var at := from * zoom + direction * float(hit.distance)
		var best := -1
		for i in piece.data.perches.size():
			if not is_seat_free(PetFlyer.Seat.of(piece, i, 1.0 / zoom)):
				continue
			if best < 0 or (piece.node.transform * piece.data.perches[i]).distance_to(at) < (piece.node.transform * piece.data.perches[best]).distance_to(at):
				best = i
		if best < 0:
			return true
		brain.find(^"Flutter").ask(PetFlyer.Seat.of(piece, best, 1.0 / zoom))
		if brain.is_doing(^"Flutter"):
			brain._requested = brain.find(^"Flutter")
			brain.interrupt()
		brain.request(^"Flutter")
	else:
		return false
	return true


# --- Freiflug --------------------------------------------------------------------------------------------------------

func is_away() -> bool:
	return is_out


func surroundings() -> Furnishing:
	return stands_in if is_out else furnishing


## Knopf Freiflug: heraus oder wieder heim.
func toggle_flight() -> void:
	if wants_out:
		call_home()
	elif care.is_asleep():
		care.said.emit("Psst, %s schläft gerade." % pet_name)
	elif needs.is_low(&"energy"):
		care.said.emit("%s ist zu müde zum Fliegen." % pet_name)
	else:
		let_out()


func let_out() -> void:
	wants_out = true
	care.said.emit("%s darf im Zimmer fliegen!" % pet_name)
	var free := seats_of(stands_in, 1.0 / scale_in_room).filter(func(seat: PetFlyer.Seat) -> bool: return seat.piece.data.role != &"aviary" and not inmates().any(func(other: PetHome) -> bool: return other != self and other.is_away() and (other as Aviary).flyer.place() != null and (other as Aviary).flyer.place().piece == seat.piece))
	if not free.is_empty():
		brain.find(^"Flutter").ask(free.pick_random())
	if brain.is_doing(^"Flutter"):
		brain._requested = brain.find(^"Flutter")
		brain.interrupt()
	brain.request(^"Flutter")


## Ruft ihn zurueck. Was er auch vorhat: Das Naechste, was er tut, tut er zu Hause.
func call_home() -> void:
	wants_out = false
	if is_out:
		care.said.emit("%s kommt nach Hause." % pet_name)
		brain._requested = brain.find(^"Rest")
		brain.interrupt()


func _right_place(activity: PetActivity) -> bool:
	var out := false
	if wants_out and is_out:
		out = activity.name in OUTSIDE or activity.name == &"RideSwing" and stands_in.find_role(&"swing") != null
	elif wants_out and not stays_in.call():
		out = activity.name in LURES and not (activity.name == &"Flutter" and activity.is_asked_inside())
	if out == is_out:
		return true
	if out:
		return await _fly_out()
	return await _fly_home()


## Der Platz hinter der Tuer, in den Metern der Voliere.
func _door_spot() -> Vector2:
	return Vector2(0.0, size.y / 2.0 - DOOR_ROOM)


func _fly_out() -> bool:
	flyer.go(_door_spot(), 0.0, true)
	if not await flyer.finished or brain.current.cancelled:
		return false
	while not is_door_open():
		await brain.ticked
	if brain.current.cancelled or not wants_out:
		return false
	_change_place(true)
	return true


func _fly_home() -> bool:
	for i in 3:
		var spot := _to_room(_door_spot())
		flyer.fly_to_floor(spot)
		if not await flyer.finished or brain.current.cancelled:
			return false
		# Wurde die Voliere waehrend des Flugs verschoben, geht es noch einmal los
		if pet.model.position.distance_to(_to_room(_door_spot())) < 0.4:
			_change_place(false)
			# Hinter der Tuer macht er gleich Platz, falls noch einer kommt
			if inmates().size() > 1:
				flyer.go(world.clear_of_fellows(map.random_point()))
				return await flyer.finished and not brain.current.cancelled
			return true
	return false


## Ein Ort am Boden der Voliere, in den Koordinaten, die draussen gelten.
func _to_room(spot: Vector2) -> Vector3:
	return _over_room().affine_inverse() * _cage_frame() * Vector3(spot.x, 0.0, spot.y)


func _cage_frame() -> Transform3D:
	return piece_in_room().node.transform * Transform3D(Basis.from_scale(Vector3.ONE * scale_in_room), Vector3.UP * floor_height)


func _over_room() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * scale_in_room), Vector3.ZERO)


## Wechselt die Koordinaten, ohne dass sich der Vogel sichtbar bewegt.
func _change_place(out: bool) -> void:
	var pose := pet.model.global_transform
	is_out = out
	_follow_piece()
	pet.model.global_transform = pose
	pet.model.transform = Transform3D(Basis(Vector3.UP, pet.model.rotation.y), pet.model.position)
	if out:
		if _flight == null:
			_flight = FlightMap.new(stands_in.room_size, stands_in.ceiling, animal.walk_radius, scale_in_room)
		_read_room()
	world.map = _flight if out else map
	flyer.room = world.map
	flyer.ground = _room_ground if out else world.ground_height
	view_changed.emit()
	if not out:
		came_home.emit()


func _read_room() -> void:
	var door := _door_spot()
	_flight.read(stands_in, piece_in_room(), _to_room(door), _to_room(Vector2(0.0, size.y / 2.0 + DOOR_AHEAD)) + Vector3.UP * PetFlyer.ABOVE)


## Draussen ist der Boden unten, nur in der Voliere liegt er hoeher.
func _room_ground(at: Vector3) -> float:
	var own := piece_in_room()
	var inside := RoomMap._distance_to_box(Vector2(at.x, at.z) * scale_in_room, own.spot, Vector2(housing.inside.x, housing.inside.z), own.yaw) <= 0.0
	return floor_height / scale_in_room if inside else 0.0


func _on_room_changed() -> void:
	if not is_out or piece_in_room() == null:
		return
	_read_room()
	if flyer.is_airborne():
		flyer.look_again()
	elif flyer.seat == null and not _flight.is_free(pet.spot()):
		# Jemand hat ihm ein Moebel auf die Fuesse gestellt
		var all := seats()
		if not all.is_empty():
			brain.find(^"Flutter").ask(all.pick_random())
			brain.request(^"Flutter")


func _on_furniture_changed() -> void:
	if not is_out:
		super()


func use_housing(new_housing: HousingData) -> void:
	if new_housing != housing and has_space_for(new_housing) and is_out:
		wants_out = false
		_change_place(false)
	super(new_housing)


## Passt alles wieder zur Voliere, wenn sie eine andere Groesse bekommt: Wer draussen ist, kommt dazu herein.
func fit() -> void:
	if is_out:
		wants_out = false
		_change_place(false)
	super()


## Will er gerade durch die Tuer?
func _needs_door() -> bool:
	return is_out or wants_out and brain.current != null and brain.current.name in LURES


func is_door_open() -> bool:
	if shares != null:
		return (shares as Aviary).is_door_open()
	return _door_turn > DOOR_OPEN * 0.9


func _process(delta: float) -> void:
	super(delta)
	if shares != null:
		return
	var open := inmates().any(func(one: PetHome) -> bool: return (one as Aviary)._needs_door())
	_door_turn = move_toward(_door_turn, DOOR_OPEN if open else 0.0, delta * 3.2)
	var piece := piece_in_room()
	var door := piece.node.find_child("side_front_door*", true, false) as MeshInstance3D if piece != null else null
	if door != null:
		var box := door.get_aabb()
		var hinge := Vector3(box.position.x, 0.0, box.get_center().z)
		var turn := Basis(Vector3.UP, -_door_turn)
		door.transform = Transform3D(turn, hinge - turn * hinge)


func _follow_piece() -> void:
	if shares == null:
		furnishing.transform = Transform3D.IDENTITY
	if not is_out:
		super()
	elif piece_in_room() != null:
		transform = _over_room()
		if shares == null:
			furnishing.transform = transform.affine_inverse() * _cage_frame()
