class_name LookPart
extends Resource
## Ein Bereich am Tier, den man sich aussuchen kann: Fell, linkes Auge, Maehne, Muster ... Eine Tierart hat beliebig
## viele davon (AnimalData.looks); was die Wahl am Modell bewirkt, weiss nur PetLook in der Tierszene.

## Steht so im Spielstand.
@export var id: StringName
@export var title := ""
## Das erste gilt, solange nichts ausgesucht ist.
@export var choices: Array[LookData] = []
@export_group("Ueberrasch mich")
## So oft wird es dabei etwas Eigenes; sonst bleibt es bei der ersten Wahl oder wird wie der Bereich like.
@export_range(0.0, 1.0, 0.01) var surprise := 1.0
@export var like: StringName


func choice(wanted: StringName) -> LookData:
	return LookData.find(choices, wanted)
