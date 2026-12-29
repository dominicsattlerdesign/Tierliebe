extends WaterActivity
## Schwimmt an die Oberflaeche und tut dort etwas: Luft holen (Panzerwels), am Schaumnest bauen (Kampffisch).

@export var clip: StringName = &"bubbles"
@export var likes := 0.14
@export var pause := 45.0
@export var hurry := false
## Immer an derselben Stelle, als Anteil der Beckengroesse von der Mitte aus; INF = gleich ueber ihm.
@export var place := Vector2(INF, INF)
@export var joy := 1.5

var _quiet_until := 20.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func wish() -> float:
	return likes if _clock > _quiet_until and not needs.is_low(&"energy") else 0.0


func run() -> void:
	_quiet_until = _clock + pause * randf_range(0.7, 1.4)
	var here := pet.model.position
	var at := here if is_inf(place.x) else Vector3(place.x * water.size.x, 0, place.y * water.size.y)
	at = water.contain(at)
	at.y = water.depth - pet.animal.body_box.end.y - 0.05
	if not await swim_to(at, NAN, false, hurry) or not await perform(clip):
		return
	needs.add(&"joy", joy)
	await swim_to(water.nearest_open(Vector3(at.x, water.in_layer(here.y), at.z)), NAN, false, hurry)
