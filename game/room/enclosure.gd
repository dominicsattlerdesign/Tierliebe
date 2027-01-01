class_name Enclosure
extends PetHome
## Ein Gehege, das als Moebel im Wohnzimmer steht, etwa der Hamsterkaefig. Innen gelten eigene Meter, in denen das
## Tier so gross ist wie seine Modelldatei; scale_in_room verkleinert alles zusammen.

## Eine andere Groesse steht da: Die Kamera muss neu Mass nehmen.
signal view_changed
## Ein Mitbewohner wurde angetippt, den man gerade nicht besucht.
signal fellow_tapped(home: PetHome)

@export var scale_in_room := 0.24
## Steht es gerade im Weg, waehrend man ein anderes Gehege besucht? Dann ist sein Inhalt nicht zu sehen (SeeThrough).
var steps_aside := false
## Hoehe des Kaefigbodens ueber dem Zimmerboden.
@export var floor_height := 0.56

## Oben offen: Spielzeug laesst sich hineinfuehren und hineinlegen (ToyGround).
@export var open_above := false
## Hoehe des Zauns drumherum; 0 = nur ein Podest.
@export var rim := 0.0

## So breit ist das Zuhause, fuer das HabitatData.view gemacht ist.
@export var view_for := 1.0

## Die benutzte Groesse; null, wenn es nur eine gibt (Hamsterkaefig).
var housing: HousingData
## Einrichtung des Wohnzimmers, in der das Gehege als Moebel steht.
var stands_in: Furnishing
## Die Eckpfosten; SeeThrough blendet sie aus, wenn einer das Tier verdeckt.
var posts: Array[Furnishing.Placed] = []
## Gitterseiten (Voliere); wer davor steht, schaut hindurch: SeeThrough blendet die Seiten zur Kamera hin aus.
var screens: Array[Furnishing.Placed] = []

## Das Tier ist draussen unterwegs (Outing). Dann liegt dieser Knoten ueber der ganzen Welt, nur in seinen Metern, und
## die Einrichtung wird gegengerechnet, damit sie stehen bleibt; so wie beim Freiflug der Voliere.
var roams := false

## Bei wem dieses Tier wohnt; null = im eigenen Gehege. Moebel, Futter, Einstreu und Groesse gehoeren dann dem anderen.
var shares: Enclosure

## Wer bei diesem Tier mit eingezogen ist.
var _fellows: Array[Enclosure] = []
var _bedding: BeddingData
var _floor: Node3D
var _floor_materials: Array[StandardMaterial3D] = []


# --- Zu zweit --------------------------------------------------------------------------------------------------------

func host() -> PetHome:
	return shares if shares != null else self


func inmates() -> Array[PetHome]:
	if shares != null:
		return shares.inmates()
	var all: Array[PetHome] = [self]
	all.append_array(_fellows)
	return all


## Hat hier noch jemand dieser Art Platz?
func has_place() -> bool:
	return shares == null and inmates().size() < animal.habitat.places


## Vor prepare(): Dieses Tier zieht bei einem anderen ein und benutzt dessen Sachen.
func move_in_with(other: Enclosure) -> void:
	shares = other
	for own: Node in [feeding, furnishing]:
		remove_child(own)
		own.free()
	furnishing = other.furnishing
	feeding = other.feeding


## Nach connect_parts(): Ab jetzt gehoert es dazu.
func settle() -> void:
	shares._fellows.append(self)
	needs.changed.connect(func(need: StringName, _value: float) -> void:
		if need == &"cleanliness":
			shares._show_dirt())
	_on_furniture_changed()


## Stellt etwas Mitgebrachtes so auf, dass danach noch alles erreichbar ist; false = dafuer ist es zu eng.
func make_room_for(gift: FurnitureData) -> bool:
	var reach := animal.eat_reach
	# Was nicht erreichbar ist; manches war es vielleicht schon vorher nicht
	var blocked := func() -> Array[StringName]:
		var out: Array[StringName] = []
		for piece in furnishing.placed:
			if piece.data.role == &"toy" and not map.is_free(world.beside(piece, reach).spot) \
					or piece.data.role in [&"bed", &"heat", &"wheel", &"hay", &"tunnel", &"water"] and not furnishing.can_use(piece):
				out.append(piece.data.id)
		for place: Dictionary in [feeding.food_spot(reach), feeding.water_spot(reach)]:
			if not map.keep_inside(place.spot).is_equal_approx(place.spot):
				out.append(&"bowl")
		if pet.walker is PetSlither and (pet.walker as PetSlither).branches().is_empty():
			out.append(&"branch")
		return out
	var before: int = blocked.call().size()
	var half := size / 2.0
	for turn: float in [0.0, PI / 2, -PI / 2, PI]:
		for way: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1), Vector2(0, 1), Vector2.ZERO]:
			var spot := furnishing.find_space(gift, way * half, turn)
			if is_nan(spot.x):
				continue
			var piece := furnishing.place(gift, spot, turn, false)
			if piece == null:
				continue
			if blocked.call().size() <= before:
				return true
			furnishing.remove(piece)
	return false


## Zu zweit laufen sie nicht durcheinander hindurch: Wer unterwegs ist, geht um den anderen herum.
func _keep_apart(delta: float) -> void:
	var all := inmates()
	for one in all:
		var walker := one.pet.walker
		if not one.pet.is_node_ready() or not _gives_way(one):
			continue
		for other in all:
			if other == one or other.is_away() != one.is_away() or other.pet.walker is PetFlyer and other.pet.walker.is_airborne():
				continue
			var here := one.pet.spot()
			var there := _nearest_part(other, here)
			var room := (one.animal.walk_radius + other.animal.walk_radius) * 0.95
			var gap := here.distance_to(there)
			if gap >= room or absf(one.pet.model.position.y - other.pet.model.position.y) > 0.5:
				continue
			if walker.goal().distance_to(there) < room and not walker.goal().distance_to(there) > gap:
				# Dort, wo es hinwollte, ist jetzt jemand
				walker.stop()
				continue
			var away := (here - there).normalized() if gap > 0.02 else Vector2.RIGHT
			var onward := (walker.goal() - here).normalized()
			var side := away.orthogonal()
			if side.dot(onward) < 0.0:
				side = -side
			var push := away * (room - gap) * minf(delta * 9.0, 0.5)
			for to: Vector2 in [here + push + side * delta * 0.7, here + push, here + side * delta * 0.7]:
				if walker.room.is_free(to) or not walker.room.is_free(here):
					one.pet.model.position.x = to.x
					one.pet.model.position.z = to.y
					break


## Nur wer frei am Boden laeuft, weicht aus.
func _gives_way(one: PetHome) -> bool:
	var walker := one.pet.walker
	return walker.is_busy() and not walker.treadmill and not walker._straight and not walker.is_perched() and one.pet.life.is_moving() \
			and not (walker is PetFlyer and (walker.is_airborne() or walker.seat != null))


## Von einer langen Schlange zaehlt die Stelle, die am naechsten ist.
func _nearest_part(other: PetHome, from: Vector2) -> Vector2:
	var best := other.pet.spot()
	if other.pet.walker is PetSlither:
		for part: Vector3 in (other.pet.walker as PetSlither).snake.spots():
			if Vector2(part.x, part.z).distance_to(from) < best.distance_to(from):
				best = Vector2(part.x, part.z)
	return best


## Ein Tipp auf den Mitbewohner heisst: zu ihm. false = er war nicht gemeint.
func _tapped_fellow(from: Vector3, direction: Vector3) -> bool:
	var own := pet.touch(from, direction)
	for other in inmates():
		if other == self:
			continue
		var theirs := other.global_transform.affine_inverse() * global_transform
		var hit := other.pet.touch(theirs * from, (theirs.basis * direction).normalized())
		if not hit.is_empty() and (own.is_empty() or hit.distance < own.distance):
			(host() as Enclosure).fellow_tapped.emit(other)
			return true
	return false


func tapped(from: Vector3, direction: Vector3) -> bool:
	return _tapped_fellow(from, direction)


func to_save() -> Dictionary:
	var saved := super()
	if shares != null:
		saved.erase("furniture")
		saved.erase("feeding")
	return saved


# --- Einrichten ------------------------------------------------------------------------------------------------------

## Stellt beim Einzug die Grundausstattung auf.
func furnish() -> void:
	for entry: Array in animal.habitat.start_layout:
		furnishing.place(Catalog.find(StringName(str(entry[0]))) as FurnitureData, Vector2(entry[1], entry[2]), deg_to_rad(entry[3]), false)


func connect_parts(camera: Camera3D) -> void:
	housing = piece_in_room().data as HousingData if piece_in_room() != null else null
	if housing != null:
		_measure()
	super(camera)
	if feeding is CageFeeding:
		(feeding as CageFeeding).map = map
	if pet.walker is PetClimber:
		(pet.walker as PetClimber).pieces = func() -> Array[Furnishing.Placed]: return furnishing.placed
	if pet.walker is PetSlither:
		# Auf einem Ast liegt immer nur eine
		(pet.walker as PetSlither).pieces = func() -> Array[Furnishing.Placed]:
			if world.fellows().any(func(other: PetHome) -> bool: return other.brain.is_doing(^"Climb")):
				return furnishing.placed.filter(func(piece: Furnishing.Placed) -> bool: return pet.walker.is_using(piece) or piece.data.perches.is_empty())
			return furnishing.placed.filter(func(piece: Furnishing.Placed) -> bool: return pet.walker.is_using(piece) or not world.is_taken(piece))
		(pet.walker as PetSlither).snake.limits = Rect2(-size / 2.0, size)
	# Das Tier ist kleiner im Bild, als seine eigenen Meter vermuten lassen
	var quality := pet.model.get_node_or_null(^"FurQuality") as FurQuality
	if quality != null:
		quality.full_detail_distance *= scale_in_room
	needs.changed.connect(func(need: StringName, _value: float) -> void:
		if need == &"cleanliness":
			_show_dirt())
	_follow_piece()
	_find_posts()
	if housing != null:
		_use_size()


## Etwas mit festem Platz wird benutzt, etwa Einstreu.
func use(item: ItemData) -> void:
	if shares != null:
		return
	if item is HousingData:
		# Ein Becken mit festem Platz (Kampffisch) wird nicht gegen andere getauscht
		if housing == null or housing.slot == item.slot:
			use_housing(item)
	elif item is BeddingData:
		use_bedding(item)


func use_bedding(item: BeddingData) -> void:
	if item == null or item == _bedding:
		return
	_bedding = item
	if _floor != null:
		_floor.queue_free()
	_floor = PropLook.create(item.floor_model)
	add_child(_floor)
	_floor_materials.clear()
	for mesh in PropLook.meshes(_floor):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var own := mesh.get_surface_override_material(i).duplicate() as StandardMaterial3D
			mesh.set_surface_override_material(i, own)
			_floor_materials.append(own)
	_show_dirt()


func bedding() -> BeddingData:
	return _bedding


func _process(delta: float) -> void:
	_follow_piece()
	if not _fellows.is_empty():
		_keep_apart(delta)


## Das Moebel, in dem dieses Gehege steckt.
func piece_in_room() -> Furnishing.Placed:
	return animal.habitat.find_piece(stands_in, host().id) if stands_in != null else null


func _follow_piece() -> void:
	if piece_in_room() == null:
		return
	transform = Transform3D(Basis.from_scale(Vector3.ONE * scale_in_room), Vector3.ZERO) if roams else corner_frame()
	if shares != null:
		return
	var back := transform.affine_inverse() * corner_frame() if roams else Transform3D.IDENTITY
	for part: Node3D in [furnishing, _floor]:
		if part != null:
			part.transform = back


## Lage der Ecke im Wohnzimmer.
func corner_frame() -> Transform3D:
	return piece_in_room().node.transform * Transform3D(Basis.from_scale(Vector3.ONE * scale_in_room), Vector3.UP * floor_height)


## Wechselt die Koordinaten, ohne dass sich das Tier sichtbar bewegt.
func set_roaming(new_roams: bool) -> void:
	var pose := pet.model.global_transform
	roams = new_roams
	_follow_piece()
	pet.model.global_transform = pose
	pet.model.transform = Transform3D(Basis(Vector3.UP, pet.model.rotation.y), pet.model.position)


func is_away() -> bool:
	return roams


func anchor() -> Node3D:
	return piece_in_room().node if roams else self


# --- Groessen --------------------------------------------------------------------------------------------------------

## Innenmasse aus der benutzten Groesse, bevor die Teile verbunden werden.
func _measure() -> void:
	size = Vector2(housing.inside.x, housing.inside.z) / scale_in_room
	floor_height = housing.glass_at


## Alles auf die benutzte Groesse einstellen.
func _use_size() -> void:
	furnishing.room_size = size


## Passt diese Groesse ins Zimmer, wenn die jetzige dafuer weicht?
func has_space_for(new_housing: HousingData) -> bool:
	return not is_nan(_space_for(new_housing)[0].x)


func _space_for(new_housing: HousingData) -> Array:
	var old := piece_in_room()
	for yaw: float in [old.yaw, old.yaw + PI / 2]:
		var spot := stands_in.find_space(new_housing, old.spot, yaw, old)
		if not is_nan(spot.x):
			return [spot, yaw]
	return [Vector2(NAN, NAN), 0.0]


func use_housing(new_housing: HousingData) -> void:
	if new_housing == housing:
		return
	var space := _space_for(new_housing)
	if is_nan(space[0].x):
		care.said.emit(animal.habitat.word(&"no_space"))
		care.inventory.equip(housing)
		return
	stands_in.swap(piece_in_room(), new_housing, space[0], space[1])
	housing = new_housing
	_measure()
	map = _make_map()
	world.map = map
	if feeding is CageFeeding:
		(feeding as CageFeeding).map = map
	pet.walker.room = map
	_follow_piece()
	_find_posts()
	_use_size()
	_squeeze_in()
	for fellow in _fellows:
		fellow.fit()
	furnishing.changed.emit()
	for one: Enclosure in inmates().filter(func(other: PetHome) -> bool: return other is Enclosure):
		one.pet.place(one.pet.spot(), one.pet.model.rotation.y)
		one.brain.interrupt()
		one.view_changed.emit()


## Das gemeinsame Zuhause ist jetzt ein anderes.
func fit() -> void:
	housing = shares.housing
	_measure()
	map = _make_map()
	world.map = map
	pet.walker.room = map
	_follow_piece()
	_find_posts()
	_use_size()


## Nach dem Umzug in etwas Kleineres: Was nicht mehr passt, kommt zurueck ins Lager.
func _squeeze_in() -> void:
	var before := furnishing.placed.duplicate()
	before.sort_custom(func(a: Furnishing.Placed, b: Furnishing.Placed) -> bool:
		return a.data.footprint.length() + 9.0 * float(a.data.is_essential()) > b.data.footprint.length() + 9.0 * float(b.data.is_essential()))
	furnishing.placed.clear()
	for piece: Furnishing.Placed in before:
		var spot := furnishing.clamp_to_room(piece.data, piece.spot, piece.yaw)
		if not furnishing.fits(piece.data, spot, piece.yaw):
			spot = furnishing.find_space(piece.data, spot, piece.yaw)
		if is_nan(spot.x):
			piece.node.queue_free()
			continue
		furnishing.placed.append(piece)
		furnishing._put(piece, spot, piece.yaw)


func view() -> CameraView:
	var base := animal.habitat.view
	if housing == null:
		return base
	var k := pow(housing.inside.x / view_for, 0.85)
	var fitted := base.duplicate() as CameraView
	for length: StringName in [&"distance", &"max_distance", &"decorate_distance"]:
		fitted.set(length, base.get(length) * k)
	fitted.look_height = housing.inside.y * 0.42
	fitted.pan_limit = base.pan_limit * k
	return fitted


func _find_posts() -> void:
	if shares != null:
		posts = shares.posts
		screens = shares.screens
		return
	posts.clear()
	screens.clear()
	var piece := piece_in_room()
	if piece == null:
		return
	for mesh in PropLook.meshes(piece.node):
		var side := mesh.name.begins_with("side")
		if side or mesh.name.begins_with("post"):
			var post := Furnishing.Placed.new()
			post.node = mesh
			post.bounds = mesh.get_aabb()
			(screens if side else posts).append(post)


## Schaut die Kamera von aussen durch diese Gitterseite?
func looks_through(screen: Furnishing.Placed, eye: Vector3) -> bool:
	var local := screen.node.global_transform.affine_inverse() * eye
	var center := screen.bounds.get_center()
	if screen.node.name.begins_with("side_top"):
		return local.y > screen.bounds.position.y
	# Die Seite liegt duenn in einer Ebene; aussen ist dort, wohin ihre Mitte zeigt
	return local.x * signf(center.x) > absf(center.x) if screen.bounds.size.x < screen.bounds.size.z else local.z * signf(center.z) > absf(center.z)


func _on_furniture_changed() -> void:
	super()
	# Steht das Tier jetzt mitten in einem Moebel, rueckt es daneben
	if brain.current != null and not is_away() and not pet.walker.is_perched() and not map.is_free(pet.spot()) and map.door_of(pet.spot()) == Vector2.INF:
		pet.place(map.nearest_free(pet.spot()), pet.model.rotation.y)
		brain.interrupt()


func _arrange() -> void:
	feeding.rebuild()


## Alte Einstreu wird stumpf und dunkler.
func _show_dirt() -> void:
	# Zu zweit zaehlt, wer mehr Pflege braucht
	var clean := needs.value(&"cleanliness")
	for fellow in _fellows:
		clean = minf(clean, fellow.needs.value(&"cleanliness"))
	var dirt := 1.0 - smoothstep(10.0, 70.0, clean)
	for material in _floor_materials:
		material.albedo_color = PropLook.CALM.lerp(PropLook.CALM * Color(0.72, 0.62, 0.48), dirt)
