class_name Meeting
extends RefCounted
## Eine laufende Begegnung zweier Tiere. Jedes bleibt in seinem Zuhause; nur Blicke und Gesten gehen hin und her.

signal ended(good: bool)

var data: MeetingData
## a spielt die Rolle von animal_a.
var a: PetHome
var b: PetHome
var value := 0.0
## Vom Kind gewuenscht.
var wished := false
var is_over := false
## Sie treffen sich im Garten; an diesem Ort der Welt, jeder auf seiner Seite.
var outdoors := false
var middle := Vector3.ZERO
## In dieser Richtung stehen sie sich gegenueber; a steht vorn.
var axis := Vector3.RIGHT
var seconds := 0.0

var _here: Array[PetHome] = []
var _done: Array[PetHome] = []


func steps_of(home: PetHome) -> Array[String]:
	return data.steps_a if home == a else data.steps_b


func partner(home: PetHome) -> PetHome:
	return b if home == a else a


## Wo dieses Tier im Garten steht, in der Welt.
func spot_of(home: PetHome) -> Vector3:
	var reach := 0.0
	for one: PetHome in [a, b]:
		reach += one.animal.eat_reach * one.global_basis.x.length()
	return middle + axis * reach * 0.85 * (1.0 if home == a else -1.0)


## Dieses Tier ist an seinem Platz und schaut hin.
func arrive(home: PetHome) -> void:
	if home not in _here:
		_here.append(home)


func are_both_here() -> bool:
	return _here.size() == 2


## Dieses Tier ist mit allen Schritten fertig.
func finish(home: PetHome) -> void:
	if home not in _done:
		_done.append(home)
	if _done.size() == 2:
		_end(true)


## Etwas kam dazwischen, etwa Hunger oder das Kind.
func break_off() -> void:
	_end(false)


func _end(good: bool) -> void:
	if not is_over:
		is_over = true
		ended.emit(good)


func text() -> String:
	return data.tells.replace("%a", a.pet_name).replace("%b", b.pet_name)
