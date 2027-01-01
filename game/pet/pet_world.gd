class_name PetWorld
extends Node
## Was ein Tier von seiner Umgebung wissen muss. Der Raum fuellt es; Verhalten fragen nur hier nach.

## Ab dieser Groesse (Meter) ist es ein Zimmer und kein Gehege; so weit bleibt es dort von den Waenden weg, wenn es kommt.
const A_ROOM := 8.0
const FROM_WALL := 2.4

var map: RoomMap
var feeding: FeedingPlace
var toys: ToyBox
var furnishing: Furnishing
var camera: Camera3D
## Der Lebensraum; alle Orte hier gelten in seinen Koordinaten.
var home: Node3D
## Stunde der Uhr, 0 bis 24.
var hour: Callable = func() -> float:
	var now := Time.get_time_dict_from_system()
	return now.hour + now.minute / 60.0


## Wo das Kind ein Tier gut sieht, das zu ihm kommt; leer = dicht vor der Kamera, wie im Zimmer.
var in_view := Callable()


## Schlafplatz als {spot, yaw, height}, leer ohne Bett.
func bed() -> Dictionary:
	var beds := usable(&"bed")
	if beds.is_empty():
		return {}
	var placed := beds[0]
	return {"spot": placed.spot, "yaw": placed.yaw, "height": (placed.data as FurnitureData).surface_height}


## Wer sich dieses Zuhause teilt und gerade auch darin ist. Fische weichen sich anders aus (Aquarium).
func fellows() -> Array[PetHome]:
	var own := home as PetHome
	if own == null or own.animal == null or own.animal.swims:
		return []
	return own.inmates().filter(func(other: PetHome) -> bool: return other != own and other.is_away() == own.is_away() and not other.is_outside())


## Steht ein Mitbewohner dort, oder ist er dorthin unterwegs?
func is_spot_taken(spot: Vector2, gap: float) -> bool:
	return fellows().any(func(other: PetHome) -> bool:
		return other.pet.spot().distance_to(spot) < gap or other.pet.walker.is_busy() and other.pet.walker.goal().distance_to(spot) < gap)


## Derselbe Ort, oder wenn dort schon ein Mitbewohner ist, der naechste freie daneben.
func clear_of_fellows(spot: Vector2) -> Vector2:
	if fellows().is_empty():
		return spot
	var gap := (home as PetHome).animal.walk_radius * 2.4
	if not is_spot_taken(spot, gap):
		return spot
	for far: float in [1.0, 1.5, 2.2]:
		for i in 10:
			var at := spot + Vector2.from_angle(i * TAU / 10.0) * gap * far
			if map.is_free(at) and map.keep_inside(at).is_equal_approx(at) and not is_spot_taken(at, gap):
				return at
	for i in 20:
		var at := map.random_point()
		if not is_spot_taken(at, gap):
			return at
	return spot


## Irgendein freier Ort zum Herumlaufen.
func random_spot() -> Vector2:
	return clear_of_fellows(map.random_point())


## Ist ein Mitbewohner gerade in oder auf diesem Moebel, oder unterwegs hinein?
func is_taken(piece: Furnishing.Placed) -> bool:
	return fellows().any(func(other: PetHome) -> bool:
		var walker := other.pet.walker
		return walker.is_using(piece) or [other.pet.spot(), walker.goal() if walker.is_busy() else other.pet.spot()].any(func(at: Vector2) -> bool:
			return RoomMap._distance_to_box(at, piece.spot, piece.data.footprint, piece.yaw) < 0.08))


## Alles mit dieser Aufgabe, an das es herankommt und das gerade frei ist.
func usable(role: StringName) -> Array[Furnishing.Placed]:
	return furnishing.usable(role).filter(func(piece: Furnishing.Placed) -> bool: return not is_taken(piece))


## Platz am Napf oder am Wasser: {spot, yaw}. Sitzt dort schon jemand, dann ihm gegenueber; leer = es muss warten.
func place_at(bowl: Vector3, place: Dictionary, reach: float) -> Dictionary:
	var gap := (home as PetHome).animal.walk_radius * 2.0
	if not is_spot_taken(place.spot, gap):
		return place
	var middle := Vector2(bowl.x, bowl.z)
	for turn: float in [PI, 2.3, -2.3, 1.7, -1.7]:
		var way: Vector2 = (place.spot - middle).normalized().rotated(turn)
		var spot := middle + way * reach
		if map.is_free(middle + way * (reach + 0.35)) and map.keep_inside(spot).is_equal_approx(spot) and not is_spot_taken(spot, gap):
			return {"spot": spot, "yaw": atan2(-way.x, -way.y)}
	return {}


## Ein freier Platz, an dem es niemandem den Napf oder den Weg ins Haeuschen versperrt.
func waiting_spot() -> Vector2:
	var busy: Array[Vector2] = [feeding.food_spot(0.6).spot, feeding.water_spot(0.6).spot]
	for gate: Array in furnishing.gates():
		busy.append(gate[1])
	var best := map.random_point()
	var most := -INF
	for i in 12:
		var at := map.random_point()
		if is_spot_taken(at, 1.2):
			continue
		# Weit genug weg von allem, aber kein langer Weg
		var room := busy.reduce(func(least: float, spot: Vector2) -> float: return minf(least, spot.distance_to(at)), 1.3) as float
		var worth := room - 0.15 * at.distance_to((home as PetHome).pet.spot())
		if worth > most:
			most = worth
			best = at
	return best


func food_spot(reach: float) -> Dictionary:
	return place_at(feeding.food_position(), feeding.food_spot(reach), reach)


## An einer Flasche trinkt immer nur einer.
func water_spot(reach: float) -> Dictionary:
	var place := feeding.water_spot(reach)
	if feeding is CageFeeding and not feeding.from_any_side:
		return {} if is_spot_taken(place.spot, (home as PetHome).animal.walk_radius * 2.0) else place
	return place_at(feeding.water_position(), place, reach)


## Bodenhoehe unter dem Tier: im Koerbchen und im Laufrad steht es etwas hoeher.
func ground_height(at: Vector3) -> float:
	var height := 0.0
	for piece in furnishing.placed:
		if piece.data.surface_height > 0.0:
			height = maxf(height, piece.data.surface_height * (1.0 - smoothstep(0.45, 0.85, Vector2(at.x, at.z).distance_to(piece.spot))))
	return height


## Abend, Nacht oder frueher Morgen?
func is_dusk_or_night() -> bool:
	var now: float = hour.call()
	return now >= 18.0 or now < 7.0


## Wohin das Tier schaut, wenn es das Kind anschaut.
func player_spot() -> Vector2:
	var at := home.to_local(camera.global_position)
	return Vector2(at.x, at.z)


## Freier Platz zwischen Tier und Kind, nah vor der Kamera. Im Zimmer steht die Kamera meist jenseits der vorderen Wand,
## die dann ausgeblendet ist: Dort kommt es mitten ins Bild statt bis an die Wand.
func spot_near_player() -> Vector2:
	if in_view.is_valid():
		return clear_of_fellows(map.nearest_free(in_view.call()))
	var forward := home.global_basis.inverse() * -camera.global_basis.z
	var ahead := Vector2(forward.x, forward.z).normalized()
	var zoom := home.global_basis.get_scale().x
	if minf(map.size.x, map.size.y) * zoom < A_ROOM:
		return clear_of_fellows(map.nearest_free(map.keep_inside(player_spot() + ahead * 3.4)))
	var down := clampf(-camera.global_rotation.x + deg_to_rad(camera.fov * 0.2), 0.12, 1.4)
	var spot := player_spot() + ahead * maxf(3.4, camera.global_position.y / tan(down)) / zoom
	var most := map.size / 2.0 - Vector2.ONE * FROM_WALL / zoom
	return clear_of_fellows(map.nearest_free(spot.clamp(map.origin - most, map.origin + most)))


## Freier Platz vor einem Moebel, mit Blick darauf: {spot, yaw}. reach = von der Tiermitte bis zur Schnauze.
func beside(piece: Furnishing.Placed, reach: float) -> Dictionary:
	var half := piece.data.footprint / 2.0
	var best := Vector2(0, half.y + reach)
	for way: Vector2 in [Vector2(0, half.y + reach), Vector2(half.x + reach, 0), Vector2(-half.x - reach, 0), Vector2(0, -half.y - reach)]:
		if map.is_free(piece.beside(way)):
			best = way
			break
		# Ist ringsum alles eng, dann wenigstens nicht jenseits der Wand
		if not map.keep_inside(piece.beside(best)).is_equal_approx(piece.beside(best)):
			best = way
	var spot := piece.beside(best)
	return {"spot": spot, "yaw": PetWalker.yaw_to(spot, piece.spot)}
