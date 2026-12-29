class_name PonyLife
extends IdleLife
## Wie jedes Tier, dazu eine dritte Gangart: Schritt (walk), Trab (run) und Galopp (gallop).

## Tempo in m/s, bei dem die Hufe im Galopp nicht rutschen.
@export var gallop_speed := 2.36


func _speed_in(which: StringName) -> float:
	return gallop_speed if which == &"gallop" else super(which)
