class_name CageFeeding
extends FeedingPlace
## Futterstelle im Gehege: Napf und Trinkflasche sind dort Moebel und stehen, wo das Kind sie hinstellt.

@export var furnishing: Furnishing
@export_group("Wasser")
@export var water_model: PackedScene = preload("res://game/models/hamster/ham_bottle_water.glb")
## Wo der Wasserstand beginnt und wo getrunken wird, etwa am Ende des Roehrchens.
@export var water_at := Vector3(0, 0.68, 0)
@export var drink_at := Vector3(0, 0.51, 0.24)
## Aus einem runden Napf laesst sich von jeder Seite trinken.
@export var from_any_side := false

var map: RoomMap

var _bowl_piece: Furnishing.Placed
var _bottle: Furnishing.Placed


func _ready() -> void:
	pass


func food_bowl_item() -> ItemData:
	return _bowl_piece.data if _bowl_piece != null else null


func water_bowl_item() -> ItemData:
	return _bottle.data if _bottle != null else null


## Nach jedem Umraeumen. Stehen mehrere Naepfe da, gilt der zuletzt aufgestellte.
func rebuild() -> void:
	var bowls := furnishing.with_role(&"food_bowl")
	var bottles := furnishing.with_role(&"water")
	var bowl: Furnishing.Placed = bowls.back() if not bowls.is_empty() else null
	var bottle: Furnishing.Placed = bottles.back() if not bottles.is_empty() else null
	if bowl != _bowl_piece:
		if _food_fill != null and is_instance_valid(_food_fill):
			_food_fill.queue_free()
		_food_fill = null
		_bowl_piece = bowl
		_food_bowl = bowl.node if bowl != null else null
		if food != null and bowl != null:
			_make_food()
	if bottle != _bottle:
		if _water_fill != null and is_instance_valid(_water_fill):
			_water_fill.queue_free()
		_water_fill = null
		_bottle = bottle
		if bottle != null:
			_water_fill = PropLook.create(water_model)
			_water_fill.position = water_at
			bottle.node.add_child(_water_fill)
	_show()


func has_food() -> bool:
	return _bowl_piece != null and super()


func has_water() -> bool:
	return _bottle != null and super()


func fill_food(item: ItemData) -> bool:
	return _bowl_piece != null and super(item)


func food_position() -> Vector3:
	return _bowl_piece.node.position + Vector3.UP * 0.1 if _bowl_piece != null else Vector3.ZERO


func water_position() -> Vector3:
	return _bottle.node.transform * drink_at if _bottle != null else Vector3.ZERO


## Zum runden Napf geht es von der Seite, die am freiesten ist; am liebsten so, dass das Kind das Gesicht sieht.
func food_spot(reach: float) -> Dictionary:
	return _round_about(_bowl_piece, reach)


func _round_about(piece: Furnishing.Placed, reach: float) -> Dictionary:
	if piece == null:
		return {"spot": Vector2.ZERO, "yaw": 0.0}
	var best := Vector2(0, -1)
	# Erst mit etwas Luft; steht es eng, dann wenigstens innerhalb der Waende
	for room: float in [0.35, 0.5, 0.0]:
		var found := false
		for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, PI]:
			var way := Vector2(0, -1).rotated(turn)
			var at := piece.spot + way * (reach + room)
			if map.is_free(at) if room > 0.0 else map.keep_inside(at).is_equal_approx(at):
				best = way
				found = true
				break
		if found:
			break
	return {"spot": piece.spot + best * reach, "yaw": atan2(-best.x, -best.y)}


func water_spot(reach: float) -> Dictionary:
	if _bottle == null:
		return {"spot": Vector2.ZERO, "yaw": 0.0}
	if from_any_side:
		return _round_about(_bottle, reach)
	# Vor das Roehrchen; steht dort etwas, dann seitlich daneben
	var end := _bottle.beside(Vector2(0, drink_at.z))
	var best := {}
	for way: Vector2 in [Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)]:
		var out := way.rotated(-_bottle.yaw)
		var place := {"spot": end + out * reach, "yaw": atan2(-out.x, -out.y)}
		if furnishing.has_room_for_user(place.spot, place.yaw, _bottle):
			return place
		if best.is_empty():
			best = place
	return best


func pick(from: Vector3, direction: Vector3) -> StringName:
	var hit := furnishing.pick(from, direction)
	if hit.is_empty():
		return &""
	return &"food" if hit.piece == _bowl_piece else &"water" if hit.piece == _bottle else &""


func _show() -> void:
	if _food_fill != null:
		var amount := sqrt(clampf(food_level, 0.0, 1.0))
		_food_fill.scale = Vector3(lerpf(0.45, 1.0, amount), lerpf(0.7, 1.0, amount), lerpf(0.45, 1.0, amount))
		_food_fill.visible = food_level > 0.0
	if _water_fill != null:
		_water_fill.visible = water_level > 0.05
		_water_fill.scale.y = maxf(water_level, 0.05)
