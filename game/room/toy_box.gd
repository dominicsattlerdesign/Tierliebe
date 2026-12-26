class_name ToyBox
extends Node3D
## Das Spielzeug, das gerade im Raum liegt. Es faellt, rollt und laesst sich anstupsen.

signal landed
signal bounced(speed: float)

const GRAVITY := 7.0
const RADIUS := 0.115

var map: RoomMap
var item: ItemData

var _toy: Node3D
var _speed := Vector3.ZERO
var _rest_height := 0.0
var _resting := true
var _nudge_in := -1.0
var _nudge_to := Vector3.ZERO


func has_toy() -> bool:
	return _toy != null


func spot() -> Vector2:
	return Vector2(_toy.position.x, _toy.position.z) if _toy != null else Vector2.ZERO


## Legt oder wirft ein Spielzeug in den Raum; das vorige wird weggeraeumt.
func throw(new_item: ItemData, from: Vector3, speed := Vector3.ZERO) -> void:
	put_away()
	item = new_item
	_toy = PropLook.create(item.model)
	add_child(_toy)
	_rest_height = RADIUS if item.rolls else 0.0
	_toy.position = from.max(Vector3(-INF, _rest_height, -INF))
	_toy.rotation.y = randf_range(-0.6, 0.6)
	_speed = speed
	_resting = false


func put_away() -> void:
	if _toy != null:
		_toy.queue_free()
	_toy = null
	item = null
	_nudge_in = -1.0


## Das Tier stupst das Spielzeug nach so vielen Sekunden an.
func nudge_after(seconds: float, direction: Vector3) -> void:
	_nudge_in = seconds
	_nudge_to = direction


func _process(delta: float) -> void:
	if _toy == null:
		return
	if _nudge_in > 0.0:
		_nudge_in -= delta
		if _nudge_in <= 0.0:
			var side := _nudge_to.rotated(Vector3.UP, randf_range(-0.7, 0.7))
			_speed = side * (1.9 if item.rolls else 0.8) + Vector3.UP * (1.0 if item.rolls else 1.4)
			_resting = false
	if _resting:
		return
	delta = minf(delta, 0.05)
	_speed.y -= GRAVITY * delta
	var next := _toy.position + _speed * delta
	if next.y <= _rest_height:
		next.y = _rest_height
		if _speed.y < -0.8:
			bounced.emit(-_speed.y)
			_speed.y *= -0.45 if item.rolls else -0.2
		else:
			_speed.y = 0.0
		var flat := Vector3(_speed.x, 0.0, _speed.z).move_toward(Vector3.ZERO, delta * (0.7 if item.rolls else 5.0))
		_speed = Vector3(flat.x, _speed.y, flat.z)
	# An Moebeln und Waenden abprallen, jede Achse fuer sich
	if not _free(Vector2(next.x, _toy.position.z)) and _free(spot()):
		_speed.x *= -0.6
		next.x = _toy.position.x
	if not _free(Vector2(next.x, next.z)) and _free(spot()):
		_speed.z *= -0.6
		next.z = _toy.position.z
	var inside := map.keep_inside(Vector2(next.x, next.z))
	next.x = inside.x
	next.z = inside.y
	if item.rolls:
		var moved := next - _toy.position
		var axis := Vector3(moved.z, 0.0, -moved.x)
		if axis.length() > 0.0001:
			_toy.global_rotate(axis.normalized(), axis.length() / RADIUS)
	_toy.position = next
	if _speed.length() < 0.05 and next.y <= _rest_height + 0.001:
		_resting = true
		_speed = Vector3.ZERO
		landed.emit()


func _free(at: Vector2) -> bool:
	return map == null or map.is_free(at)


func to_save() -> Dictionary:
	return {"id": String(item.id), "x": spot().x, "z": spot().y} if item != null else {}


func from_save(saved: Dictionary) -> void:
	var stored := Catalog.find(StringName(str(saved.get("id", ""))))
	if stored != null:
		throw(stored, Vector3(float(saved.get("x", 0.0)), 0.0, float(saved.get("z", 0.0))))
