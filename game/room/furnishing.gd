class_name Furnishing
extends Node3D
## Baukasten fuer die Einrichtung: aufstellen, verschieben, drehen, wegraeumen. Prueft Platz und Waende und merkt
## sich alles fuer den Spielstand. Ob man ein Moebel besitzt, prueft die Oberflaeche ueber das Inventar.

signal changed

class Placed:
	var data: FurnitureData
	var node: Node3D
	## Ort (x, z) und Drehung um die Hochachse.
	var spot := Vector2.ZERO
	var yaw := 0.0
	var bounds: AABB
	## Gehoert genau diesem Tier (PetBook), etwa das Terrarium einer bestimmten Schlange; leer = allen.
	var owner: StringName = &""
	## Dasselbe Stueck in den Metern der Welt, wenn dieses hier nur dessen Abbild ist (MirrorFurnishing).
	var original: Placed

	## Ein Punkt neben dem Moebel; at = (rechts, vorn) in seinen eigenen Richtungen.
	func beside(at: Vector2) -> Vector2:
		return spot + at.rotated(-yaw)

const WALL_GAP := 0.03
## Wer etwas benutzt, braucht davor so viel Platz um sich (halbe Breite), der Laenge nach das Anderthalbfache.
const USER := 0.38

var room_size := Vector2(15.0, 11.0)
var placed: Array[Placed] = []
## Hoehe der Decke, an der Haengendes haengt.
var ceiling := 0.0
## Wasserhoehe, auf der Schwimmpflanzen liegen.
var float_height := 0.0
## Fenster, Tueren und Bilder, neben denen an der Wand Haengendes bleiben muss: [Mitte, Groesse, Drehung, unten, oben].
var on_walls: Array = []
## Belegte Stellen ohne Moebel, etwa der Filter: [Mitte, Groesse, Drehung, Hoehe].
var reserved: Array = []
## Hier steht nichts, aber jeder darf hindurch, etwa vor der Gartentuer: [Mitte, Groesse].
var keep_clear: Array = []
## Hoehe des Bodens an einem Ort, etwa auf einem Huegel.
var ground: Callable = func(_at: Vector2) -> float: return 0.0
## Mitte der Flaeche; nur ein Abbild liegt nicht um den Ursprung.
var center := Vector2.ZERO
## Eingezaeunte Bereiche neben der Hauptflaeche, etwa die Ponyweide: HabitatData.id -> Rechteck. Was fuer diesen
## Lebensraum gemacht ist (ItemData.made_for), steht nur dort, alles andere nur in der Hauptflaeche.
var areas: Dictionary[StringName, Rect2] = {}


## Stellt etwas auf; null, wenn dort kein Platz ist.
func place(data: FurnitureData, spot: Vector2, yaw := 0.0, check := true) -> Placed:
	if check and not fits(data, spot, yaw):
		return null
	var piece := Placed.new()
	piece.data = data
	piece.node = data.build()
	piece.bounds = PropLook.bounds(piece.node)
	add_child(piece.node)
	placed.append(piece)
	_put(piece, spot, yaw)
	changed.emit()
	return piece


func move(piece: Placed, spot: Vector2, yaw: float) -> bool:
	if not fits(piece.data, spot, yaw, piece):
		return false
	_put(piece, spot, yaw)
	changed.emit()
	return true


func remove(piece: Placed) -> bool:
	if not can_remove(piece) or not piece in placed:
		return false
	placed.erase(piece)
	piece.node.queue_free()
	changed.emit()
	return true


## Tauscht ein Stueck gegen ein anderes mit derselben Aufgabe, etwa ein groesseres Aquarium.
func swap(piece: Placed, data: FurnitureData, spot: Vector2, yaw: float) -> Placed:
	placed.erase(piece)
	piece.node.queue_free()
	return place(data, spot, yaw, false)


## Wichtiges bleibt, ausser es steht noch ein zweites Stueck fuer dieselbe Aufgabe da. Worin ein Tier wohnt, bleibt immer.
func can_remove(piece: Placed) -> bool:
	if piece.data.role == &"cage":
		return false
	return not piece.data.is_essential() or placed.any(func(other: Placed) -> bool: return other != piece and other.data.role == piece.data.role and area_of(other.data) == area_of(piece.data))


## Wo dieses Moebel stehen darf.
func area_of(data: FurnitureData) -> Rect2:
	return areas.get(data.made_for, Rect2(center - room_size / 2.0, room_size))


func with_role(role: StringName) -> Array[Placed]:
	return placed.filter(func(piece: Placed) -> bool: return piece.data.role == role)


func find(id: StringName) -> Placed:
	for piece in placed:
		if piece.data.id == id:
			return piece
	return null


func find_role(role: StringName) -> Placed:
	for piece in placed:
		if piece.data.role == role:
			return piece
	return null


func count(id: StringName) -> int:
	return placed.reduce(func(sum: int, piece: Placed) -> int: return sum + int(piece.data.id == id), 0)


## Passt es dort hin, ohne in Waende oder andere Moebel zu ragen? Teppiche duerfen ueberall liegen.
func fits(data: FurnitureData, spot: Vector2, yaw: float, ignore: Placed = null) -> bool:
	yaw = yaw_at(data, spot, yaw)
	var corners := _corners(data, spot, yaw)
	var area := area_of(data)
	for corner in corners:
		var off := (corner - area.get_center()).abs()
		if off.x > area.size.x / 2.0 - WALL_GAP or off.y > area.size.y / 2.0 - WALL_GAP:
			return false
	if data.flat:
		return true
	if data.mounted:
		if spot.distance_to(clamp_to_room(data, spot, yaw)) > 0.02:
			return false
		for taken: Array in on_walls:
			if data.heights().x < taken[4] and data.heights().y > taken[3] and not Geometry2D.intersect_polygons(corners, _box(taken[0], taken[1], taken[2])).is_empty():
				return false
	for taken: Array in reserved:
		if not data.floats and not Geometry2D.intersect_polygons(corners, _box(taken[0], taken[1], taken[2])).is_empty():
			return false
	for clear: Array in keep_clear:
		if not data.is_up() and not Geometry2D.intersect_polygons(corners, _box(clear[0], clear[1], 0.0)).is_empty():
			return false
	for other in placed:
		if other != ignore and not other.data.flat and other.data.floats == data.floats and _meet(data, other.data) \
				and not Geometry2D.intersect_polygons(corners, _corners(other.data, other.spot, other.yaw)).is_empty():
			return false
	return true


## Haengendes darf ueber Niedrigem haengen.
func _meet(a: FurnitureData, b: FurnitureData) -> bool:
	if not a.is_up() and not b.is_up():
		return true
	return a.heights().x < b.heights().y and b.heights().x < a.heights().y


## Der naechste erlaubte Ort innerhalb der Waende.
func clamp_to_room(data: FurnitureData, spot: Vector2, yaw: float) -> Vector2:
	if data.mounted:
		return _on_wall(data, spot)
	var reach := Vector2.ZERO
	for corner in _corners(data, Vector2.ZERO, yaw):
		reach = reach.max(corner.abs())
	var area := area_of(data)
	var middle := area.get_center()
	var limit := (area.size / 2.0 - reach - Vector2.ONE * (WALL_GAP + 0.001)).max(Vector2.ZERO)
	return spot.clamp(middle - limit, middle + limit)


## An der Wand bestimmt die naechste Wand die Drehung.
func yaw_at(data: FurnitureData, spot: Vector2, yaw: float) -> float:
	return _wall_near(spot) if data.mounted else yaw


## Hinten, links oder rechts; vorn schaut das Kind herein.
func _wall_near(spot: Vector2) -> float:
	var back := spot.y + room_size.y / 2.0
	var side := room_size.x / 2.0 - absf(spot.x)
	return 0.0 if back <= side else PI / 2 if spot.x < 0.0 else -PI / 2


func _on_wall(data: FurnitureData, spot: Vector2) -> Vector2:
	var yaw := _wall_near(spot)
	var along := (room_size.x if yaw == 0.0 else room_size.y) / 2.0 - data.footprint.x / 2.0 - WALL_GAP - 0.001
	var off := data.footprint.y / 2.0 + WALL_GAP + 0.001
	if yaw == 0.0:
		return Vector2(clampf(spot.x, -along, along), off - room_size.y / 2.0)
	return Vector2((room_size.x / 2.0 - off) * -signf(yaw), clampf(spot.y, -along, along))


## Irgendein freier Platz, moeglichst nah an near; NAN-Vektor, wenn der Raum voll ist.
func find_space(data: FurnitureData, near: Vector2, yaw := 0.0, ignore: Placed = null) -> Vector2:
	var best := Vector2(NAN, NAN)
	var best_distance := INF
	var area := area_of(data)
	var cells := Vector2i((area.size / 0.4).ceil())
	for x in range(-cells.x, cells.x + 1):
		for y in range(-cells.y, cells.y + 1):
			var spot := clamp_to_room(data, area.get_center() + Vector2(x, y) * 0.2, yaw)
			var distance := spot.distance_squared_to(near)
			if distance < best_distance and fits(data, spot, yaw, ignore):
				best = spot
				best_distance = distance
	return best


## Ist an dieser Stelle Platz fuer ein Tier? ignore = das Moebel, das es gerade benutzt.
func is_open(at: Vector2, radius: float, ignore: Placed = null) -> bool:
	var main := Rect2(center - room_size / 2.0, room_size)
	if not main.grow(-radius).has_point(at) and not areas.values().any(func(area: Rect2) -> bool: return area.grow(-radius).has_point(at)):
		return false
	for other in placed:
		if other != ignore and not (other.data.flat or other.data.soft or other.data.floats or other.data.is_up()) \
				and RoomMap._distance_to_box(at, other.spot, other.data.footprint, other.yaw) < radius:
			return false
	return reserved.all(func(taken: Array) -> bool: return RoomMap._distance_to_box(at, taken[0], taken[1], taken[2]) >= radius)


## Kann ein Tier an spot stehen und nach yaw schauen, ohne dass es hinten in der Wand steckt?
func has_room_for_user(spot: Vector2, yaw: float, ignore: Placed = null) -> bool:
	return is_open(spot, USER, ignore) and is_open(spot - Vector2(sin(yaw), cos(yaw)) * USER * 0.6, USER, ignore)


## Von wo dieses Moebel benutzt wird, wenn es an spot steht: [{spot, yaw, free}], yaw = Blick zum Moebel hin. Frisst
## ein Tier lieber von der Rueckseite, weil vorn eine Wand ist, steht hier die Rueckseite.
func use_sides(data: FurnitureData, spot: Vector2, yaw: float, piece: Placed = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for point in data.use_points():
		var turns := [0.0, PI] if data.use_from > 0.0 and data.role == &"feeding" else [0.0]
		var first := {}
		for turn: float in turns:
			var way := point.rotated(turn - yaw)
			var facing := atan2(-way.x, -way.y)
			var side := {"spot": spot + way, "yaw": facing, "free": has_room_for_user(spot + way, facing, piece) if data.use_from > 0.0 else is_open(spot + way, USER, piece)}
			if first.is_empty() or side.free and not first.free:
				first = side
		out.append(first)
	return out


## Kommt ein Tier heran? Durch einen Torbogen genuegt eine freie Seite.
func can_use(piece: Placed) -> bool:
	var sides := use_sides(piece.data, piece.spot, piece.yaw, piece)
	var is_free := func(side: Dictionary) -> bool: return side.free
	return sides.is_empty() or (sides.any(is_free) if piece.data.role == &"arch" else sides.all(is_free))


## Alles mit dieser Aufgabe, an das ein Tier auch herankommt.
func usable(role: StringName) -> Array[Placed]:
	return with_role(role).filter(can_use)


## Stellflaechen, um die das Tier herumgeht.
func obstacles() -> Array:
	return placed.filter(func(piece: Placed) -> bool: return not piece.data.flat and not piece.data.floats and not piece.data.soft) \
			.map(func(piece: Placed) -> Array: return [piece.spot, piece.data.footprint, piece.yaw, piece.bounds.end.y, piece.bounds.position.y if piece.data.is_up() else 0.0]) + reserved


## Tueren von Haeuschen und Laufraedern fuer RoomMap.
func gates() -> Array:
	return placed.filter(func(piece: Placed) -> bool: return piece.data.entrance > 0.0) \
			.map(func(piece: Placed) -> Array: return [piece.spot, piece.beside(Vector2(0, piece.data.entrance)), piece.beside(Vector2(0, -piece.data.entrance))])


## Trifft ein Strahl (in den Koordinaten dieses Knotens) ein Moebel? Liefert das vorderste; Teppiche nur, wenn sonst nichts getroffen ist.
func pick(from: Vector3, direction: Vector3) -> Dictionary:
	var best := {}
	for piece in placed:
		var to_piece := piece.node.transform.affine_inverse()
		var hit: Variant = piece.bounds.intersects_ray(to_piece * from, to_piece.basis * direction)
		if hit != null:
			var distance := from.distance_to(piece.node.transform * (hit as Vector3)) + (100.0 if piece.data.flat else 0.0)
			if best.is_empty() or distance < best.distance:
				best = {"piece": piece, "distance": distance}
	return best


func clear() -> void:
	for piece in placed:
		piece.node.queue_free()
	placed.clear()


func to_save() -> Dictionary:
	return {"placed": placed.map(func(piece: Placed) -> Dictionary:
		var out := {
			"id": String(piece.data.id), "x": snappedf(piece.spot.x, 0.001), "z": snappedf(piece.spot.y, 0.001),
			"yaw": snappedf(rad_to_deg(piece.yaw), 0.1),
		}
		if piece.owner != &"":
			out["owner"] = String(piece.owner)
		return out)}


func from_save(saved: Dictionary) -> void:
	clear()
	for entry: Dictionary in saved.get("placed", []):
		var data := Catalog.find(StringName(str(entry.get("id", "")))) as FurnitureData
		if data != null:
			var yaw := deg_to_rad(float(entry.get("yaw", 0.0)))
			var piece := place(data, clamp_to_room(data, Vector2(float(entry.get("x", 0.0)), float(entry.get("z", 0.0))), yaw), yaw, false)
			piece.owner = StringName(str(entry.get("owner", "")))


func _put(piece: Placed, spot: Vector2, yaw: float) -> void:
	yaw = yaw_at(piece.data, spot, yaw)
	piece.spot = spot
	piece.yaw = wrapf(yaw, -PI, PI)
	piece.node.position = Vector3(spot.x, height_of(piece.data) + ground.call(spot), spot.y)
	piece.node.rotation.y = yaw
	if piece.data.hangs:
		(piece.node as HangingPiece).hang(ceiling)


func height_of(data: FurnitureData) -> float:
	return float_height if data.floats else 0.0


func _corners(data: FurnitureData, spot: Vector2, yaw: float) -> PackedVector2Array:
	return _box(spot, data.footprint, yaw)


func _box(spot: Vector2, footprint: Vector2, yaw: float) -> PackedVector2Array:
	var half := footprint / 2.0
	var out: PackedVector2Array = []
	for corner: Vector2 in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		# Drehung um Y dreht in der (x, z)-Ebene andersherum
		out.append(spot + corner.rotated(-yaw))
	return out
