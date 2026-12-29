class_name ToyBox
extends Node3D
## Alles Spielzeug, das gerade lose im Zimmer oder in einem geschlossenen Zuhause liegt. Von jedem gibt es hoechstens eins.
## Was fuer Kaefig oder Voliere gemacht ist (ItemData.habitat), haengt dort in der Einrichtung und rechnet in deren Metern.

signal landed
signal bounced(speed: float)
## Etwas kam dazu, wurde weggeraeumt oder ist zur Ruhe gekommen.
signal changed

## So viele duerfen je Zuhause herumliegen; kommt noch eins dazu, wird das aelteste weggeraeumt.
const MOST := 5

var map: RoomMap
var ground := ToyGround.new()
## Der Boden im Garten; null = es gibt keinen.
var garden: ToyGround
## Spielt das Kind gerade draussen, und ist das Tier aus dem Wohnzimmer dort?
var plays_outside: Callable = func() -> bool: return false
var is_outside: Callable = func() -> bool: return false
var lying: Array[LooseToy] = []
## Zuletzt geworfen oder abgelegt, und zwar dort, wo der Fuchs hinkommt.
var latest: LooseToy:
	get:
		var here := garden if is_outside.call() else ground
		for i in range(lying.size() - 1, -1, -1):
			if not lying[i].in_hand and lying[i].ground == here and ground.enclosure_at(lying[i].spot()) == null:
				return lying[i]
		return null
var item: ItemData:
	get: return latest.item if latest != null else null

## Das geschlossene Zuhause, das man gerade besucht. Gibt es zwei der gleichen Art (Aquarien), wird hier gespielt.
var visited: Enclosure
## Zuhause -> Boden dort.
var _inside: Dictionary[Enclosure, ToyGround] = {}
## Aus dem Spielstand, aber das Zuhause dazu steht noch nicht.
var _waiting: Array[Dictionary] = []
var _nudge_in := -1.0
var _nudge_to := Vector3.ZERO


## Ein geschlossenes Zuhause ist da oder wurde umgeraeumt.
func read_home(home: Enclosure) -> void:
	if not _inside.has(home):
		_inside[home] = ToyGround.new()
	_inside[home].read_home(home)
	var stored := _waiting.filter(func(entry: Dictionary) -> bool: return _ground_of(entry) != null)
	for entry: Dictionary in stored:
		_waiting.erase(entry)
		_put_back(entry)


## Wo dieses Spielzeug hingehoert; null = das Tier dazu gibt es (noch) nicht.
func ground_for(which: ItemData) -> ToyGround:
	if which is ToyData and which.habitat == Garden.HABITAT.id:
		return garden
	if which == null or not which is ToyData or which.habitat in [ItemData.ANYWHERE, &"living_room"]:
		return garden if garden != null and which is ToyData and which.habitat == ItemData.ANYWHERE and plays_outside.call() else ground
	if _inside.has(visited) and visited.animal.habitat.id == which.habitat:
		return _inside[visited]
	for home in _inside:
		if home.animal.habitat.id == which.habitat:
			return _inside[home]
	return null


## Wo etwas aus dem Spielstand lag; null = das Zuhause steht noch nicht.
func _ground_of(entry: Dictionary) -> ToyGround:
	var which := Catalog.find(StringName(str(entry.id)))
	if entry.get("place") == "garden":
		return garden
	if not entry.has("home"):
		return ground_for(which)
	for home in _inside:
		if String(home.id) == str(entry.home) and which.fits_habitat(home.animal.habitat.id):
			return _inside[home]
	return null


func has_toy() -> bool:
	return latest != null


func spot() -> Vector2:
	return latest.spot() if latest != null else Vector2.ZERO


func find(which: ItemData) -> LooseToy:
	for toy in lying:
		if toy.item == which:
			return toy
	return null


## Holt ein Spielzeug ins Zimmer; liegt es schon irgendwo, dann genau dieses.
func bring(which: ItemData, at: Vector3, on := ground_for(which)) -> LooseToy:
	var toy := find(which)
	if toy != null and toy.ground != on:
		# Es liegt noch im anderen Becken
		put_away(toy)
		toy = null
	if toy == null:
		toy = LooseToy.new(which, on)
		toy.landed.connect(func() -> void:
			landed.emit()
			changed.emit())
		toy.bounced.connect(bounced.emit)
		if toy.nest() == null:
			add_child(toy)
		else:
			toy.nest().furnishing.add_child(toy)
		toy.position = at
		toy.rotation.y = randf_range(-0.6, 0.6)
	lying.erase(toy)
	lying.append(toy)
	var beside := lying.filter(func(other: LooseToy) -> bool: return other.ground == toy.ground)
	if beside.size() > MOST:
		put_away(beside[0])
	changed.emit()
	return toy


## Wirft ein Spielzeug in den Raum.
func throw(new_item: ItemData, from: Vector3, speed := Vector3.ZERO) -> void:
	var toy := bring(new_item, from)
	toy.position = from.max(Vector3(-INF, toy.rest_height(), -INF))
	toy.push(speed)


## Raeumt ein Spielzeug weg, ohne Angabe das letzte.
func put_away(toy: LooseToy = latest) -> void:
	if toy == null:
		return
	if toy == latest:
		_nudge_in = -1.0
	lying.erase(toy)
	toy.queue_free()
	changed.emit()


## Das Tier stupst das Spielzeug nach so vielen Sekunden an.
func nudge_after(seconds: float, direction: Vector3) -> void:
	_nudge_in = seconds
	_nudge_to = direction


## Das Zimmer hat sich veraendert: Was jetzt unter einem Moebel laege, rueckt daneben.
func look_again() -> void:
	for toy in lying:
		var under := toy.ground
		if toy.is_resting() and (not under.is_free(toy.spot(), toy.radius()) or absf(under.height_at(toy.spot()) + toy.rest_height() - toy.position.y) > 0.01):
			var free := under.nearest_free(toy.spot(), toy.radius())
			toy.position = Vector3(free.x, under.height_at(free) + toy.rest_height(), free.y)


func _process(delta: float) -> void:
	if latest == null or _nudge_in <= 0.0:
		return
	_nudge_in -= delta
	if _nudge_in <= 0.0 and not latest.in_hand:
		var side := _nudge_to.rotated(Vector3.UP, randf_range(-0.7, 0.7))
		latest.push(side * (1.9 if item.rolls else 0.8) + Vector3.UP * (1.0 if item.rolls else 1.4))


func to_save() -> Dictionary:
	return {"lying": _waiting + lying.map(func(toy: LooseToy) -> Dictionary:
		var entry := {"id": String(toy.item.id), "x": snappedf(toy.position.x, 0.001), "z": snappedf(toy.position.z, 0.001), "yaw": snappedf(rad_to_deg(toy.rotation.y), 0.1)}
		if toy.nest() != null:
			entry["home"] = String(toy.nest().id)
		elif toy.ground == garden:
			entry["place"] = "garden"
		return entry)}


## Bis Prototyp 34 gab es nur ein Spielzeug: {id, x, z}.
func from_save(saved: Dictionary) -> void:
	var entries: Variant = saved.get("lying", [saved])
	if not entries is Array:
		return
	for entry: Variant in entries:
		var stored := Catalog.find(StringName(str(entry.get("id", "")))) if entry is Dictionary else null
		if stored == null or stored.category != ItemData.Category.TOY or stored is FurnitureData:
			continue
		if _ground_of(entry) == null:
			_waiting.append(entry)
		else:
			_put_back(entry)


func _put_back(entry: Dictionary) -> void:
	var toy := bring(Catalog.find(StringName(str(entry.id))), Vector3.ZERO, _ground_of(entry))
	toy.rotation.y = deg_to_rad(float(entry.get("yaw", 0.0)))
	toy.position = Vector3(float(entry.get("x", 0.0)), 0.0, float(entry.get("z", 0.0)))
	toy.position.y = toy.ground.base_at(toy.spot()) + toy.rest_height()
