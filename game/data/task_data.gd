class_name TaskData
extends Resource
## Eine moegliche Tagesaufgabe. Neue Aufgaben brauchen nur eine .tres in game/data/tasks.

enum Size { SMALL, MEDIUM, SPECIAL }

const COINS: Array[int] = [10, 20, 30]
const PLACE := "res://game/data/tasks/"

@export var id: StringName
@export var title := ""
@export var description := ""
@export var icon: Texture2D
@export var size := Size.SMALL
## Von Aufgaben derselben Gruppe kommt am Tag nur eine.
@export var group: StringName
@export_group("Was zaehlt")
## Siehe Deeds.done.
@export var deed: StringName
## Tierart und Gegenstand; leer = alle.
@export var species: StringName
@export var item: StringName
@export var target := 1.0
## "home" = verschiedene Tiere zaehlen, "item" = verschiedene Gegenstaende, leer = jedes Mal.
@export var distinct: StringName
@export_group("Wann moeglich")
@export var pets_needed := 1
## So viele verschiedene Spielzeuge muss man haben.
@export var toys_needed := 0

static var _all: Array[TaskData] = []


static func all() -> Array[TaskData]:
	if _all.is_empty():
		for file in ResourceLoader.list_directory(PLACE):
			if file.ends_with(".tres"):
				_all.append(load(PLACE + file))
	return _all


static func find(which: StringName) -> TaskData:
	for task in all():
		if task.id == which:
			return task
	return null


func coins() -> int:
	return COINS[size]


func counts(what: StringName, home: PetHome, with: StringName) -> bool:
	return what == deed and (species == &"" or home != null and home.animal.id == species) and (item == &"" or with == item)


## Geht das mit den Tieren und Spielzeugen, die das Kind hat?
func is_possible(homes: Array[PetHome], inventory: Inventory) -> bool:
	if homes.size() < pets_needed or species != &"" and not homes.any(func(home: PetHome) -> bool: return home.animal.id == species):
		return false
	if Catalog.find(item) is ToyData and not inventory.owns(item):
		return false
	var toys := Catalog.all().filter(func(one: ItemData) -> bool: return one is ToyData and inventory.owns(one.id))
	return toys.size() >= toys_needed
