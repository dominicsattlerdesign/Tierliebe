class_name PetBrain
extends Node
## Entscheidet, was das Tier als Naechstes tut. Kennt nur PetActivity-Kinder, keine einzelnen Verhalten.

signal ticked(delta: float)
signal activity_changed(activity: PetActivity)

## So viel dringender muss etwas sein, damit das Tier mittendrin aufhoert.
const INTERRUPT_LEAD := 0.35

@export var pet: Pet
@export var world: PetWorld
@export var needs: PetNeeds

var current: PetActivity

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


func _process(delta: float) -> void:
	ticked.emit(delta)
	_check_in -= delta
	if _check_in <= 0.0 and current != null:
		_check_in = 1.0
		if current.can_be_interrupted() and not current.cancelled and _requested == null:
			var best := _best()
			if best != current and best.wish() > current.wish() + INTERRUPT_LEAD:
				interrupt()


func _think() -> void:
	while true:
		current = _requested if _requested != null else _best()
		_asked_for = _requested != null
		_requested = null
		current.cancelled = false
		activity_changed.emit(current)
		await current.run()
		pet.behaviour_mood = &""
		pet.life.steer = 0.0
		await ticked


func _best() -> PetActivity:
	var best: PetActivity
	var most := -INF
	for activity: PetActivity in get_children():
		var wish := activity.wish()
		if wish > 0.0:
			wish += randf() * 0.08
		if wish > most:
			most = wish
			best = activity
	return best
