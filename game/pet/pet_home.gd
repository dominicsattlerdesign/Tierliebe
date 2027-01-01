class_name PetHome
extends Node3D
## Ein Tier mit allem, was zu ihm gehoert: Beduerfnisse, Freundschaft, Verhalten, Einrichtung, Futterstelle, Pflege.
## Kamera, Hand, Einrichten, Toene und Oberflaeche gibt es nur einmal; sie wenden sich dem Zuhause zu, das man
## gerade besucht. Alle Orte gelten in den Koordinaten dieses Knotens, deshalb darf er verschoben und verkleinert sein.

signal furniture_changed

@export var animal: AnimalData
@export var needs: PetNeeds
@export var bond: Bond
@export var rewards: Rewards
@export var pet: Pet
@export var world: PetWorld
@export var brain: PetBrain
@export var furnishing: Furnishing
@export var feeding: FeedingPlace
## Wurfspielzeug; im Gehege steht das Spielzeug fest und das hier bleibt leer.
@export var toys: ToyBox
@export var care: Care
@export var effects: RoomEffects
## Begehbare Flaeche (Breite, Tiefe).
@export var size := Vector2(15.0, 11.0)

var map: RoomMap
## Fuehrt es in den Garten und zurueck; null = es bleibt immer drinnen.
var outing: Outing
## Schaut das Kind gerade nach ihm? Setzt der Raum.
var is_visited := false
## Wer hier wohnt: ID, Tierart und Name.
var profile: PetBook.Entry:
	set(value):
		profile = value
		pet.profile = value
var id: StringName:
	get: return profile.id
var pet_name: String:
	get: return profile.name
var portrait: Texture2D:
	get: return animal.portrait_of(profile)


## Vor dem Einhaengen in den Baum: Tierart, Inventar und Shop kommen von aussen.
func prepare(new_animal: AnimalData, state: GameState, entry: PetBook.Entry = null) -> void:
	animal = new_animal
	profile = entry if entry != null else state.book.first_of(animal.id, animal.nickname)
	if animal.habits != null:
		var habits := animal.habits.instantiate()
		for habit: PetActivity in habits.get_children():
			habits.remove_child(habit)
			habit.owner = null
			brain.add_activity(habit)
		habits.free()
	pet.animal = animal
	for part: Node in [pet, rewards, care, feeding]:
		part.set(&"inventory", state.inventory)
	care.shop = state.shop


## Verbindet die Teile miteinander.
func connect_parts(camera: Camera3D) -> void:
	map = _make_map()
	needs.absence_pace = animal.absence_pace
	furnishing.room_size = size
	world.map = map
	world.home = self
	world.feeding = feeding
	world.toys = toys
	world.furnishing = furnishing
	feeding.has_room = func(at: Vector2, yaw: float) -> bool: return furnishing.has_room_for_user(at, yaw, furnishing.find_role(&"feeding"))
	world.camera = camera
	if toys != null:
		toys.map = map
	pet.walker.room = map
	pet.walker.ground = world.ground_height
	furnishing.changed.connect(_on_furniture_changed)
	var visit := brain.get_node_or_null(^"VisitPlayer")
	if visit != null and visit.bond == null:
		visit.bond = bond
	care.sparkled.connect(effects.sparkle)
	# Vom Futter und frischen Wasser im Aquarium haben alle etwas
	care.poured.connect(func(what: StringName) -> void:
		for mate in inmates():
			mate.rewards.child_did(what))
	care.stroked.connect(func(_tool: ItemData) -> void: rewards.child_did(&"stroke"))


## Wem das Zuhause gehoert, in dem es lebt; nur ein Mitbewohner nennt hier einen anderen.
func host() -> PetHome:
	return self


## Alle, die dasselbe Zuhause teilen, es selbst eingeschlossen.
func inmates() -> Array[PetHome]:
	return [self]


func _make_map() -> RoomMap:
	return RoomMap.new(size, animal.walk_radius)


## Wie die Kamera dieses Zuhause zeigt.
func view() -> CameraView:
	return animal.habitat.view


## Worauf Buerste, Shampoo und Co. wirken: das Fell des Tiers. Wie Pet.touch().
func care_target(_tool: ItemData, from: Vector3, direction: Vector3) -> Dictionary:
	return pet.touch(from, direction)


## Beim Pflegen faehrt die Kamera ans Tier heran.
func comes_close_for_care() -> bool:
	return true


## Mit leerer Hand auf etwas getippt, das nur dieses Zuhause kennt; false = nichts davon.
func tapped(_from: Vector3, _direction: Vector3) -> bool:
	return false


func _on_furniture_changed() -> void:
	map.set_obstacles(furnishing.obstacles(), furnishing.gates())
	_arrange()
	# Ein laufender Weg koennte jetzt durch ein Moebel fuehren
	if brain.current != null and pet.walker.is_busy() and not is_outside():
		brain.interrupt()
	furniture_changed.emit()


## Der Futterplatz des Wohnzimmers ist ein Moebel, auf dem die Naepfe stehen.
func _arrange() -> void:
	var place := furnishing.find_role(&"feeding")
	if place != null:
		feeding.position = Vector3(place.spot.x, 0.0, place.spot.y)
		feeding.rotation.y = place.yaw


## Wo das Tier einem anderen am naechsten kommt, in den Koordinaten dieses Zuhauses. Jedes bleibt in seinem Zuhause;
## der Punkt darf deshalb auch ausserhalb liegen (PetWalker.go_near haelt es drinnen).
func meeting_point(other: PetHome) -> Vector3:
	if is_outside() and other.is_outside():
		# Auf der Wiese: neben das andere, nicht hinein
		var there := to_local(other.pet.model.global_position)
		var gap := pet.model.position - there
		gap.y = 0.0
		return there + gap.normalized() * (animal.eat_reach + 0.7)
	if other.host() == host():
		# Im selben Becken oder Kaefig: in die Mitte zwischen beiden, jeder auf seiner Seite
		var there := to_local(other.pet.model.global_position)
		var way := pet.model.position - there
		way.y = 0.0
		way = way.normalized() if way.length() > 0.05 else Vector3.RIGHT * (1.0 if String(id) < String(other.id) else -1.0)
		return (pet.model.position + there) / 2.0 + way * (animal.eat_reach + other.animal.eat_reach) * 0.75
	if is_enclosure():
		# Wer frei herumlaeuft, kommt vors Gehege: dorthin schauen, wo er stehen wird
		return to_local(other.pet.model.global_position if other.is_enclosure() else other.to_global(other.meeting_point(self)))
	var enclosure := other.host() as Enclosure
	if enclosure != null and enclosure.stands_in == furnishing and enclosure.piece_in_room() != null and not enclosure.is_away():
		# Vor das Gehege, nicht hinein
		var spot: Vector2 = world.beside(enclosure.piece_in_room(), 0.95).spot
		return Vector3(spot.x, 0.0, spot.y)
	return to_local(other.pet.model.global_position)


## Ist es gerade im Garten?
func is_outside() -> bool:
	return outing != null and outing.is_outside


## Worum die Kamera kreist, solange man hier zu Besuch ist.
func anchor() -> Node3D:
	return self


## Ist das Tier gerade ausserhalb seines Geheges unterwegs?
func is_away() -> bool:
	return false


## Die Einrichtung, zwischen der es gerade ist.
func surroundings() -> Furnishing:
	return outing.garden.furnishing if is_outside() else furnishing


## Im Wohnzimmer zu Hause oder in einem eigenen Gehege?
func is_enclosure() -> bool:
	return animal.habitat.scene_path != "" and not animal.habitat.lives_outside


## Ist furnishing seine eigene Einrichtung oder die eines anderen?
func has_own_furnishing() -> bool:
	return host() == self


func to_save() -> Dictionary:
	var out := {"needs": needs.to_save(), "bond": bond.points, "furniture": furnishing.to_save(), "feeding": feeding.to_save()}
	var tricks := brain.get_node_or_null(^"Tricks") as PracticeTricks
	if tricks != null:
		out["tricks"] = tricks.to_save()
	return out


func from_save(saved: Dictionary) -> void:
	for part: Array in [["needs", needs], ["furniture", furnishing], ["feeding", feeding]]:
		if saved.get(part[0]) is Dictionary:
			part[1].from_save(saved[part[0]])
	bond.points = maxf(float(saved.get("bond", 0.0)), 0.0)
	var tricks := brain.get_node_or_null(^"Tricks") as PracticeTricks
	if tricks != null and saved.get("tricks") is Dictionary:
		tricks.from_save(saved.tricks)
	feeding.rebuild()
