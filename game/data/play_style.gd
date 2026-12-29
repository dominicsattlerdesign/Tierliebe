class_name PlayStyle
extends Resource
## Wie eine Tierart mit einem Spielzeug spielt: eine Auswahl von Spielzuegen, aus denen sie sich jedes Mal etwas aussucht.

## So gern (0 bis 1): Wer weniger mag, schaut laenger zu und verliert frueher die Lust.
@export_range(0.0, 1.0, 0.05) var keen := 1.0
## Spielt von sich aus damit, wenn es herumliegt.
@export var alone := true
## Wenn es das Spielzeug entdeckt, %s = Name.
@export var notices := "%s schaut neugierig zu."
@export var moves: Array[PlayMove] = []


func find(which: StringName) -> PlayMove:
	for move in moves:
		if move.id == which:
			return move
	return null
