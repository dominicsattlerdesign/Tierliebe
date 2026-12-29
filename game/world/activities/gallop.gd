class_name Gallop
extends OutdoorActivity
## Galoppiert ausgelassen eine Runde ueber die Weide: zwei Geraden, zwei Boegen, wo gerade Platz ist.

## Versucht erst die grossen Runden: [Laenge der Geraden, Halbmesser der Boegen].
const ROUNDS := [[5.6, 1.9], [4.0, 1.8], [2.6, 1.7], [1.6, 1.5]]

var _middle := Vector2.ZERO
var _long := 0.0
var _wide := 0.0


func _init() -> void:
	likes = 0.2
	pause = 80.0


func wish() -> float:
	return super() if needs.value(&"energy") > 50.0 and needs.value(&"joy") > 40.0 and not needs.is_low(&"hunger") else 0.0


func run() -> void:
	rest_after()
	pet.react(&"happy", 12.0)
	if not _find_round():
		if await walk_to(world.map.random_point(), NAN, false, true):
			await perform(&"joy")
		return
	# Dort hinein, wo die Runde am naechsten ist
	var total := 2.0 * _long + TAU * _wide
	var start := 0.0
	for i in 40:
		if point(total * i / 40.0).distance_to(pet.spot()) < point(start).distance_to(pet.spot()):
			start = total * i / 40.0
	if not await walk_to(point(start), _yaw(start), true, true):
		return
	var life := pet.life
	var s := start
	var gallops := total * randf_range(1.0, 1.5)
	pet.walker.treadmill = true
	life.go_to(&"gallop")
	var patience := 40.0
	while patience > 0.0:
		var tick: float = await brain.ticked
		patience -= tick
		s += life.current_speed() * life.player.speed_scale * tick
		var at := point(s)
		pet.model.position.x = at.x
		pet.model.position.z = at.y
		pet.model.rotation.y = lerp_angle(pet.model.rotation.y, _yaw(s + 0.15), 1.0 - exp(-10.0 * tick))
		if (cancelled or s - start > gallops) and life.heading_for() != &"stand":
			life.go_to(&"stand")
		if (cancelled or s - start > gallops) and life.current_speed() <= 0.0 and life.posture == &"stand":
			break
	pet.walker.treadmill = false
	if cancelled:
		return
	needs.add(&"energy", -4.0)
	needs.add(&"joy", 8.0)
	await perform(&"snort")


func _find_round() -> bool:
	var map := world.map
	for size: Array in ROUNDS:
		_long = size[0]
		_wide = size[1]
		var reach := (map.size / 2.0 - Vector2(_long / 2.0 + _wide, _wide) - Vector2.ONE * 0.6).max(Vector2.ZERO)
		for x: float in [0.0, -0.3, 0.3, -0.6, 0.6, -0.9, 0.9]:
			for z: float in [0.3, 0.0, 0.6, -0.3, 0.9]:
				_middle = map.origin + Vector2(x, z) * reach
				if _is_clear():
					return true
	return false


func _is_clear() -> bool:
	var total := 2.0 * _long + TAU * _wide
	for i in 48:
		if not world.map.is_free(point(total * i / 48.0)):
			return false
	return true


## Der Ort nach so vielen Metern auf der Runde.
func point(s: float) -> Vector2:
	var arc := PI * _wide
	s = fposmod(s, 2.0 * (_long + arc))
	var side := 1.0
	if s >= _long + arc:
		s -= _long + arc
		side = -1.0
	if s < _long:
		return _middle + Vector2(s - _long / 2.0, _wide) * side
	var a := (s - _long) / _wide
	return _middle + Vector2(_long / 2.0 + sin(a) * _wide, cos(a) * _wide) * side


func _yaw(s: float) -> float:
	return PetWalker.yaw_to(point(s - 0.05), point(s + 0.05))
