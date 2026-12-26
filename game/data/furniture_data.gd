class_name FurnitureData
extends ItemData
## Ein Moebelstueck: Gegenstand mit Stellflaeche.

## Stellflaeche in Metern (Breite, Tiefe) ohne Drehung.
@export var footprint := Vector2.ONE
## Liegt flach (Teppich): Das Tier geht darueber, und anderes darf darauf stehen.
@export var flat := false
## Aufgabe im Raum: bed, feeding; leer = nur Deko.
@export var role: StringName = &""
## Liegehoehe fuer das Tier, nur bei bed.
@export var surface_height := 0.0


## Wichtige Plaetze darf man verschieben, aber nicht wegraeumen.
func is_essential() -> bool:
	return role != &""
