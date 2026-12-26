class_name PetWorld
extends Node
## Was ein Tier von seiner Umgebung wissen muss. Der Raum fuellt es; Verhalten fragen nur hier nach.

var map: RoomMap
var feeding: FeedingPlace
var toys: ToyBox
var furnishing: Furnishing
var camera: Camera3D


## Schlafplatz als {spot, yaw, height}, leer ohne Bett.
func bed() -> Dictionary:
	var placed := furnishing.find_role(&"bed")
	if placed == null:
		return {}
	return {"spot": placed.spot, "yaw": placed.yaw, "height": (placed.data as FurnitureData).surface_height}


## Bodenhoehe unter dem Tier: im Koerbchen liegt es etwas hoeher.
func ground_height(at: Vector3) -> float:
	var place := bed()
	if place.is_empty():
		return 0.0
	return float(place.height) * (1.0 - smoothstep(0.45, 0.85, Vector2(at.x, at.z).distance_to(place.spot)))


## Wohin das Tier schaut, wenn es das Kind anschaut.
func player_spot() -> Vector2:
	return Vector2(camera.global_position.x, camera.global_position.z)


## Freier Platz zwischen Tier und Kind, nah vor der Kamera.
func spot_near_player() -> Vector2:
	var forward := -camera.global_basis.z
	var center := map.keep_inside(player_spot() + Vector2(forward.x, forward.z).normalized() * 3.4)
	return map.nearest_free(center)
