class_name WaterActivity
extends PetActivity
## Grundlage fuer Verhalten, die nur ein Schwimmer kann: Orte mit Hoehe.

var swimmer: PetSwimmer:
	get: return pet.walker as PetSwimmer
var water: WaterMap:
	get: return world.map as WaterMap


func swim_to(to: Vector3, facing := NAN, exact := true, hurry := false, straight := false, nose_up := 0.0) -> bool:
	if cancelled:
		return false
	swimmer.swim_to(to, facing, exact, hurry, straight, nose_up)
	var ok: bool = await swimmer.finished
	return ok and not cancelled


## Blickrichtung von einem Ort zum anderen.
static func toward(from: Vector3, to: Vector3) -> float:
	return PetWalker.yaw_to(Vector2(from.x, from.z), Vector2(to.x, to.z))
