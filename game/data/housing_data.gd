class_name HousingData
extends FurnitureData
## Ein Zuhause in mehreren Groessen, etwa Aquarium oder Voliere. slot = tank oder aviary: Es steht immer nur das
## benutzte im Zimmer.

## Lichte Weite (Breite, Hoehe, Tiefe) in Metern des Wohnzimmers.
@export var inside := Vector3(1.0, 0.6, 0.62)
## Innenboden (beim Aquarium die Oberkante des Bodenglases) ueber dem Zimmerboden.
@export var glass_at := 0.5


## Von vorn schaut das Kind hinein.
func use_points() -> Array[Vector2]:
	return [Vector2(0, footprint.y / 2.0 + 0.4)]
