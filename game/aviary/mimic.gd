extends BirdActivity
## Plappert nach: Stimmen der anderen Tiere, die Glocke, ein Pfeifen. Was er zuletzt gehoert hat, kommt zuerst.

## Der Ton, den er gerade nachmacht (Dateiname in game/audio).
signal spoke(sound: String)

## Das kann er schon.
const KNOWN: Array[String] = ["chirp_hello", "chirp_whistle"]
const REMEMBERS := 6

var _heard: Array[String] = []
var _fresh := false
var _asked := false
var _quiet_until := 12.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func ask() -> void:
	_asked = true


## Merkt sich einen Ton.
func hear(sound: String, tempting := true) -> void:
	_heard.erase(sound)
	_heard.push_front(sound)
	_heard.resize(mini(_heard.size(), REMEMBERS))
	_fresh = _fresh or tempting


func repertoire() -> Array[String]:
	return _heard + KNOWN


func wish() -> float:
	if _clock < _quiet_until or needs.is_low(&"energy"):
		return 0.0
	return 0.3 if _fresh else 0.15


func run() -> void:
	_quiet_until = _clock + 28.0
	var asked := _asked
	var sound: String = _heard[0] if not _heard.is_empty() and (_fresh or asked) else repertoire().pick_random()
	_fresh = false
	_asked = false
	if pet.life.is_moving():
		await posture(&"stand")
	pet.react(&"curious", 2.5)
	if asked and not await look_at_point(camera_spot()):
		return
	if not await wait(0.5):
		return
	spoke.emit(sound)
	if await perform(&"talk"):
		needs.add(&"joy", 2.0)
		if asked:
			needs.add(&"affection", 2.0)
			pet.react(&"happy", 4.0)
		await wait(1.0)
