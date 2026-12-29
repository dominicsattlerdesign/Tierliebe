class_name PetLook
extends Node
## Kleidet ein Tier in das, was man ausgesucht hat. Jede Tierart mit Auswahl hat in ihrer Szene einen Knoten, der hiervon
## erbt; Laden, Vorschau und Speichern kennen nur diese eine Funktion.


## looks: Bereich (LookPart.id) -> LookData, fuer jeden Bereich der Tierart genau eins.
func wear(_looks: Dictionary[StringName, LookData]) -> void:
	pass
