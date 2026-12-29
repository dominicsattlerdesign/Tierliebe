class_name ChaseInWater
extends ChaseToy
## Wie Fische mit dem spielen, was das Kind ins Wasser haelt: hinterherschwimmen, durch den Ring, Blasen zerplatzen.
## Alles andere (Lust, Auswahl der Spielzuege, Belohnung) ist dasselbe wie bei Tieren mit Pfoten.

## So nah muss die Koerpermitte an der Ringmitte vorbeikommen.
const THROUGH := 0.5
## Aus dieser Entfernung (laengs der Oeffnung) schwimmt er an.
const RUN_UP := 1.05
## So weit vor dem Maul platzt eine Blase.
const SNAPS := 0.5
const BURST_AT := 0.22

## Schwimmt gerade durch den Ring; die anderen warten so lange.
var is_passing := false

var _swimmer: PetSwimmer:
	get: return pet.walker as PetSwimmer
var _water: WaterMap:
	get: return pet.walker.room as WaterMap


func _do(step: String) -> bool:
	var how := step.get_slice(":", 1) if ":" in step else ""
	match step.get_slice(":", 0):
		"through":
			return await _pass_through()
		"pop":
			return await _pop(int(how))
		"follow":
			await _follow(float(how))
			return not cancelled
	return await super(step)


func _distance() -> float:
	return pet.model.position.distance_to(_bait())


func _get_near(close: float, hurry: bool) -> void:
	await _follow(0.0, close, hurry)


## Schwimmt hinterher; seconds = 0: nur, bis er da ist.
func _follow(seconds: float, close := 0.9, hurry := false) -> void:
	var left := maxf(seconds, 8.0) if seconds <= 0.0 else seconds
	var goal := Vector3.INF
	var again := 0.0
	_be_eager(1.5 if hurry else 1.2)
	while left > 0.0 and not cancelled and is_instance_valid(toy):
		if seconds <= 0.0 and _distance() < close + 0.35:
			break
		if again <= 0.0:
			var way := pet.model.position - _bait()
			way.y *= 0.4
			var beside := _water.nearest_open(_water.contain(_bait() + (way.normalized() if way.length() > 0.05 else Vector3.BACK) * close))
			if beside.distance_to(goal) > 0.4 and beside.distance_to(pet.model.position) > 0.35:
				goal = beside
				again = 0.5
				_swimmer.swim_to(beside, NAN, false, hurry)
		var tick: float = await brain.ticked
		left -= tick
		again -= tick
		play.tire(home, BORING_PER_SECOND * tick)
	_be_eager(1.0)
	await _come_to_rest()
	if not cancelled and is_instance_valid(toy):
		if seconds > 0.0:
			play.took_part(home, toy)
		if _aside() > 0.5 and pet.spot().distance_to(_spot()) > 0.3:
			await look_at_point(_spot())


func _come_to_rest() -> void:
	if _swimmer.is_busy() and not cancelled:
		_swimmer.stop()
	var patience := 3.0
	while pet.life.is_moving() and patience > 0.0:
		patience -= await brain.ticked


## Ist gerade ein anderer im Ring?
func _is_taken() -> bool:
	return home.inmates().any(func(fish: PetHome) -> bool:
		var other := play.player_of(fish)
		return other != null and other.activity != self and (other.activity as ChaseInWater).is_passing)


## Vor den Ring, hindurch und auf der anderen Seite ein Stueck weiter. Bewegt das Kind den Ring, lenkt er nach.
func _pass_through() -> bool:
	var turns := 6
	while turns > 0 and _is_taken() and not cancelled and is_instance_valid(toy):
		turns -= 1
		await _watch(0.5)
	if cancelled or not is_instance_valid(toy) or not toy.in_hand or _is_taken():
		return false
	is_passing = true
	var struck := await _swim_through()
	is_passing = false
	_be_eager(1.0)
	if cancelled and not struck:
		return false
	_count(struck)
	return struck and not cancelled


func _axis() -> Vector3:
	return (home.global_basis.inverse() * play.guide.axis_in_world()).normalized()


func _swim_through() -> bool:
	var side := signf((pet.model.position - _bait()).dot(_axis()))
	if side == 0.0:
		side = 1.0
	_be_eager(1.35)
	_swimmer.swim_along(_course(side))
	var patience := 14.0
	var is_before := false
	while patience > 0.0 and not cancelled and is_instance_valid(toy) and toy.in_hand and _swimmer.is_busy():
		patience -= await brain.ticked
		if not is_instance_valid(toy):
			break
		var center := _bait()
		var axis := _axis()
		var way := pet.model.position - center
		var along := way.dot(axis) * side
		var beside := way - axis * way.dot(axis)
		_swimmer.bend(_course(side))
		if along > 0.15:
			is_before = true
			if along < 0.9 and beside.length() < 0.9:
				# Auf dem letzten Stueck findet er genau die Mitte
				pet.model.position -= beside * (1.0 - exp(-4.0 * get_process_delta_time()))
		elif is_before and along <= 0.0:
			if beside.length() > THROUGH:
				return false
			play.struck(home, toy, true, _tiring())
			home.effects.sparkle(&"star", center + Vector3.UP * 0.4, 4)
			((home.host()) as Aquarium).bubbles.blow(center, 6, 0.3, 0.06)
			is_passing = false
			# Noch ganz hindurch, bevor etwas anderes kommt
			while patience > 0.0 and not cancelled and _swimmer.is_busy():
				patience -= await brain.ticked
			return true
	is_passing = false
	if not cancelled:
		await _come_to_rest()
	return false


## Anlauf, Ringmitte, Auslauf.
func _course(side: float) -> PackedVector3Array:
	var center := _bait()
	var axis := _axis() * side
	return PackedVector3Array([_water.nearest_open(center + axis * RUN_UP), center, _water.nearest_open(center - axis * RUN_UP)])


## Schwimmt Blasen hinterher und laesst sie platzen.
func _pop(times: int) -> bool:
	var bubbles := (home.host() as Aquarium).bubbles
	var popped := 0
	for i in times:
		if await _pop_one(bubbles):
			popped += 1
		elif cancelled or not is_instance_valid(toy):
			break
	_be_eager(1.0)
	if popped == 0 and not cancelled:
		_count(false)
	return popped == times and not cancelled


func _pop_one(bubbles: Bubbles) -> bool:
	var left := 8.0
	var again := 0.0
	var which := -1
	_be_eager(1.4)
	while left > 0.0 and not cancelled and is_instance_valid(toy):
		var here := pet.mouth_position()
		if bubbles.where(which).y > _water.highest() + 0.1:
			which = bubbles.to_play(here, _water.highest() - 0.35)
			again = 0.0
		if which < 0:
			# Noch kommt keine: beim Stab darauf warten
			if again <= 0.0 and _distance() > 1.5:
				again = 1.0
				_swimmer.swim_to(_water.nearest_open(_water.contain(_bait() + (pet.model.position - _bait()).normalized() * 0.9)))
		else:
			var at := bubbles.where(which)
			if at.distance_to(here) < SNAPS:
				return await _burst(bubbles, which)
			if again <= 0.0:
				again = 0.35
				# Sie steigt weiter, also etwas darueber zielen
				var later := bubbles.where(which, clampf(at.distance_to(here) / 0.9, 0.0, 2.0))
				var way := Vector3(pet.model.position.x - later.x, 0.0, pet.model.position.z - later.z)
				var goal := _water.contain(later + (way.normalized() if way.length() > 0.05 else Vector3.BACK) * pet.animal.eat_reach * 0.7)
				_swimmer.swim_to(_water.nearest_open(goal), NAN, false, at.distance_to(here) > 1.6)
		var tick: float = await brain.ticked
		left -= tick
		again -= tick
	if not cancelled:
		await _come_to_rest()
	return false


func _burst(bubbles: Bubbles, which: int) -> bool:
	_swimmer.stop()
	pet.life.act(&"eat_bite")
	var time := 0.0
	var patience := 1.2
	while pet.life.current_act() != &"eat_bite" and patience > 0.0:
		patience -= await brain.ticked
	while time < BURST_AT:
		time += await brain.ticked
	var at := bubbles.where(which)
	var struck := bubbles.pop(which)
	if struck and is_instance_valid(toy):
		play.struck(home, toy, true, _tiring())
		_count(true)
		home.effects.sparkle(&"star", at, 2)
	await act_done()
	return struck
