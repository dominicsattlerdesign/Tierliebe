class_name PetBrain
extends Node
## Entscheidet, was das Tier als Naechstes tut. Kennt nur PetActivity-Kinder, keine einzelnen Verhalten.

signal ticked(delta: float)
signal activity_changed(activity: PetActivity)

## So viel dringender muss etwas sein, damit das Tier mittendrin aufhoert.
const INTERRUPT_LEAD := 0.35
## Ein Wunsch des Kindes zaehlt mindestens so viel: Grosser Hunger geht vor, ein kleiner Schluck Wasser kann warten.
const ASKED_HOLDS := 0.35

@export var pet: Pet
@export var world: PetWorld
@export var needs: PetNeeds

var current: PetActivity
## Vor jedem Verhalten: Muss das Tier dafuer erst woanders hin? false = es ging gerade nicht.
var go_there: Callable = func(_activity: PetActivity) -> bool: return true
## So viel weniger gern tut es etwas gerade, etwa weil der Weg dorthin weit ist.
var too_far: Callable = func(_activity: PetActivity) -> float: return 0.0

var _requested: PetActivity
var _asked_for := false
var _check_in := 1.0


func _ready() -> void:
	for activity: PetActivity in get_children():
		_equip(activity)


func _equip(activity: PetActivity) -> void:
	activity.brain = self
	activity.pet = pet
	activity.world = world
	activity.needs = needs


## Gibt dem Tier ein weiteres Verhalten mit.
func add_activity(activity: PetActivity) -> void:
	add_child(activity)
	_equip(activity)


## Tut es gerade oder gleich etwas, worum es gebeten wurde?
func is_on_request() -> bool:
	return _requested != null or _asked_for


func start() -> void:
	_think()


func find(activity: NodePath) -> PetActivity:
	return get_node(activity)


## Ein Wunsch des Kindes: Das Tier hoert auf mit dem, was es tut, und macht das.
func request(activity: NodePath) -> void:
	var wanted := find(activity)
	if wanted == current and not current.cancelled:
		# Tut es schon; ab jetzt gilt es als Wunsch des Kindes
		_asked_for = true
		return
	_requested = wanted
	interrupt()


func interrupt() -> void:
	if current != null:
		current.cancelled = true
		pet.walker.stop()
		pet.life.stop_eating()


func is_doing(activity: NodePath) -> bool:
	return current != null and current == get_node_or_null(activity)


## Kommt das als Naechstes, sobald die laufende Bewegung zu Ende ist?
func is_about_to(activity: NodePath) -> bool:
	return _requested != null and _requested == get_node_or_null(activity)


func _process(delta: float) -> void:
	ticked.emit(delta)
	_check_in -= delta
	if _check_in <= 0.0 and current != null:
		_check_in = 1.0
		if current.can_be_interrupted() and not current.cancelled and _requested == null:
			var best := _best()
			# Worum das Kind gebeten hat, laesst es nur fuer etwas Dringendes liegen
			var holds := maxf(_wish(current), ASKED_HOLDS) if _asked_for else _wish(current)
			if best != current and _wish(best) > holds + INTERRUPT_LEAD:
				interrupt()


func _think() -> void:
	while true:
		current = _requested if _requested != null else _best()
		_asked_for = _requested != null
		_requested = null
		current.cancelled = false
		activity_changed.emit(current)
		if await go_there.call(current):
			await current.run()
		pet.behaviour_mood = &""
		pet.life.steer = 0.0
		await ticked


func _wish(activity: PetActivity) -> float:
	return activity.wish() - too_far.call(activity)


func _best() -> PetActivity:
	var best: PetActivity
	var most := -INF
	for activity: PetActivity in get_children():
		var wish := _wish(activity)
		if wish > 0.0:
			wish += randf() * 0.08
		if wish > most:
			most = wish
			best = activity
	return best
