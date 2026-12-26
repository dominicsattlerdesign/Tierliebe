class_name TankData
extends FurnitureData
## Ein Aquarium samt Unterschrank. slot = tank: Es steht immer nur das benutzte im Zimmer.

## Lichte Weite (Breite, Hoehe, Tiefe) in Metern des Wohnzimmers.
@export var inside := Vector3(1.0, 0.6, 0.62)
## Oberkante des Bodenglases ueber dem Zimmerboden.
@export var glass_at := 0.5
## Hier haengt die Lampe hinter der Mitte (Meter), so breit ist sie.
@export var lamp_back := 0.12
@export var lamp_width := 0.72


## Das Wasser im Modell ist nur fuer das Symbol da; im Spiel tritt WaterBody an seine Stelle.
func build() -> Node3D:
	var node := super()
	var water := node.get_node_or_null(^"water")
	if water != null:
		water.free()
	return node
