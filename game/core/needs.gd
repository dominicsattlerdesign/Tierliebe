class_name PetNeeds
extends Node
## Die Beduerfnisse eines Tieres, je 0 bis 100 (100 = rundum gut). Kennt weder Tier noch Oberflaeche.

signal changed(need: StringName, value: float)
## Etwas hat dem Tier gutgetan: So viele Punkte kamen wirklich an.
signal improved(need: StringName, points: float)

const LOWEST := 0.0
const HIGHEST := 100.0
## In der Abwesenheit sinken die Werte langsamer, nur eine begrenzte Zeit und nie unter diese Grenze.
const ABSENCE_SPEED := 0.12
const ABSENCE_MAX_LOSS := 25.0
const ABSENCE_FLOOR := 45.0
## Wer weg ist, laesst das Tier schlafen: So viel Muedigkeit verfliegt je Minute.
const ABSENCE_REST_PER_MINUTE := 2.0

@export var list: Array[NeedData] = []
## Dieses Beduerfnis erholt sich in der Abwesenheit.
@export var rest_need: StringName = &"energy"

## So viel vom Absinken gilt in der Abwesenheit; 0 = gar nichts.
var absence_pace := 1.0
## Faktor auf das Absinken, z. B. 0 fuer Muedigkeit im Schlaf.
var pace: Dictionary[StringName, float] = {}
## Dasselbe dauerhaft, z. B. weil ein guter Filter das Wasser laenger klar haelt; gilt auch in der Abwesenheit.
var steady_pace: Dictionary[StringName, float] = {}

var _values: Dictionary[StringName, float] = {}


func _ready() -> void:
	reset()


func reset() -> void:
	for need in list:
		_values[need.id] = need.start


func value(need: StringName) -> float:
	return _values.get(need, 0.0)


func data(need: StringName) -> NeedData:
	for entry in list:
		if entry.id == need:
			return entry
	return null


func is_low(need: StringName) -> bool:
	var entry := data(need)
	# Ein Fisch hat keinen Durst: Was es nicht gibt, fehlt auch nicht
	return entry != null and value(need) < entry.low_below


func set_value(need: StringName, new_value: float) -> void:
	if not _values.has(need) or is_nan(new_value):
		return
	var clamped := clampf(new_value, LOWEST, HIGHEST)
	if clamped != _values[need]:
		_values[need] = clamped
		changed.emit(need, clamped)


## Aendert einen Wert und gibt zurueck, wie viel davon wirklich ankam.
func add(need: StringName, points: float) -> float:
	var before := value(need)
	set_value(need, before + points)
	var arrived := value(need) - before
	if arrived > 0.0:
		improved.emit(need, arrived)
	return arrived


## Laesst Spielzeit vergehen.
func pass_time(seconds: float) -> void:
	for need in list:
		var loss := HIGHEST / (need.minutes_to_empty * 60.0) * seconds * float(pace.get(need.id, 1.0)) * float(steady_pace.get(need.id, 1.0))
		if loss > 0.0:
			add(need.id, -loss)


## Zeit, in der das Spiel zu war. Bewusst gnaedig: Eine lange Pause bringt kein Tier in Not.
func pass_absence(seconds: float) -> void:
	if seconds <= 0.0:
		return
	for need in list:
		if need.id == rest_need:
			set_value(need.id, value(need.id) + seconds / 60.0 * ABSENCE_REST_PER_MINUTE)
			continue
		var before := value(need.id)
		var loss := minf(HIGHEST / (need.minutes_to_empty * 60.0) * seconds * ABSENCE_SPEED * absence_pace * float(steady_pace.get(need.id, 1.0)), ABSENCE_MAX_LOSS)
		set_value(need.id, minf(before, maxf(before - loss, ABSENCE_FLOOR)))


func to_save() -> Dictionary:
	var out := {}
	for need in _values:
		out[String(need)] = snappedf(_values[need], 0.01)
	return out


func from_save(saved: Dictionary) -> void:
	for need in list:
		var stored: Variant = saved.get(String(need.id))
		if stored is float or stored is int:
			set_value(need.id, float(stored))
