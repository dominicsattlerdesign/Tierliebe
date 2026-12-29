class_name Relationships
extends RefCounted
## Wie gut sich die Tiere untereinander kennen. Jedes Paar hat genau einen Eintrag; neue Tiere kommen mit join() dazu
## und kennen dann erst einmal niemanden. Kennt keine Tierarten, nur die IDs aus dem PetBook.

signal changed(a: StringName, b: StringName)
signal stage_reached(a: StringName, b: StringName, stage: Stage)

enum Stage { UNKNOWN, CURIOUS, KNOWN, TRUSTED, FRIENDS }

const STAGE_NAMES: Array[String] = ["Unbekannt", "Neugierig", "Bekannt", "Vertraut", "Gute Freunde"]
## Ab diesem Wert gilt die Stufe.
const STAGE_FROM: Array[float] = [0.0, 5.0, 25.0, 50.0, 80.0]
const MOST := 100.0


## Zwei Tiere; a und b stehen immer in derselben Reihenfolge.
class Pair:
	var a: StringName
	var b: StringName
	## 0 bis 100.
	var value := 0.0
	## Zeitpunkt (Unix) der letzten Begegnung, 0 = noch nie.
	var last_met := 0.0
	var good_meetings := 0

	func stage() -> Stage:
		return Relationships.stage_at(value)

	func has(animal: StringName) -> bool:
		return animal == a or animal == b

	func other(animal: StringName) -> StringName:
		return b if animal == a else a

	func to_save() -> Dictionary:
		# Die Stufe folgt aus dem Wert; sie steht nur zum Nachlesen dabei
		return {"a": String(a), "b": String(b), "value": value, "stage": stage(), "last_met": last_met, "good_meetings": good_meetings}

var _pairs: Dictionary[String, Pair] = {}
## Diese Tiere wohnen gerade hier.
var _animals: Array[StringName] = []


static func stage_at(value: float) -> Stage:
	var found := 0
	for i in STAGE_FROM.size():
		if value >= STAGE_FROM[i]:
			found = i
	return found as Stage


## Ein Tier gehoert ab jetzt dazu und bekommt mit jedem anderen einen Eintrag.
func join(animal: StringName) -> void:
	if animal in _animals:
		return
	for other in _animals:
		_make(animal, other)
	_animals.append(animal)


func between(a: StringName, b: StringName) -> Pair:
	return _pairs.get(_key(a, b))


## Alle Paare, bei denen beide Tiere da sind.
func pairs() -> Array[Pair]:
	var out: Array[Pair] = []
	for pair: Pair in _pairs.values():
		if pair.a in _animals and pair.b in _animals:
			out.append(pair)
	return out


func of(animal: StringName) -> Array[Pair]:
	return pairs().filter(func(pair: Pair) -> bool: return pair.has(animal))


## Eine schoene Begegnung ist vorbei. Freundschaften werden nie kleiner.
func met(a: StringName, b: StringName, gain: float, now := Time.get_unix_time_from_system()) -> void:
	var pair := between(a, b)
	if pair == null or is_nan(gain) or gain < 0.0:
		return
	var before := pair.stage()
	pair.value = minf(pair.value + gain, MOST)
	pair.last_met = now
	pair.good_meetings += 1
	changed.emit(pair.a, pair.b)
	if pair.stage() != before:
		stage_reached.emit(pair.a, pair.b, pair.stage())


func to_save() -> Dictionary:
	return {"pairs": _pairs.values().map(func(pair: Pair) -> Dictionary: return pair.to_save())}


func from_save(saved: Dictionary) -> void:
	var stored: Variant = saved.get("pairs")
	if not stored is Array:
		return
	for entry: Variant in stored:
		if not entry is Dictionary or str(entry.get("a", "")) == "" or str(entry.get("b", "")) == "" or str(entry.get("a")) == str(entry.get("b")):
			continue
		var pair := _make(StringName(str(entry.a)), StringName(str(entry.b)))
		pair.value = _number(entry.get("value"), MOST)
		pair.last_met = _number(entry.get("last_met"), INF)
		pair.good_meetings = int(_number(entry.get("good_meetings"), 1e9))


static func _number(from: Variant, most: float) -> float:
	if not (from is float or from is int) or is_nan(float(from)):
		return 0.0
	return clampf(float(from), 0.0, most)


func _make(a: StringName, b: StringName) -> Pair:
	var key := _key(a, b)
	if not _pairs.has(key):
		var pair := Pair.new()
		pair.a = a if String(a) < String(b) else b
		pair.b = b if pair.a == a else a
		_pairs[key] = pair
	return _pairs[key]


static func _key(a: StringName, b: StringName) -> String:
	return "%s|%s" % ([a, b] if String(a) < String(b) else [b, a])
