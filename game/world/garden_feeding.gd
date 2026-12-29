class_name GardenFeeding
extends CageFeeding
## Fressen und Trinken im Garten, fuer ein Tier: aus der Futterstelle und der Traenke, wenn das Kind sie aufgestellt hat.
## Ohne Traenke trinkt es aus dem Teich, ohne Futterstelle geht es zum Fressen ins Haus (Outing).

## Oberkante des Napfs in der Futterstelle und Wasserstand der Traenke, in der Welt.
const BOWL := Vector3(0, 0.045, 0)
const TROUGH := Vector3(0, 0.07, 0)

## Die Futterstelle zu Hause.
var at_home: FeedingPlace
## Groesse seiner Meter in der Welt.
var zoom := 1.0
## Hinter dem Zaun gibt es keinen Teich.
var is_fenced := false

static var _pond := ItemData.new()


func _init(home_feeding: FeedingPlace, mirror: MirrorFurnishing, new_map: RoomMap) -> void:
	name = "GardenFeeding"
	at_home = home_feeding
	inventory = home_feeding.inventory
	furnishing = mirror
	zoom = mirror.zoom
	map = new_map
	water_model = preload("res://game/models/cat/cat_water.glb")
	water_at = Vector3.ZERO
	drink_at = Vector3(0, 0.12 / zoom, 0)
	from_any_side = true


## Steht draussen ein Napf?
func has_bowl() -> bool:
	return _bowl_piece != null


func has_trough() -> bool:
	return _bottle != null


func _holder(piece: Furnishing.Placed, at: Vector3, size: float) -> Node3D:
	var holder := Node3D.new()
	holder.transform = Transform3D(Basis.from_scale(Vector3.ONE * size), at)
	piece.original.node.add_child(holder)
	return holder


## Wie _holder(), nur dass ein hoher Trog selbst sagt, wo die Fuellung liegt.
func _filled(piece: Furnishing.Placed, at: Vector3, size: float) -> Node3D:
	return _holder(piece, Vector3.UP * piece.data.fill.x, piece.data.fill.y) if piece.data.fill.y > 0.0 else _holder(piece, at, size)


func rebuild() -> void:
	var bowls := furnishing.with_role(&"food_bowl")
	var troughs := furnishing.with_role(&"water")
	var bowl: Furnishing.Placed = bowls.back() if not bowls.is_empty() else null
	var trough: Furnishing.Placed = troughs.back() if not troughs.is_empty() else null
	if bowl != _bowl_piece:
		if is_instance_valid(_food_bowl):
			_food_bowl.queue_free()
		_food_fill = null
		_bowl_piece = bowl
		_food_bowl = _filled(bowl, BOWL, 0.92 if zoom >= 1.0 else zoom * 1.5) if bowl != null else null
		if food != null and bowl != null:
			_make_food()
	if trough != _bottle:
		if is_instance_valid(_water_bowl):
			_water_bowl.queue_free()
		_water_fill = null
		_bottle = trough
		_water_bowl = _filled(trough, TROUGH, 0.82) if trough != null else null
		if trough != null:
			_water_fill = PropLook.create(water_model)
			_water_bowl.add_child(_water_fill)
	_show()


func food_bowl_item() -> ItemData:
	return super() if has_bowl() else at_home.food_bowl_item()


func water_bowl_item() -> ItemData:
	return super() if has_trough() else _pond


func has_food() -> bool:
	return super() if has_bowl() else at_home.has_food()


func has_water() -> bool:
	return has_trough() or not is_fenced


func drink_some(_share: float) -> bool:
	return true


func water_position() -> Vector3:
	if has_trough():
		return super()
	var shore := _shore()
	return Vector3(shore.edge.x, 0.05, shore.edge.y)


func water_spot(reach: float) -> Dictionary:
	if has_trough():
		return _round_about(_bottle, 0.35 / zoom - 0.1 + reach * 0.75)
	var shore := _shore()
	return {"spot": shore.edge - shore.way * (reach - 0.06), "yaw": atan2(shore.way.x, shore.way.y)}


func food_spot(reach: float) -> Dictionary:
	return _round_about(_bowl_piece, reach) if has_bowl() else at_home.food_spot(reach)


## Die Stelle am Teich, an der es trinkt.
func _shore() -> Dictionary:
	var entry: Array = GardenLayout.SHORE[1]
	return {"edge": (entry[0] + Vector2(Garden.CENTER.x, Garden.CENTER.z)) / zoom, "way": (entry[1] as Vector2).normalized()}
