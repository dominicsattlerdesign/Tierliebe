class_name LookPart
extends Resource
## Ein Bereich am Tier, den man sich aussuchen kann: Fell, linkes Auge, Maehne, Muster ... Eine Tierart hat beliebig
## viele davon (AnimalData.looks); was die Wahl am Modell bewirkt, weiss nur PetLook in der Tierszene.

## Steht so im Spielstand.
@export var id: StringName
@export var title := ""
## Das erste gilt, solange nichts ausgesucht ist.
@export var choices: Array[LookData] = []


func choice(wanted: StringName) -> LookData:
	return LookData.find(choices, wanted)
