class_name MirrorFurnishing
extends Furnishing
## Die Einrichtung des Gartens in den Metern eines Tiers: verschoben und, fuer kleine Tiere, vergroessert. So benutzen
## alle Verhalten draussen dieselben Moebel wie drinnen, ohne vom Garten zu wissen. Zu sehen ist hier nichts;
## Placed.original ist das echte Stueck.

var source: Furnishing
var zoom := 1.0

static var _scaled: Dictionary[String, FurnitureData] = {}


func _init(from: Furnishing, new_zoom: float) -> void:
	name = "GardenMirror"
	source = from
	zoom = new_zoom


## at = Mitte des Originals in der Welt.
func read(at: Vector3) -> void:
	var before := placed.duplicate()
	placed.clear()
	room_size = source.room_size / zoom
	center = Vector2(at.x, at.z) / zoom
	for real in source.placed:
		var known := before.filter(func(piece: Placed) -> bool: return piece.original == real)
		var piece: Placed = known[0] if not known.is_empty() else null
		if piece == null:
			piece = Placed.new()
			piece.original = real
			piece.data = _data(real.data)
			piece.node = Node3D.new()
			add_child(piece.node)
			piece.bounds = AABB(real.bounds.position / zoom, real.bounds.size / zoom)
		before.erase(piece)
		piece.spot = real.spot / zoom + center
		piece.yaw = real.yaw
		piece.node.transform = Transform3D(real.node.basis.orthonormalized(), (real.node.position + at) / zoom)
		placed.append(piece)
	for piece: Placed in before:
		piece.node.queue_free()
	reserved = source.reserved.map(func(taken: Array) -> Array: return [taken[0] / zoom + center, taken[1] / zoom, taken[2], taken[3] / zoom])
	changed.emit()


func _data(real: FurnitureData) -> FurnitureData:
	if is_equal_approx(zoom, 1.0):
		return real
	var key := "%s|%s" % [real.id, zoom]
	if not _scaled.has(key):
		var data := real.duplicate() as FurnitureData
		data.footprint = real.footprint / zoom
		data.entrance = real.entrance / zoom
		data.passage = real.passage / zoom
		# Wie weit es davor steht, haengt am Tier, nicht am Moebel
		data.use_from = real.use_from
		data.surface_height = real.surface_height / zoom
		data.perches.assign(real.perches.map(func(perch: Vector3) -> Vector3: return perch / zoom))
		_scaled[key] = data
	return _scaled[key]
