class_name PetActivity
extends Node
## Etwas, das ein Tier von sich aus oder auf Wunsch tut. Eigene Verhalten erben hiervon und kommen als Kind unter
## PetBrain; das Gehirn waehlt immer das mit dem staerksten Wunsch.

var brain: PetBrain
var pet: Pet
var world: PetWorld
var needs: PetNeeds
## Das Gehirn will etwas anderes; run() soll bald zurueckkehren.
var cancelled := false


## Wie gern das Tier das gerade tun wuerde: 0 = gar nicht, 1 = unbedingt.
func wish() -> float:
	return 0.0


## Darf mittendrin aufhoeren, wenn etwas Dringenderes kommt.
func can_be_interrupted() -> bool:
	return true


## Tut es. Nach jedem Warten cancelled beachten.
func run() -> void:
	pass


# --- Bausteine fuer run(); alle geben false zurueck, wenn abgebrochen wurde -------------------------------------

func wait(seconds: float) -> bool:
	var left := seconds
	while left > 0.0 and not cancelled:
		left -= await brain.ticked
	return not cancelled


func walk_to(to: Vector2, facing := NAN, exact := false, hurry := false, straight := false) -> bool:
	if cancelled:
		return false
	pet.walker.go(to, facing, exact, hurry, straight)
	var ok: bool = await pet.walker.finished
	return ok and not cancelled


func look_at_point(to: Vector2) -> bool:
	if cancelled:
		return false
	pet.walker.face(PetWalker.yaw_to(pet.spot(), to))
	var ok: bool = await pet.walker.finished
	return ok and not cancelled


func posture(which: StringName) -> bool:
	pet.life.go_to(which)
	var patience := 8.0
	while (pet.life.posture != which or pet.life.heading_for() != which) and patience > 0.0 and not cancelled:
		patience -= await brain.ticked
	return not cancelled


## Spielt einen Auftritt bis zum Ende.
func perform(clip: StringName) -> bool:
	if cancelled:
		return false
	pet.life.act(clip)
	return await act_done()


## Wie perform(), nur bewegt es sich dabei (siehe PetClimber.move_along).
func perform_moving(clip: StringName, course: Callable) -> bool:
	if cancelled:
		return false
	if not pet.walker is PetClimber:
		return await _move_along(clip, course)
	(pet.walker as PetClimber).move_along(clip, course)
	var ok: bool = await pet.walker.finished
	return ok and not cancelled


## Dasselbe fuer Tiere, die nur laufen: Vor Moebeln und Zaun bleibt es stehen.
func _move_along(clip: StringName, course: Callable) -> bool:
	pet.life.act(clip)
	var patience := 7.0
	while pet.life.current_act() != clip and patience > 0.0 and not cancelled:
		patience -= await brain.ticked
	var gone := 0.0
	while pet.life.current_act() == clip:
		var now: float = course.call(pet.life.player.current_animation_position)
		var at := pet.spot() + Vector2(pet.model.basis.z.x, pet.model.basis.z.z).normalized() * (now - gone)
		gone = now
		if pet.walker.room.is_free(at):
			pet.model.position.x = at.x
			pet.model.position.z = at.y
		await brain.ticked
	return patience > 0.0 and not cancelled


## Wartet, bis der eben begonnene Auftritt (auch Fressen und Trinken) vorbei ist.
func act_done() -> bool:
	var patience := 7.0
	while not pet.life.is_acting() and patience > 0.0 and not cancelled:
		patience -= await brain.ticked
	while pet.life.is_acting():
		await brain.ticked
	return not cancelled


func camera_spot() -> Vector2:
	return world.player_spot()
