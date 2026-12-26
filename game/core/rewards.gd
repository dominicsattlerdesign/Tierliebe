class_name Rewards
extends Node
## Gute Pflege bringt Spielmuenzen und staerkt die Freundschaft. Was nichts mehr nuetzt (das Tier ist schon satt),
## bringt auch nichts; so lohnt sich Hingabe mehr als schnelles Tippen.

signal earned(coins: int)

@export var needs: PetNeeds
@export var inventory: Inventory
@export var bond: Bond
@export var coins_per_point := 0.5
@export var bond_per_point := 0.12
## Zuneigung zaehlt fuer die Freundschaft mehr.
@export var bond_per_affection := 0.35
## Geschenk je neuer Freundschaftsstufe, mal der Stufe.
@export var coins_per_level := 15

var _open := 0.0


func _ready() -> void:
	needs.improved.connect(_on_improved)
	bond.level_up.connect(func(level: int) -> void: _pay(level * coins_per_level))


func _on_improved(need: StringName, points: float) -> void:
	bond.grow(points * (bond_per_affection if need == &"affection" else bond_per_point))
	_open += points * coins_per_point
	if _open >= 5.0:
		var whole := floori(_open)
		_open -= whole
		_pay(whole)


func _pay(coins: int) -> void:
	inventory.earn(coins)
	earned.emit(coins)
