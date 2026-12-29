class_name Meet
extends PetActivity
## Begegnet einem anderen Tier: spielt die Schritte aus MeetingData. Meetings gibt dieses Verhalten jedem Tier von
## aussen mit; es ist fuer alle Tierarten dasselbe.

## So lange wartet es (Sekunden), bis das andere durch sein Gehege herangelaufen ist.
const PATIENCE := 50.0

var home: PetHome
var gaze: GazeLayer
var meeting: Meeting


func wish() -> float:
	return 0.5 if meeting != null else 0.0


func run() -> void:
	var now := meeting
	if now == null:
		return
	var other := now.partner(home)
	for step in now.steps_of(home):
		if now.is_over or cancelled or not await _do(step, now, other):
			now.break_off()
			break
	now.finish(home)
	if meeting == now:
		meeting = null
	gaze.rest()


func _do(step: String, now: Meeting, other: PetHome) -> bool:
	var what := step.get_slice(":", 0)
	var how := step.get_slice(":", 1) if ":" in step else ""
	match what:
		"go":
			if now.outdoors:
				var spot := home.to_local(now.spot_of(home))
				pet.walker.go(pet.walker.room.nearest_free(Vector2(spot.x, spot.z)), NAN, false, true)
			else:
				pet.walker.go_near(home.meeting_point(other))
			await pet.walker.finished
		"look":
			gaze.watch(other.pet)
			await look_at_point(_spot_of(other))
		"meet":
			now.arrive(home)
			var left := PATIENCE
			while not now.are_both_here() and left > 0.0 and not cancelled and not now.is_over:
				left -= await brain.ticked
			if not now.are_both_here():
				return false
			# Das andere kam vielleicht erst jetzt an seinen Platz
			if absf(angle_difference(pet.model.rotation.y, PetWalker.yaw_to(pet.spot(), _spot_of(other)))) > 0.7:
				await look_at_point(_spot_of(other))
		"wait":
			await wait(float(how))
		"mood":
			var mood := StringName(how)
			if how == "warm":
				mood = &"happy" if now.value >= Relationships.STAGE_FROM[Relationships.Stage.KNOWN] else &"curious"
			pet.react(mood, 6.0)
		"clip":
			for clip in how.split("|"):
				if pet.life.player.has_animation(clip):
					await perform(clip)
					return not cancelled
			await wait(1.5)
		"sit":
			if pet.life.posture != &"sit":
				await posture(&"sit")
	return not cancelled


func _spot_of(other: PetHome) -> Vector2:
	var at := home.to_local(other.pet.model.global_position)
	return Vector2(at.x, at.z)
