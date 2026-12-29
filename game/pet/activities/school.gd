extends WaterActivity
## Schwarm: Einer sucht ein Ziel aus, alle anderen derselben Art ziehen mit und halten Abstand.

## So oft sucht sich der Schwarm ein neues Ziel (Sekunden).
@export var pause := Vector2(4.0, 9.0)
## So oft macht nach einem Ziel erst einmal jeder, was er will.
@export var breaks := 0.15
## Wie gern der Erste weiterzieht. Hoch = der Schwarm ist fast immer gemeinsam unterwegs.
@export var likes := 0.45
## So weit neben dem Ersten schwimmen die anderen.
@export var spread := 0.5

## So lange wartet der Erste hoechstens auf Nachzuegler (Sekunden).
const PATIENCE := 7.0

## Nur beim Ersten: wohin es geht, wie eilig, und das wievielte Ziel das ist.
var goal := Vector3.ZERO
var hurry := false
var turn := 0

var _followed := 0
var _quiet_until := 6.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func _school() -> Array[PetHome]:
	return (world.home as PetHome).inmates().filter(func(fish: PetHome) -> bool: return fish.animal == pet.animal)


func _is_first() -> bool:
	return _school()[0] == world.home


func wish() -> float:
	if needs.is_low(&"energy") or _school().size() < 2:
		return 0.0
	if _is_first():
		return likes if _clock > _quiet_until else 0.0
	if _school()[0].brain.find(^"School").turn != _followed:
		return 0.58
	# Wer den Anschluss verliert, schwimmt hinterher
	return likes + 0.1 if _apart() > spread * 2.4 and _school()[0].pet.life.heading_for() != &"sleep" else 0.0


func _is_behind(fish: PetHome) -> bool:
	return fish.brain.is_doing(^"School") and fish.pet.model.position.distance_to(pet.model.position) > spread * 3.0


func _apart() -> float:
	return pet.model.position.distance_to(_school()[0].pet.model.position)


func run() -> void:
	var school := _school()
	if _is_first():
		_quiet_until = _clock + (randf_range(pause.x, pause.y) if randf() < breaks else 0.0)
		goal = water.random_open()
		hurry = needs.value(&"joy") > 50.0 and randf() < 0.4
		turn += 1
		if not await swim_to(goal, NAN, false, hurry):
			return
		# Erst weiter, wenn alle da sind
		var latest := _clock + PATIENCE
		while _clock < latest and _school().any(_is_behind):
			if not await wait(0.3):
				return
	else:
		var first: Node = school[0].brain.find(^"School")
		var goes_on: bool = first.turn != _followed
		_followed = first.turn
		var place := school.find(world.home)
		if not await wait(0.12 * place):
			return
		var angle := place * 2.4
		var beside := Vector3(cos(angle), 0.45 * sin(place * 1.9), sin(angle)) * spread * sqrt(place)
		await swim_to(water.nearest_open((first.goal if goes_on else school[0].pet.model.position) + beside), NAN, false, first.hurry if goes_on else _apart() > 1.8)
	needs.add(&"joy", 0.4)
	await wait(randf_range(0.3, 1.0))
