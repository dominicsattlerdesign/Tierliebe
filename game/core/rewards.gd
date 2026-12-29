class_name Rewards
extends Node
## Gute Pflege staerkt die Freundschaft und wird gemeldet, sobald sie wirklich etwas gebracht hat. Was nichts nuetzt
## (das Tier ist schon satt), zaehlt nicht; und mehr als versorgt geht nicht, egal wie leer der Napf vorher war.

## Ein Beduerfnis ist gut gestillt; Muenzen dafuer gibt CoinBook.
signal cared(need: StringName)

@export var needs: PetNeeds
@export var inventory: Inventory
@export var bond: Bond
@export var bond_per_point := 0.12
## Zuneigung zaehlt fuer die Freundschaft mehr.
@export var bond_per_affection := 0.35
## So viele Punkte muessen ankommen, damit es als Pflege gilt.
@export var points_for_care := 12.0

## Wofuer das Kind gerade gesorgt hat. Was sich ein Tier allein holt oder putzt, zaehlt nicht.
const HELPS: Dictionary[StringName, Array] = {&"food": [&"hunger"], &"water": [&"thirst", &"water"], &"bedding": [&"cleanliness"], &"warmth": [&"warmth"], &"stroke": [&"cleanliness", &"affection", &"water"]}

var _helped: Dictionary[StringName, bool] = {}
var _open: Dictionary[StringName, float] = {}


func _ready() -> void:
	needs.improved.connect(_on_improved)


## Das Kind hat etwas eingefuellt oder gestrichen (Care).
func child_did(what: StringName) -> void:
	for need: StringName in HELPS.get(what, []):
		_helped[need] = true


func _on_improved(need: StringName, points: float) -> void:
	bond.grow(points * (bond_per_affection if need == &"affection" else bond_per_point))
	if not _helped.has(need):
		return
	_open[need] = _open.get(need, 0.0) + points
	if _open[need] >= points_for_care:
		# Der Rest verfaellt: Ein sehr hungriges Tier bringt nicht mehr als ein etwas hungriges
		_open[need] = 0.0
		_helped.erase(need)
		cared.emit(need)
