class_name Pet
extends Node3D
## Das Tier im Raum: erzeugt die Tierszene aus AnimalData und buendelt alles, was das Spiel damit tut.
## Die Tierszene selbst bleibt unveraendert; Halsband, zerzaustes Fell und Schaum kommen nur von aussen dazu.

## Wie oft geprueft wird, ob man es sieht (Sekunden), und wie weit ausserhalb des Bildes es noch zaehlt (Meter).
const LOOK_EVERY := 0.2
const VIEW_MARGIN := 1.6

@export var animal: AnimalData
@export var needs: PetNeeds
@export var inventory: Inventory

## Eintrag im PetBook; setzt PetHome.
var profile: PetBook.Entry
var model: Node3D
var life: IdleLife
var moods: MoodLayer
var skeleton: Skeleton3D
var walker: PetWalker

var _fur: FurShells
var _collar: BoneAttachment3D
var _zone_bones: Dictionary[StringName, int] = {}
var _messy := -1.0
var _reaction_until := 0.0
var _mood_now: StringName = &""
var _clock := 0.0
var _look_in := randf() * LOOK_EVERY
## Stimmung, die aus dem Verhalten kommt (etwa beim Betteln); geht vor der aus den Beduerfnissen.
var behaviour_mood: StringName = &""


func _ready() -> void:
	model = animal.scene.instantiate()
	add_child(model)
	life = model.get_node(animal.life_path)
	moods = model.get_node(animal.moods_path)
	skeleton = model.get_node(animal.skeleton_path)
	if not animal.fur_path.is_empty():
		_fur = model.get_node(animal.fur_path)
	show_colors()
	# Gaehnen soll etwas bedeuten; das Spiel entscheidet, wann
	life.random_gestures = [&"lick"] as Array[StringName]
	for bone in animal.touch_zones:
		_zone_bones[bone] = skeleton.find_bone(bone)
	walker = PetSwimmer.new() if animal.swims else PetFlyer.new() if animal.flies else PetClimber.new() if animal.climbs else PetSlither.new() if animal.slithers else PetWalker.new()
	walker.animal = animal
	walker.name = "Walker"
	walker.life = life
	walker.body = model
	add_child(walker)
	inventory.equipped_changed.connect(func(slot: StringName, item: ItemData) -> void:
		if slot == &"collar":
			wear_collar(item))
	needs.changed.connect(func(need: StringName, _value: float) -> void:
		if need == &"cleanliness":
			_show_cleanliness())
	_show_cleanliness()


## Legt an, was im PetBook an Farben und Mustern steht.
func show_colors() -> void:
	if animal.has_choice() and profile != null:
		(model.get_node(animal.coat_path) as PetLook).wear(animal.looks_of(profile.look))


func place(at: Vector2, yaw: float) -> void:
	model.position = Vector3(at.x, walker.resting_height(at), at.y)
	model.rotation = Vector3(0.0, yaw, 0.0)
	walker.was_placed()


func spot() -> Vector2:
	return Vector2(model.position.x, model.position.z)


func head_position() -> Vector3:
	return _in_home(_bone(&"head"))


## Ort eines Knochens in den Koordinaten des Zuhauses.
func _in_home(bone: int) -> Vector3:
	return to_local(skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin)


## Wo das Maul ist.
func mouth_position() -> Vector3:
	return _in_home(_bone(&"lip_lower"))


## Trifft ein Strahl (in den Koordinaten des Zuhauses) das Tier? Liefert {position, normal, zone, distance} oder {}.
func touch(from: Vector3, direction: Vector3) -> Dictionary:
	var best := {}
	for zone in _zone_bones:
		var center := walker.zone_position(zone)
		if not center.is_finite():
			center = _in_home(_zone_bones[zone])
		var radius := animal.touch_zones[zone]
		var along := (center - from).dot(direction)
		var miss := (from + direction * along - center).length()
		if along > 0.0 and miss < radius:
			var distance := along - sqrt(radius * radius - miss * miss)
			if best.is_empty() or distance < best.distance:
				var at := from + direction * distance
				best = {"position": at, "normal": (at - center).normalized(), "zone": zone, "distance": distance}
	return best


## Kurze Stimmung als Antwort auf etwas, danach gilt wieder die aus den Beduerfnissen.
func react(mood: StringName, seconds := 3.0) -> void:
	_reaction_until = _clock + seconds
	_mood_now = mood
	moods.show_mood(mood)


func wear_collar(item: ItemData) -> void:
	if animal.collar_bone == &"":
		return
	if _collar == null:
		_collar = BoneAttachment3D.new()
		_collar.name = "Collar"
		_collar.bone_name = animal.collar_bone
		skeleton.add_child(_collar)
	for child in _collar.get_children():
		child.queue_free()
	if item != null:
		var worn := PropLook.create(item.model)
		worn.transform = animal.collar_offset
		_collar.add_child(worn)


func _process(delta: float) -> void:
	_clock += delta
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK_EVERY
		_rest_unseen()
	if _clock >= _reaction_until:
		var wanted := behaviour_mood if behaviour_mood else _mood_from_needs()
		if wanted != _mood_now:
			_mood_now = wanted
			moods.show_mood(wanted)
	var tired := needs.is_low(&"energy")
	var dull := needs.is_low(&"water")
	walker.may_run = not tired and not dull and needs.value(&"joy") > 25.0
	walker.pace = 0.8 if tired or dull else 1.0


## Mimik, Blicke und Nachschwingen kosten viel Rechenzeit. Ist das Tier nicht im Bild, ruhen sie; laufen und
## schlafen tut es weiter.
func _rest_unseen() -> void:
	var seen := is_in_view()
	for layer: Node in skeleton.get_children():
		if layer is SkeletonModifier3D and layer.active != seen:
			layer.active = seen


## Kann man es gerade sehen? Etwas Rand gehoert dazu, damit beim Schwenken alles schon in Bewegung ist.
func is_in_view() -> bool:
	if not is_visible_in_tree():
		return false
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	var at := model.global_position
	return camera.get_frustum().all(func(side: Plane) -> bool: return side.distance_to(at) < VIEW_MARGIN)


func _mood_from_needs() -> StringName:
	if needs.is_low(&"energy"):
		return &"tired"
	for need: StringName in [&"hunger", &"thirst", &"joy", &"affection", &"water", &"warmth"]:
		if needs.is_low(need):
			return &"sad"
	if needs.value(&"joy") > 80.0 and (needs.data(&"affection") == null or needs.value(&"affection") > 65.0):
		return &"happy"
	return &""


func _bone(bone: StringName) -> int:
	return skeleton.find_bone(bone)


## Je schmutziger, desto zerzauster. In Stufen, weil jede Aenderung das Fell neu einstellt.
func _show_cleanliness() -> void:
	if _fur == null:
		return
	var messy := snappedf(1.0 - smoothstep(15.0, 65.0, needs.value(&"cleanliness")), 0.125)
	if messy != _messy:
		_messy = messy
		_fur.comb_strength = lerpf(animal.comb_clean, animal.comb_messy, messy)
