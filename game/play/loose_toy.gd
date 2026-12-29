class_name LooseToy
extends Node3D
## Ein einzelnes Spielzeug im Zimmer. Es faellt, rollt, prallt ab und laesst sich anstupsen; in der Hand (ToyGuide) oder
## unter einer Pfote (ChaseToy) bewegt es jemand anderes.

signal landed
signal bounced(speed: float)

const GRAVITY := 7.0
## In den kleinen Metern eines Kaefigs faellt es sonst wie in Zeitlupe.
const GRAVITY_INSIDE := 15.0
## Im Wasser sinkt es langsam zu Boden.
const SINKS := 1.1

var item: ItemData
var ground: ToyGround
var speed := Vector3.ZERO
## Die Hand fuehrt es gerade.
var in_hand := false
## Dieses Tier haelt es fest; null = keins.
var held_by: PetHome
## So schnell bewegt es sich wirklich, geglaettet; Tiere achten darauf.
var pace := 0.0

var _model: Node3D
var _resting := true
var _before := Vector3.ZERO


func _init(new_item: ItemData, new_ground: ToyGround) -> void:
	item = new_item
	ground = new_ground
	_model = PropLook.create(item.model)
	add_child(_model)


## Das Tier, in dessen geschlossenem Zuhause es liegt; null = im Zimmer.
func nest() -> Enclosure:
	return ground.home


func radius() -> float:
	return (item as ToyData).girth if item is ToyData else 0.115


func rolls() -> bool:
	return item.rolls


## Vom Ursprung bis zum Boden, wenn es liegt.
func rest_height() -> float:
	return radius() if rolls() else 0.0


func spot() -> Vector2:
	return Vector2(position.x, position.z)


func is_resting() -> bool:
	return _resting and not in_hand and held_by == null


## Setzt es in Bewegung.
func push(new_speed: Vector3) -> void:
	speed = new_speed
	_resting = false


## Die Hand fuehrt es: Das Modell rollt dabei, wie es sich fuer einen Ball gehoert.
func carry(to: Vector3, delta: float) -> void:
	_roll(to - position)
	position = to
	_resting = false
	speed = speed.lerp((to - _before) / maxf(delta, 0.001), 0.35)


func _process(delta: float) -> void:
	var moved := position - _before
	_before = position
	pace = lerpf(pace, Vector2(moved.x, moved.z).length() / maxf(delta, 0.001), 1.0 - exp(-8.0 * delta))
	if _resting or in_hand or held_by != null:
		return
	_fly(minf(delta, 0.05))


func _fly(delta: float) -> void:
	if ground.is_water():
		speed = Vector3(speed.x, maxf(speed.y + GRAVITY_INSIDE * delta - 4.0 * delta, -SINKS), speed.z)
	var glides: float = item.glides if item is ToyData and position.y > ground.base_at(spot()) + 0.05 else 0.0
	speed.y -= (GRAVITY if nest() == null else GRAVITY_INSIDE) * (1.0 - glides) * delta
	if glides > 0.0:
		_model.rotate_y(speed.length() * 4.0 * delta)
	var next := position + speed * delta
	var bottom := position.y - rest_height()
	# An Moebeln und Waenden abprallen, jede Achse fuer sich
	if _blocked(Vector2(next.x, position.z), bottom):
		speed.x *= -0.6
		next.x = position.x
	if _blocked(Vector2(next.x, next.z), bottom):
		speed.z *= -0.6
		next.z = position.z
	var inside := ground.keep_inside(Vector2(next.x, next.z))
	next.x = inside.x
	next.z = inside.y
	var floor_at := ground.height_at(inside, radius() * 0.5) + rest_height()
	if next.y <= floor_at:
		next.y = floor_at if position.y >= floor_at - 0.02 else move_toward(position.y, floor_at, delta * 2.0)
		if speed.y < -0.8:
			bounced.emit(-speed.y)
			speed.y *= -0.45 if rolls() else -0.2
		else:
			speed.y = 0.0
		var flat := Vector3(speed.x, 0.0, speed.z).move_toward(Vector3.ZERO, delta * (0.7 if rolls() else 5.0))
		speed = Vector3(flat.x, speed.y, flat.z)
	_roll(next - position)
	position = next
	if speed.length() < 0.05 and next.y <= floor_at + 0.001:
		if ground.is_free(spot(), radius()):
			_resting = true
			speed = Vector3.ZERO
			landed.emit()
		else:
			# Auf einem Moebel oder einer Kante bleibt nichts liegen: weiter zum naechsten freien Platz
			var way := ground.nearest_free(spot(), radius()) - spot()
			way = way.normalized() * 1.1 if way.length() > 0.02 else Vector2.RIGHT
			speed = Vector3(way.x, 0.9 if ground.height_at(spot(), radius()) > 0.12 else 0.0, way.y)


func _blocked(at: Vector2, bottom: float) -> bool:
	var there := ground.obstacle(at, radius(), bottom)
	if there == null:
		return false
	# Steckt es schon darin, darf es heraus
	return there.apart(at) <= there.apart(spot())


func _roll(moved: Vector3) -> void:
	if not rolls():
		return
	var axis := Vector3(moved.z, 0.0, -moved.x)
	if axis.length() > 0.0001:
		_model.global_rotate((global_basis * axis).normalized(), axis.length() / radius())
