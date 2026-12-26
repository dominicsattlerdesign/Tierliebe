class_name FurnitureData
extends ItemData
## Ein Moebelstueck: Gegenstand mit Stellflaeche.

## Stellflaeche in Metern (Breite, Tiefe) ohne Drehung.
@export var footprint := Vector2.ONE
## Liegt flach (Teppich): Das Tier geht darueber, und anderes darf darauf stehen.
@export var flat := false
## Schwimmt oben auf dem Wasser und stoesst nur an andere Schwimmpflanzen.
@export var floats := false
## Weich wie eine Wasserpflanze: Das Tier darf hindurch.
@export var soft := false
## Aufgabe im Raum: bed, feeding, cage, im Gehege auch food_bowl, water, wheel, tunnel, toy; im Aquarium hide, arch, bubbler;
## leer = nur Deko.
@export var role: StringName = &""
## Hat eine Aufgabe, darf aber trotzdem weggeraeumt werden.
@export var optional := false
## Liege- oder Standhoehe fuer das Tier darin.
@export var surface_height := 0.0
@export_group("Begehbar")
## Eingang vorn: So weit vor der Mitte liegt der Punkt vor der Tuer. 0 = keine Tuer. Ein Torbogen (arch) hat dahinter noch einen.
@export var entrance := 0.0
## Tunnel laengs X: So weit neben der Mitte liegen die Punkte vor beiden Oeffnungen. 0 = kein Tunnel.
@export var passage := 0.0
@export_group("Beschaeftigung")
## Auftritt des Tiers davor, etwa gnaw.
@export var play_clip: StringName = &""
## Beweglicher Teil wie das Rad im Laufrad; heisst im aufgebauten Moebel "Part".
@export var part_model: PackedScene
@export var part_height := 0.0


## Wichtige Plaetze darf man verschieben, aber nicht wegraeumen.
func is_essential() -> bool:
	return role != &"" and not optional


## Modell samt beweglichem Teil.
func build() -> Node3D:
	var node := PropLook.create(model)
	if part_model != null:
		var part := PropLook.create(part_model)
		part.name = "Part"
		part.position.y = part_height
		node.add_child(part)
	return node
