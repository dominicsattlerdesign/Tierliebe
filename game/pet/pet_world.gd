class_name PetWorld
extends Node
## Was ein Tier von seiner Umgebung wissen muss. Der Raum fuellt es; Verhalten fragen nur hier nach.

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
	var beds := furnishing.usable(&"bed")
	if beds.is_empty():
		return {}
	var placed := beds[0]
	return {"spot": placed.spot, "yaw": placed.yaw, "height": (placed.data as FurnitureData).surface_height}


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


## Freier Platz zwischen Tier und Kind, nah vor der Kamera.
func spot_near_player() -> Vector2:
	if in_view.is_valid():
		return map.nearest_free(in_view.call())
	var forward := home.global_basis.inverse() * -camera.global_basis.z
	var center := map.keep_inside(player_spot() + Vector2(forward.x, forward.z).normalized() * 3.4)
	return map.nearest_free(center)


## Freier Platz vor einem Moebel, mit Blick darauf: {spot, yaw}. reach = von der Tiermitte bis zur Schnauze.
func beside(piece: Furnishing.Placed, reach: float) -> Dictionary:
	var half := piece.data.footprint / 2.0
	var best := Vector2(0, half.y + reach)
	for way: Vector2 in [Vector2(0, half.y + reach), Vector2(half.x + reach, 0), Vector2(-half.x - reach, 0), Vector2(0, -half.y - reach)]:
		if map.is_free(piece.beside(way)):
			best = way
			break
	var spot := piece.beside(best)
	return {"spot": spot, "yaw": PetWalker.yaw_to(spot, piece.spot)}
