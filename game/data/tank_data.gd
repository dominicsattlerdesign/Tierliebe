class_name TankData
extends HousingData
## Ein Aquarium samt Unterschrank.

## Hier haengt die Lampe hinter der Mitte (Meter), so breit ist sie.
@export var lamp_back := 0.12
@export var lamp_width := 0.72
## So viel Platz ist darin fuer Fische (Summe von AnimalData.tank_space).
@export var room_for := 5


## Das Wasser im Modell ist nur fuer das Symbol da; im Spiel tritt WaterBody an seine Stelle.
func build() -> Node3D:
	var node := super()
	var water := node.get_node_or_null(^"water")
	if water != null:
		water.free()
	return node
