class_name FishFeeding
extends FeedingPlace
## Futter im Wasser: Flocken fallen auf die Oberflaeche, treiben kurz, sinken langsam und bleiben am Boden liegen,
## bis der Fisch sie holt.

signal splashed(at: Vector2)

const BITS := 6
## So viele Stuecke mehr fuer jeden weiteren Fisch.
const BITS_EACH := 3
const FLOATS_FOR := Vector2(3.0, 9.0)
const SINKS := 0.16

class Bit:
	var node: Node3D
	var speed := Vector3.ZERO
	var wet := false
	var floats_until := 0.0
	var age := 0.0
	## Dieser Fisch schwimmt gerade darauf zu.
	var claimed_by: Object

var bits: Array[Bit] = []
## So viele Fische essen mit.
var eaters := 1

var _map: WaterMap
var _drop := Vector2(NAN, NAN)


func _ready() -> void:
	pass


func use_map(map: WaterMap) -> void:
	_map = map


func rebuild() -> void:
	# Nach dem Laden liegt das restliche Futter schon im Wasser
	if food != null and food_level > 0.0 and bits.is_empty() and _map != null:
		_scatter(maxi(roundi(food_level * portion()), 1), true)


func has_food() -> bool:
	return not bits.is_empty()


func portion() -> int:
	return BITS + BITS_EACH * (eaters - 1)


func has_water() -> bool:
	return true


func fill_food(item: ItemData) -> bool:
	if has_food():
		return false
	food = item
	food_level = 1.0
	_scatter(portion(), false)
	_drop = Vector2(NAN, NAN)
	changed.emit()
	return true


func _scatter(count: int, wet: bool) -> void:
	var center := _drop if not is_nan(_drop.x) else Vector2(0.0, _map.size.y * 0.12)
	for i in count:
		var bit := Bit.new()
		bit.node = PropLook.create(food.fill_model)
		var at := _within(center + Vector2.from_angle(randf() * TAU) * randf_range(0.1, 0.75))
		bit.node.position = Vector3(at.x, _map.depth - 0.03 if wet else _map.depth + randf_range(0.6, 1.4), at.y)
		bit.node.rotation = Vector3(randf_range(-0.5, 0.5), randf() * TAU, randf_range(-0.5, 0.5))
		bit.wet = wet
		bit.floats_until = randf_range(FLOATS_FOR.x, FLOATS_FOR.y)
		add_child(bit.node)
		for mesh in PropLook.meshes(bit.node):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bits.append(bit)


func _within(at: Vector2) -> Vector2:
	var limit := _map.size / 2.0 - Vector2.ONE * 0.75
	return at.clamp(-limit, limit)


func _process(delta: float) -> void:
	for bit in bits:
		bit.age += delta
		var at := bit.node.position
		if not bit.wet:
			bit.speed.y -= 6.0 * delta
			at += bit.speed * delta
			if at.y <= _map.depth:
				at.y = _map.depth - 0.02
				bit.wet = true
				bit.age = 0.0
				splashed.emit(Vector2(at.x, at.z))
		elif bit.age > bit.floats_until:
			var ground := _map.floor_below(Vector2(at.x, at.z)) + 0.06
			if at.y > ground:
				at += Vector3(sin(bit.age * 1.7) * 0.10, -SINKS, cos(bit.age * 1.3) * 0.08) * delta
				bit.node.rotate_object_local(Vector3.RIGHT, delta * 0.8)
				at.y = maxf(at.y, ground)
		else:
			at.x += sin(bit.age * 0.9 + at.z) * 0.05 * delta
			at.y = _map.depth - 0.02 + 0.015 * sin(bit.age * 2.6 + at.x * 3.0)
		bit.node.position = at


## Das naechste Stueck, auf das nicht schon ein anderer zuschwimmt; hoechstens so hoch ueber dem Boden.
func nearest_bit(to: Vector3, eater: Object = null, below := INF) -> Bit:
	var best: Bit = null
	for bit in bits:
		if bit.node.position.y > below or is_instance_valid(bit.claimed_by) and bit.claimed_by != eater:
			continue
		if best == null or bit.node.position.distance_to(to) < best.node.position.distance_to(to):
			best = bit
	return best


## Der Fisch hat ein Stueck erwischt. Liefert, ob es das letzte war.
func swallow(bit: Bit) -> bool:
	bits.erase(bit)
	bit.node.queue_free()
	food_level = float(bits.size()) / portion()
	if bits.is_empty():
		clear_food()
	changed.emit()
	return bits.is_empty()


func clear_food() -> void:
	for bit in bits:
		bit.node.queue_free()
	bits.clear()
	super()


## Ueber dem Wasser, dort haengt auch die Dose.
func food_position() -> Vector3:
	return Vector3(0, _map.depth + 0.35, _map.size.y * 0.12)


func water_position() -> Vector3:
	return Vector3(0, _map.depth, 0)


## Zum Betteln an die Scheibe, dem Kind entgegen.
func food_spot(_reach: float) -> Dictionary:
	return {"spot": Vector2(0, _map.size.y * 0.25), "yaw": 0.0}


func water_spot(reach: float) -> Dictionary:
	return food_spot(reach)


func pick(_from_point: Vector3, _direction: Vector3) -> StringName:
	return &""


## Ueberall ins Wasser; das Futter faellt dort hinein, wo der Finger war.
func takes_food_at(from: Vector3, direction: Vector3) -> bool:
	var box := AABB(Vector3(-_map.size.x / 2.0, 0, -_map.size.y / 2.0), Vector3(_map.size.x, _map.depth + 1.2, _map.size.y))
	var hit: Variant = box.intersects_ray(from, direction)
	if hit == null:
		return false
	var top: Variant = Plane(Vector3.UP, _map.depth).intersects_ray(from, direction)
	var at: Vector3 = top if top != null and box.has_point(top) else hit
	_drop = _within(Vector2(at.x, at.z))
	return true


func _show() -> void:
	pass
