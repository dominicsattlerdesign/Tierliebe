class_name FeedingPlace
extends Node3D
## Futter- und Wassernapf auf dem Futterplatz: welche Naepfe dort stehen, was darin ist und wie voll sie sind.

signal changed

const BOWL_SIDE := 0.34
const LIFT := 0.03

@export var inventory: Inventory

## Ist an dieser Stelle Platz, um zu stehen (spot, yaw)? Setzt das Zuhause.
var has_room: Callable = func(_spot: Vector2, _yaw: float) -> bool: return true

var food: ItemData
var food_level := 0.0
var water_level := 1.0

var _food_bowl: Node3D
var _water_bowl: Node3D
var _food_fill: Node3D
var _water_fill: Node3D
var _stream: Node3D


func _ready() -> void:
	inventory.equipped_changed.connect(func(slot: StringName, _item: ItemData) -> void:
		if slot in [&"food_bowl", &"water_bowl"]:
			rebuild())


func food_bowl_item() -> ItemData:
	return inventory.equipped(&"food_bowl")


func water_bowl_item() -> ItemData:
	return inventory.equipped(&"water_bowl")


func rebuild() -> void:
	for child in get_children():
		child.queue_free()
	_food_fill = null
	_food_bowl = _bowl(food_bowl_item(), -BOWL_SIDE)
	_water_bowl = _bowl(water_bowl_item(), BOWL_SIDE)
	_water_fill = PropLook.create(preload("res://game/models/items/water_fill.glb"))
	_water_bowl.add_child(_water_fill)
	_stream = null
	if water_bowl_item() != null and water_bowl_item().never_empty:
		water_level = 1.0
		_stream = PropLook.create(preload("res://game/models/items/water_stream.glb"))
		_water_bowl.add_child(_stream)
	if food != null:
		_make_food()
	_show()


func _bowl(item: ItemData, side: float) -> Node3D:
	var bowl := PropLook.create(item.model) if item != null else Node3D.new()
	bowl.position = Vector3(side, LIFT, 0.05)
	add_child(bowl)
	return bowl


func has_food() -> bool:
	return food != null and food_level > 0.0


func has_water() -> bool:
	return water_level > 0.05


## Fuellt den Napf; false, wenn noch Futter darin ist.
func fill_food(item: ItemData) -> bool:
	if has_food():
		return false
	food = item
	food_level = 1.0
	_make_food()
	_show()
	changed.emit()
	return true


func eat_some(share: float) -> void:
	food_level = maxf(food_level - share, 0.0)
	_show()
	changed.emit()


func clear_food() -> void:
	food = null
	food_level = 0.0
	if _food_fill != null:
		_food_fill.queue_free()
		_food_fill = null
	changed.emit()


func fill_water() -> void:
	water_level = 1.0
	_show()
	changed.emit()


## false, wenn nichts mehr da war.
func drink_some(share: float) -> bool:
	if not has_water():
		return false
	if not water_bowl_item().never_empty:
		water_level = maxf(water_level - share, 0.0)
		_show()
		changed.emit()
	return true


## In den Koordinaten des Zuhauses, wie alle Orte hier.
func food_position() -> Vector3:
	return transform * _food_bowl.position


func water_position() -> Vector3:
	return transform * _water_bowl.position


## Wo ein Tier zum Fressen steht: {spot, yaw}. reach = Abstand seiner Mitte zum Napf.
func food_spot(reach: float) -> Dictionary:
	return _spot(food_position(), reach)


func water_spot(reach: float) -> Dictionary:
	return _spot(water_position(), reach)


## Am liebsten von vorn; ist dort eine Wand oder ein Moebel, dann von hinten oder von der Seite dieses Napfes.
func _spot(bowl: Vector3, reach: float) -> Dictionary:
	var front := Vector2(basis.z.x, basis.z.z).normalized()
	var outward := Vector2(bowl.x - position.x, bowl.z - position.z)
	outward = (outward - front * outward.dot(front)).normalized()
	var first := {}
	for way: Vector2 in [front, -front, outward]:
		var place := {"spot": Vector2(bowl.x, bowl.z) + way * reach, "yaw": atan2(-way.x, -way.y)}
		if has_room.call(place.spot, place.yaw):
			return place
		if first.is_empty():
			first = place
	return first


## Trifft ein Strahl einen Napf? "food", "water" oder leer.
func pick(from: Vector3, direction: Vector3) -> StringName:
	for bowl: Array in [[food_position(), &"food"], [water_position(), &"water"]]:
		var hit: Variant = Plane(Vector3.UP, bowl[0].y + 0.06).intersects_ray(from, direction)
		if hit != null and (hit as Vector3).distance_to(bowl[0]) < 0.31:
			return bowl[1]
	return &""


## Laesst sich Futter hier ablegen?
func takes_food_at(from: Vector3, direction: Vector3) -> bool:
	if pick(from, direction) == &"food":
		return true
	var hit: Variant = Plane(Vector3.UP, 0.1).intersects_ray(from, direction)
	return hit != null and (hit as Vector3).distance_to(food_position()) < 0.6


func to_save() -> Dictionary:
	return {"food": String(food.id) if food != null else "", "food_level": food_level, "water_level": water_level}


func from_save(saved: Dictionary) -> void:
	food = Catalog.find(StringName(str(saved.get("food", ""))))
	food_level = clampf(float(saved.get("food_level", 0.0)), 0.0, 1.0) if food != null else 0.0
	water_level = clampf(float(saved.get("water_level", 1.0)), 0.0, 1.0)


func _make_food() -> void:
	if _food_fill != null:
		_food_fill.queue_free()
	_food_fill = PropLook.create(food.fill_model)
	_food_bowl.add_child(_food_fill)


func _show() -> void:
	if _food_fill != null:
		var amount := clampf(food_level, 0.0, 1.0)
		_food_fill.scale = Vector3(lerpf(0.4, 1.0, sqrt(amount)), lerpf(0.75, 1.0, amount), lerpf(0.4, 1.0, sqrt(amount)))
		_food_fill.visible = amount > 0.0
	if _water_fill != null:
		_water_fill.visible = has_water()
		_water_fill.position.y = -0.028 * (1.0 - water_level)
		_water_fill.scale = Vector3(lerpf(0.72, 1.0, water_level), 1.0, lerpf(0.72, 1.0, water_level))
