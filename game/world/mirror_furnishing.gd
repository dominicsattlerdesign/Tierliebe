class_name MirrorFurnishing
extends Furnishing
## Die Einrichtung des Gartens in den Metern eines Tiers: verschoben und, fuer kleine Tiere, vergroessert. So benutzen
## alle Verhalten draussen dieselben Moebel wie drinnen, ohne vom Garten zu wissen. Zu sehen ist hier nichts;
## Placed.original ist das echte Stueck.

var source: Furnishing
var zoom := 1.0
## Lebensraum dessen, der diese Sachen benutzt (HabitatData.id).
var user: StringName = &""
## Liegt dort schon ein anderes Tier, oder ist eins dorthin unterwegs? Setzt Outing.
var is_taken: Callable = func(_bed: Placed) -> bool: return false

static var _scaled: Dictionary[String, FurnitureData] = {}


func _init(from: Furnishing, new_zoom: float, new_user: StringName = &"") -> void:
	name = "GardenMirror"
	source = from
	zoom = new_zoom
	user = new_user


## at = Mitte des Originals in der Welt.
func read(at: Vector3) -> void:
	var before := placed.duplicate()
	placed.clear()
	var middle := Vector2(at.x, at.z) / zoom
	var area: Rect2 = source.areas.get(user, Rect2(-source.room_size / 2.0, source.room_size))
	room_size = area.size / zoom
	center = middle + area.get_center() / zoom
	for real in source.placed:
		# Jeder kennt nur, was auf seiner Seite des Zauns steht
		if source.area_of(real.data) != area:
			continue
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
		piece.spot = real.spot / zoom + middle
		piece.yaw = real.yaw
		piece.node.transform = Transform3D(real.node.basis.orthonormalized(), (real.node.position + at) / zoom)
		placed.append(piece)
	for piece: Placed in before:
		piece.node.queue_free()
	reserved = source.reserved.filter(func(taken: Array) -> bool: return area.has_point(taken[0])) \
			.map(func(taken: Array) -> Array: return [taken[0] / zoom + middle, taken[1] / zoom, taken[2], taken[3] / zoom])
	changed.emit()


## Bett und Naepfe, die fuer ein bestimmtes Tier gemacht sind, laesst jedes andere stehen; wer eigene hat, nimmt die.
func with_role(role: StringName) -> Array[Placed]:
	var found := super(role)
	if not role in [&"bed", &"food_bowl", &"water"]:
		return found
	if role == &"bed":
		found = found.filter(func(bed: Placed) -> bool: return not is_taken.call(bed))
	var own := found.filter(func(piece: Placed) -> bool: return piece.data.made_for == user and user != &"")
	return own if not own.is_empty() else found.filter(func(piece: Placed) -> bool: return piece.data.made_for == &"")


func find_role(role: StringName) -> Placed:
	var found := with_role(role)
	return found[0] if not found.is_empty() else null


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
