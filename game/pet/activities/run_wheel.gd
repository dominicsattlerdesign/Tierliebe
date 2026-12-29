extends PetActivity
## Steigt ins Laufrad und rennt. Das Rad dreht sich genau im Tempo der Pfoten.

signal ran

const RADIUS := 0.8

@export var seconds := Vector2(9.0, 16.0)

var _asked := false
var _quiet_until := 12.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func ask() -> void:
	_asked = true


func wish() -> float:
	if _clock < _quiet_until or needs.value(&"energy") < 40.0 or needs.is_low(&"hunger") or needs.is_low(&"thirst") \
			or world.furnishing.usable(&"wheel").is_empty():
		return 0.0
	return 0.3 if world.is_dusk_or_night() else 0.17


func run() -> void:
	_quiet_until = _clock + (35.0 if world.is_dusk_or_night() else 70.0)
	var usable := world.furnishing.usable(&"wheel")
	var wheel: Furnishing.Placed = null if usable.is_empty() else usable[0]
	var asked := _asked
	_asked = false
	if wheel == null or not await walk_to(wheel.spot, wheel.yaw + PI / 2, true, asked):
		return
	var life := pet.life
	var loop := life.loops[0]
	life.loops[0] = &"wheel"
	pet.walker.treadmill = true
	life.go_to(&"run")
	var left := randf_range(seconds.x, seconds.y)
	var length := left
	while left > 0.0 and not cancelled and wheel in world.furnishing.placed:
		var delta: float = await brain.ticked
		_turn(wheel, delta)
		if life.posture == &"run":
			left -= delta
			pet.behaviour_mood = &"happy"
			for need in wheel.data.effects:
				needs.add(need, wheel.data.effects[need] * delta / length)
			needs.add(&"energy", -0.25 * delta)
	life.go_to(&"stand")
	while life.is_moving() or life.posture != &"stand":
		_turn(wheel, await brain.ticked)
	life.loops[0] = loop
	pet.walker.treadmill = false
	if not cancelled:
		ran.emit()
		await walk_to(world.map.door_of(wheel.spot), NAN)


func _turn(wheel: Furnishing.Placed, delta: float) -> void:
	if is_instance_valid(wheel.node):
		var speed := pet.life.current_speed() * pet.life.player.speed_scale
		(wheel.node.get_node(^"Part") as Node3D).rotate_z(-speed * delta / RADIUS)
