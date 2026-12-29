extends PetActivity
## Waermt sich unter der Lampe auf der Sonnenplatte auf. Wie schnell das geht, haengt von der eingestellten Temperatur ab.

## Punkte je Sekunde, wenn es genau richtig ist.
const WARM := 3.0
const JOY := 0.25

@export var pause := 60.0

var _asked := false
var _quiet_until := 15.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func ask() -> void:
	_asked = true


func is_possible() -> bool:
	return not (world.home as Terrarium).sun().is_empty()


func wish() -> float:
	var home := world.home as Terrarium
	var warmth := needs.value(&"warmth")
	if warmth > 90.0 or home.comfort() <= 0.05 or not is_possible():
		return 0.0
	if needs.is_low(&"warmth"):
		return 0.62
	return remap(warmth, 35.0, 90.0, 0.34, 0.12) if _clock > _quiet_until else 0.0


func run() -> void:
	_quiet_until = _clock + pause
	var asked := _asked
	_asked = false
	var home := world.home as Terrarium
	var place := home.sun()
	if place.is_empty() or not await walk_to(place.spot, place.yaw, true) or not await posture(&"sit"):
		return
	pet.react(&"happy", 6.0)
	# Sie raekelt sich eingekringelt, statt dafuer aufzustehen
	var usual := pet.life.act_posture
	pet.life.act_posture = &"sit"
	var left := randf_range(16.0, 28.0)
	var stretch := randf_range(2.0, 4.0)
	while not cancelled and left > 0.0 and (needs.value(&"warmth") < 97.0 or asked and left > 10.0):
		var delta: float = await brain.ticked
		left -= delta
		stretch -= delta
		needs.add(&"warmth", WARM * maxf(home.comfort(), 0.1) * delta)
		needs.add(&"joy", JOY * home.comfort() * delta)
		if stretch <= 0.0 and not pet.life.is_acting():
			stretch = randf_range(9.0, 14.0)
			pet.life.act(&"bask")
		if home.is_too_hot() and home.comfort() < 0.4 and not asked:
			# Zu heiss: Sie geht lieber wieder
			break
	pet.life.act_posture = usual
