extends PetActivity
## Beschaeftigt sich mit einem Spielzeug, das im Gehege steht: nagen, stupsen, nach Futter suchen.

signal played(item: ItemData)
## Jetzt geht es los; Haengendes klingt und pendelt dazu.
signal begun(item: ItemData)

var _asked := false
var _quiet_until := 18.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func ask() -> void:
	_asked = true


func wish() -> float:
	if _clock < _quiet_until or needs.is_low(&"energy") or world.furnishing.find_role(&"toy") == null:
		return 0.0
	return 0.2 if needs.value(&"joy") < 80.0 else 0.13


func run() -> void:
	_quiet_until = _clock + 40.0
	var asked := _asked
	_asked = false
	var found := world.furnishing.with_role(&"toy")
	if found.is_empty():
		return
	var toy: Furnishing.Placed = found.pick_random()
	var place := world.beside(toy, pet.animal.eat_reach)
	if world.is_spot_taken(place.spot, 0.8):
		return
	if not await walk_to(place.spot, place.yaw, true, asked):
		return
	pet.react(&"curious", 3.0)
	for i in 2 if asked else 1:
		begun.emit(toy.data)
		if toy.node is HangingPiece:
			_nudge(toy.node)
		if not await perform(toy.data.play_clip):
			return
		for need in toy.data.effects:
			needs.add(need, toy.data.effects[need] / (2.0 if asked else 1.0))
	played.emit(toy.data)
	pet.react(&"happy", 4.0)
	if asked:
		await perform(&"joy")


## Stupst etwas Haengendes ein paarmal an.
func _nudge(toy: HangingPiece) -> void:
	for i in 4:
		if not await wait(0.55) or not is_instance_valid(toy):
			return
		var away := (Vector3(toy.position.x, 0, toy.position.z) - Vector3(pet.model.position.x, 0, pet.model.position.z)).normalized()
		away = toy.basis.inverse() * away
		toy.push(Vector2(away.z, away.x) * 0.5)
