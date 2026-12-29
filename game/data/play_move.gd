class_name PlayMove
extends Resource
## Ein Spielzug: Schritte nacheinander, siehe ChaseToy._do().

@export var id: StringName
## Schritte, etwa "watch:1.5", "near:0.9", "creep", "strike:pounce", "hold", "clip:joy".
@export var steps: PackedStringArray = []
## Wie oft es ihn waehlt.
@export var weight := 1.0
## Nur wenn das Spielzeug hoechstens / mindestens so weit weg ist (Meter des Tiers); 0 = egal.
@export var within := 0.0
@export var beyond := 0.0
## Geht nur, wenn es sich gerade bewegt oder gerade nicht: 0 = egal, 1 = bewegt, -1 = ruhig.
@export_range(-1, 1) var moving := 0
## Etwas Besonderes: Wer es zum ersten Mal sieht, hat etwas entdeckt. %s = Name.
@export var special := ""
