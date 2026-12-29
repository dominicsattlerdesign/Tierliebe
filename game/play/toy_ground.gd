class_name ToyGround
extends RefCounted
## Der Boden, wie ihn ein Spielzeug sieht: das Zimmer, die oben offenen Gehege als Stufen und alle Moebel als Kloetze.
## Alle Orte in den Koordinaten des Wohnzimmers. Hand (ToyGuide) und rollendes Spielzeug (LooseToy) fragen beide hier.

## Darueber hebt die Hand das Spielzeug hinweg; um Hoeheres muss es herum.
const LIFT_OVER := 0.95
## Darueber rollt nichts hinauf.
const STEP := 0.04
## Abstand zu den Waenden.
const WALL := 0.3

class Block:
	var center := Vector2.ZERO
	var half := Vector2.ZERO
	var yaw := 0.0
	var top := 0.0
	## Podest eines offenen Geheges: Darauf darf Spielzeug liegen.
	var is_floor := false
	var home: Enclosure

	func apart(at: Vector2) -> float:
		return RoomMap._distance_to_box(at, center, half * 2.0, yaw)

	## Der naechste Punkt ausserhalb, mit so viel Abstand.
	func push_out(at: Vector2, distance: float) -> Vector2:
		var local := (at - center).rotated(yaw)
		var edge := local.clamp(-half, half)
		if edge.is_equal_approx(local):
			# Mittendrin: zur naechsten Seite
			var left := half - local.abs()
			if left.x < left.y:
				local.x = (half.x + distance) * (1.0 if local.x >= 0.0 else -1.0)
			else:
				local.y = (half.y + distance) * (1.0 if local.y >= 0.0 else -1.0)
		elif edge.distance_to(local) < distance:
			local = edge + (local - edge).normalized() * distance
		return center + local.rotated(-yaw)

var size := Vector2(15.0, 11.0)
var blocks: Array[Block] = []

## Wege um alles, was zu hoch zum Hinwegheben ist.
var _around: RoomMap


func read(furnishing: Furnishing, enclosures: Array[Enclosure]) -> void:
	size = furnishing.room_size
	blocks.clear()
	var tall := []
	for piece in furnishing.placed:
		if piece.data.flat or piece.data.is_up() and piece.bounds.position.y > LIFT_OVER:
			continue
		var home: Enclosure
		for one in enclosures:
			if one.piece_in_room() == piece and one.open_above:
				home = one
		if home == null:
			var block := _add(piece.spot, piece.data.footprint, piece.yaw, piece.bounds.end.y)
			if block.top > LIFT_OVER:
				tall.append([block.center, block.half * 2.0, block.yaw])
			continue
		_add_enclosure(piece, home, tall)
	_around = RoomMap.new(size, 0.2)
	_around.set_obstacles(tall)


func _add_enclosure(piece: Furnishing.Placed, home: Enclosure, tall: Array) -> void:
	var podium := _add(piece.spot, piece.data.footprint, piece.yaw, home.floor_height)
	podium.is_floor = true
	podium.home = home
	if home.rim > 0.0:
		var half := piece.data.footprint / 2.0
		for side: Array in [[Vector2(0, half.y), Vector2(half.x * 2.0, 0.08)], [Vector2(0, -half.y), Vector2(half.x * 2.0, 0.08)], [Vector2(half.x, 0), Vector2(0.08, half.y * 2.0)], [Vector2(-half.x, 0), Vector2(0.08, half.y * 2.0)]]:
			_add(piece.beside(side[0]), side[1], piece.yaw, home.rim)
	for inner in home.furnishing.placed:
		if inner.data.flat or inner.data.is_up() and inner.bounds.position.y * home.scale_in_room > LIFT_OVER:
			continue
		var block := _add(piece.beside(inner.spot * home.scale_in_room), inner.data.footprint * home.scale_in_room, piece.yaw + inner.yaw, home.floor_height + inner.bounds.end.y * home.scale_in_room)
		if block.top > LIFT_OVER:
			tall.append([block.center, block.half * 2.0, block.yaw])


func _add(center: Vector2, footprint: Vector2, yaw: float, top: float) -> Block:
	var block := Block.new()
	block.center = center
	block.half = footprint / 2.0
	block.yaw = yaw
	block.top = top
	blocks.append(block)
	return block


func keep_inside(at: Vector2) -> Vector2:
	var limit := size / 2.0 - Vector2.ONE * WALL
	return at.clamp(-limit, limit)


## Hoehe unter einem Spielzeug dieser Dicke: Boden, Podest oder Moebel.
func height_at(at: Vector2, girth := 0.0) -> float:
	var height := 0.0
	for block in blocks:
		if block.top > height and block.apart(at) <= (0.0 if block.is_floor else girth):
			height = block.top
	return height


## Was in dieser Hoehe im Weg ist; null = nichts.
func obstacle(at: Vector2, girth: float, bottom: float) -> Block:
	for block in blocks:
		if block.top > bottom + STEP and block.apart(at) < girth * (0.5 if block.is_floor else 1.0):
			return block
	return null


## Darf es hier liegen bleiben? Am Boden oder auf einem Podest, nicht auf Moebeln und nicht auf einer Kante.
func is_free(at: Vector2, girth: float) -> bool:
	if keep_inside(at) != at:
		return false
	for block in blocks:
		var apart := block.apart(at)
		if not block.is_floor:
			if apart < girth:
				return false
		elif apart > 0.0 and apart < girth or apart == 0.0 and _inset(block, at) < girth:
			return false
	return true


func _inset(block: Block, at: Vector2) -> float:
	var left := block.half - (at - block.center).rotated(block.yaw).abs()
	return minf(left.x, left.y)


func nearest_free(at: Vector2, girth: float) -> Vector2:
	at = keep_inside(at)
	if is_free(at, girth):
		return at
	for ring in range(1, 60):
		var count := maxi(8, ring * 5)
		for i in count:
			var there := at + Vector2.from_angle(TAU * i / count) * ring * 0.1
			if is_free(there, girth):
				return there
	return Vector2.ZERO


## Das offene Gehege an dieser Stelle, sonst null.
func enclosure_at(at: Vector2) -> Enclosure:
	for block in blocks:
		if block.is_floor and block.apart(at) <= 0.0:
			return block.home
	return null


## Worauf ein Strahl zeigt, als Ort am Boden. Zeigt er auf die Vorderseite eines Moebels, liegt der Ort davor; zeigt er
## obendrauf und die Hand kommt darueber, liegt er auf dem Moebel.
func aim(from: Vector3, direction: Vector3, girth: float) -> Vector2:
	# Ueber den Horizont hinaus gibt es keinen Boden mehr
	direction.y = minf(direction.y, -0.06)
	var nearest := -from.y / direction.y
	var at := Vector2(from.x, from.z) + Vector2(direction.x, direction.z) * nearest
	for block in blocks:
		var origin := (Vector2(from.x, from.z) - block.center).rotated(block.yaw)
		var way := Vector2(direction.x, direction.z).rotated(block.yaw)
		var box := AABB(Vector3(-block.half.x, 0.0, -block.half.y), Vector3(block.half.x * 2.0, block.top, block.half.y * 2.0))
		var hit: Variant = box.intersects_ray(Vector3(origin.x, from.y, origin.y), Vector3(way.x, direction.y, way.y))
		if hit == null:
			continue
		var point: Vector3 = hit
		var far := (point.y - from.y) / direction.y
		if far <= 0.0 or far >= nearest:
			continue
		nearest = far
		at = Vector2(from.x, from.z) + Vector2(direction.x, direction.z) * far
		if not block.is_floor and (point.y < block.top - 0.01 or block.top > LIFT_OVER):
			at = block.push_out(at, girth + 0.01)
	return keep_inside(at)


## Der naechste Schritt zum Ziel, wenn etwas Hohes den geraden Weg versperrt.
func way_around(from: Vector2, to: Vector2) -> Vector2:
	var path := _around.find_path(from, to)
	return path[0] if not path.is_empty() else to
