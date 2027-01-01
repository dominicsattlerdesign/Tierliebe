class_name Care
extends Node
## Alles, was das Kind fuer das Tier tun kann. Die Hand im Raum und die Knoepfe rufen dieselben Funktionen auf.

## Kurzer Satz fuer das Kind.
signal said(text: String)
## Die Hand hat gerade ueber das Fell gestrichen.
signal stroked(tool: ItemData)
## food oder water kam in den Napf.
signal poured(what: StringName)
## Etwas Schoenes ist passiert; kind = heart, star, foam.
signal sparkled(kind: StringName, at: Vector3, count: int)

## Je Meter Streicheln.
const PET_EFFECTS: Dictionary[StringName, float] = {&"affection": 9.0, &"joy": 2.0}
## So weit reicht eine Portion Shampoo (Meter).
const METERS_PER_WASH := 2.5
## Schnelleres Wischen zaehlt nicht mehr (Meter je Sekunde).
const FASTEST_STROKE := 2.2

@export var pet: Pet
@export var brain: PetBrain
@export var world: PetWorld
@export var needs: PetNeeds
@export var inventory: Inventory
@export var shop: Shop

var pet_name: String:
	get:
		return pet.profile.name

var _since_heart := 0.0
var _wash_left := 0.0
var _praised := false


func _ready() -> void:
	shop.bought.connect(_on_bought)


func feed(item: ItemData) -> bool:
	if world.feeding is CageFeeding and world.feeding.food_bowl_item() == null:
		said.emit("Stell erst einen Napf auf.")
	elif world.feeding.has_food():
		said.emit(_word(&"still_food"))
	elif needs.value(&"hunger") > 92.0 and _hungry_fellow() == null:
		said.emit("%s ist pappsatt." % pet_name)
	elif inventory.take(item.id):
		world.feeding.fill_food(item)
		poured.emit(&"food")
		sparkled.emit(&"star", world.feeding.food_position() + Vector3.UP * 0.2, 4)
		if needs.value(&"hunger") > 92.0:
			_hungry_fellow().brain.request(^"Eat")
		else:
			brain.request(^"Eat")
		return true
	return false


## Ein Mitbewohner, der noch etwas frisst; null = niemand.
func _hungry_fellow() -> PetHome:
	for other in world.fellows():
		if other.needs.value(&"hunger") <= 85.0:
			return other
	return null


func give_water() -> void:
	if world.feeding is CageFeeding and world.feeding.water_bowl_item() == null:
		said.emit("Stell erst einen Wassernapf auf.")
		return
	world.feeding.fill_water()
	poured.emit(&"water")
	sparkled.emit(&"star", world.feeding.water_position() + Vector3.UP * 0.2, 3)
	if needs.value(&"thirst") > 92.0:
		said.emit("%s hat gerade keinen Durst." % pet_name)
	else:
		brain.request(^"Drink")


func play_with(item: ItemData, from: Vector3, speed := Vector3.ZERO) -> void:
	world.toys.throw(item, from, speed)
	if needs.is_low(&"energy"):
		said.emit("%s ist zu müde zum Spielen." % pet_name)
		return
	brain.find(^"Play").ask()
	brain.request(^"Play")


## Schickt es ins Laufrad.
func run_wheel() -> void:
	_send(^"RunWheel", &"wheel", "Stell erst ein Laufrad auf.")


## Laesst es mit dem Spielzeug spielen, das im Gehege steht.
func use_toys() -> void:
	_send(^"UseToy", &"toy", "Stell erst ein Spielzeug auf.")


## Laesst es am Heu zupfen.
func offer_hay() -> void:
	_send(^"NibbleHay", &"hay", "Stell erst eine Heuraufe auf.")


## Schickt es an den Kratzbaum oder ans Kratzbrett.
func scratch() -> void:
	_ask_to(^"Scratch", "Stell erst etwas zum Kratzen auf.")


## Schickt es hinauf auf ein Moebel.
func climb() -> void:
	_ask_to(^"Climb", "Stell erst etwas zum Klettern auf.")


func _ask_to(activity: NodePath, missing: String) -> void:
	if not brain.find(activity).is_possible():
		said.emit(missing)
	elif needs.is_low(&"energy"):
		said.emit("%s ist zu müde dafür." % pet_name)
	else:
		brain.find(activity).ask()
		brain.request(activity)


## Dreht an der Waermelampe im Terrarium. Ist es danach angenehm, geht die Schlange gleich hin, wenn sie Waerme braucht.
func turn_heat(degrees: float) -> void:
	var home := world.home as Terrarium
	home.turn_heat(degrees)
	if home.is_too_cold() or home.is_too_hot():
		return
	home.rewards.child_did(&"warmth")
	var bask := brain.find(^"Bask")
	if needs.value(&"warmth") < 80.0 and bask.is_possible() and not is_asleep() and not brain.is_doing(^"Eat") and not brain.is_doing(^"Drink"):
		bask.ask()
		brain.request(^"Bask")


## Laesst es ein Kunststueck ueben oder zeigen.
func show_trick(trick: TrickData) -> void:
	var tricks := brain.find(^"Tricks") as PracticeTricks
	if is_asleep():
		said.emit("Psst, %s schläft gerade." % pet_name)
	elif needs.is_low(&"energy"):
		said.emit("%s ist zu müde dafür." % pet_name)
	elif not tricks.is_open(trick):
		said.emit("Das ist schwer. Übt erst die leichteren Tricks.")
	else:
		tricks.ask(trick)
		brain.request(^"Tricks")


## Schickt es durch den Parcours.
func run_course() -> void:
	_ask_to(^"Agility", "Stell erst etwas zum Springen auf.")


## Nimmt es an den Fuehrstrick.
func lead() -> void:
	var walk := brain.find(^"Lead") as Lead
	if walk.is_on():
		return
	if is_asleep():
		said.emit("Psst, %s schläft gerade." % pet_name)
	elif needs.is_low(&"energy"):
		said.emit("%s ist zu müde für einen Spaziergang." % pet_name)
	elif needs.is_low(&"hunger") or needs.is_low(&"thirst"):
		said.emit("%s möchte vorher etwas fressen und trinken." % pet_name)
	elif walk.hindrance() != "":
		said.emit(walk.hindrance())
	else:
		walk.ask()
		brain.request(^"Lead")


## Setzt es auf die Schaukel.
func ride_swing() -> void:
	_send(^"RideSwing", &"swing", "Häng erst eine Schaukel auf.")


## Ein Papagei plappert nach, was er gehoert hat.
func chat() -> void:
	if is_asleep():
		said.emit("Psst, %s schläft gerade." % pet_name)
	elif not brain.is_doing(^"Mimic"):
		brain.find(^"Mimic").ask()
		brain.request(^"Mimic")


func _send(activity: NodePath, role: StringName, missing: String) -> void:
	if world.furnishing.find_role(role) == null and (world.home as PetHome).surroundings().find_role(role) == null:
		said.emit(missing)
	elif role == &"wheel" and world.furnishing.usable(role).is_empty():
		said.emit("%s kommt nicht ins Laufrad. Dreh es ein Stück." % pet_name)
	elif role == &"wheel" and world.usable(role).is_empty() and not brain.is_doing(activity):
		said.emit("Im Laufrad ist gerade jemand.")
	elif needs.is_low(&"energy"):
		said.emit("%s ist zu müde dafür." % pet_name)
	else:
		if not brain.is_doing(activity):
			brain.find(activity).ask()
		brain.request(activity)


## Frische Einstreu, derselben oder einer anderen Sorte.
func change_bedding(item: BeddingData) -> void:
	var all: Array[PetHome] = world.fellows()
	if inventory.is_equipped(item) and needs.value(&"cleanliness") > 92.0 and all.all(func(other: PetHome) -> bool: return other.needs.value(&"cleanliness") > 92.0):
		said.emit(_word(&"bedding_fresh"))
		return
	inventory.equip(item)
	poured.emit(&"bedding")
	for need in item.effects:
		needs.add(need, item.effects[need])
		for other in all:
			other.needs.add(need, item.effects[need])
	for i in 5:
		sparkled.emit(&"star", Vector3(randf_range(-0.35, 0.35) * world.map.size.x, 0.3, randf_range(-0.35, 0.35) * world.map.size.y), 1)
	said.emit(_word(&"bedding_new"))


## Das Kind schaut einfach zu; das Tier freut sich darueber und zeigt, was es kann.
func watch() -> void:
	if is_asleep():
		said.emit("Psst, %s schläft gerade." % pet_name)
	elif not brain.is_doing(^"Watch"):
		brain.request(^"Watch")
		said.emit("Schau %s ein bisschen zu." % pet_name)


## Wasserpflege im Aquarium.
func freshen_water() -> void:
	if needs.value(&"water") > 92.0:
		said.emit("Das Wasser ist noch ganz klar.")
		return
	poured.emit(&"water")
	((world.home as PetHome).host() as Aquarium).change_water()
	needs.add(&"water", 45.0)
	said.emit("Frisches Wasser! Das tut %s gut." % pet_name)


func next_light() -> void:
	said.emit(((world.home as PetHome).host() as Aquarium).next_light())
	needs.add(&"joy", 1.0)


func _word(key: StringName) -> String:
	return pet.animal.habitat.word(key)


func send_to_bed() -> void:
	var sleep := brain.find(^"Sleep")
	# Steht es gerade erst auf, darf es sich gleich wieder hinlegen
	if brain.current == sleep and not sleep.cancelled:
		wake()
	elif needs.value(&"energy") > 90.0:
		said.emit("%s ist hellwach." % pet_name)
	else:
		sleep.ask()
		brain.request(^"Sleep")


func wake() -> void:
	if needs.value(&"energy") < 40.0:
		said.emit("Psst, %s schläft noch." % pet_name)
	else:
		brain.interrupt()


func call_to(at: Vector2) -> void:
	if is_asleep():
		wake()
		return
	(brain.find(^"Come")).target = world.map.nearest_free(at)
	if brain.is_doing(^"Come"):
		brain.interrupt()
	brain.request(^"Come")


func call_to_player() -> void:
	if not is_asleep():
		brain.find(^"VisitPlayer").ask()
		brain.request(^"VisitPlayer")


func is_asleep() -> bool:
	return pet.life.heading_for() == &"sleep"


## Zum Wecken noch zu muede; aus einem Nickerchen steht es gern auf.
func is_fast_asleep() -> bool:
	return is_asleep() and needs.value(&"energy") < 40.0


## Streicht mit der Hand (tool = null), einer Buerste oder Shampoo ueber das Fell. hit kommt von Pet.touch().
## Liefert false, wenn nichts mehr im Flaeschchen ist.
func stroke(tool: ItemData, meters: float, delta: float, hit: Dictionary) -> bool:
	meters = minf(meters, FASTEST_STROKE * delta)
	if meters <= 0.0:
		return true
	if tool != null and tool.is_consumable() and not _use_portion(tool, meters):
		return false
	stroked.emit(tool)
	var asleep := is_asleep()
	if not asleep and hit.zone != &"glass":
		brain.find(^"Enjoy").touched()
		if not brain.is_doing(^"Enjoy") and not pet.life.is_acting() and not brain.is_doing(^"Eat") and not brain.is_doing(^"Drink"):
			brain.request(^"Enjoy")
	var effects := tool.effects if tool != null else PET_EFFECTS
	for need in effects:
		needs.add(need, effects[need] * meters)
	_since_heart += meters
	if _since_heart > (0.22 if tool != null and tool.is_consumable() else 0.45):
		_since_heart = 0.0
		var kind := &"heart" if tool == null else &"foam" if tool.is_consumable() else &"star"
		sparkled.emit(kind, hit.position + hit.normal * 0.06, 1)
		if not asleep:
			pet.react(&"happy", 3.5)
	var clean := needs.value(&"cleanliness") >= 99.5
	if clean and not _praised and tool != null:
		said.emit(_word(&"clean").replace("%s", pet_name))
		sparkled.emit(&"star", hit.position if hit.zone == &"glass" else pet.head_position() + Vector3.UP * 0.3, 8)
	_praised = clean
	return true


func _use_portion(tool: ItemData, meters: float) -> bool:
	if _wash_left <= 0.0:
		if not inventory.take(tool.id):
			said.emit("Das Fläschchen ist leer.")
			return false
		_wash_left = METERS_PER_WASH
	_wash_left -= meters
	return true


func _on_bought(item: ItemData) -> void:
	var home := world.home as PetHome
	# Mitbewohner im Aquarium ueberlassen das dem, dem es gehoert
	if item.habitat != pet.animal.habitat.id or home != null and home.host() != home:
		return
	# Neues Halsband, neuen Napf und neue Einstreu gleich benutzen, das will man sehen
	if item.slot != &"" and not item is BeddingData:
		inventory.equip(item)
	if item is BeddingData:
		change_bedding(item)
	elif item.category == ItemData.Category.ACCESSORY:
		for need in item.effects:
			needs.add(need, item.effects[need])
		pet.react(&"happy", 5.0)
