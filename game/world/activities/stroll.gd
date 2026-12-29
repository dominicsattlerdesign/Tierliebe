extends PetActivity
## Hat von selbst Lust auf den Garten oder wieder aufs Haus. Das kommt selten vor, damit niemand staendig hin und her
## laeuft; hat das Kind es gerade geschickt, bleibt es erst einmal dort.

const FIRST := Vector2(260.0, 420.0)
const AGAIN := Vector2(240.0, 480.0)
## Wer draussen wohnt, bleibt so lange zu Besuch im Haus.
const VISIT := Vector2(110.0, 200.0)

var outing: Outing
var _clock := 0.0
var _quiet_until := randf_range(FIRST.x, FIRST.y)


func _process(delta: float) -> void:
	_clock += delta


func stay_put() -> void:
	var stay := VISIT if outing.lives_outside else AGAIN
	_quiet_until = _clock + randf_range(stay.x, stay.y)


func wish() -> float:
	if _clock < _quiet_until or outing.wants_out != outing.is_outside or outing.is_quiet.call():
		return 0.0
	if outing.lives_outside:
		return 0.0 if outing.is_outside else 0.24
	if outing.is_outside:
		return 0.24
	# Hinaus nur bei Tag und gut gelaunt
	if world.is_dusk_or_night() or needs.value(&"energy") < 50.0 or needs.is_low(&"joy") or needs.is_low(&"hunger") or needs.is_low(&"thirst"):
		return 0.0
	return 0.24


## Der Weg gehoert zum naechsten Verhalten: Outing bringt es vorher durch die Tuer.
func run() -> void:
	stay_put()
	outing.wants_out = not outing.is_outside
	await look_at_point(Garden.HERE / outing.zoom if outing.is_outside or not outing.home is Enclosure else pet.spot() + Vector2(0, 1))
