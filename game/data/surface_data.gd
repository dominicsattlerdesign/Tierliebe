class_name SurfaceData
extends ItemData
## Tapete oder Bodenbelag. slot ist wallpaper oder floor; die Flaechen selbst baut SurfaceMaker.

enum Pattern { PLAIN, STRIPES, DOTS, HEARTS, STARS, PAWS, LEAVES, PLANKS, PARQUET, TILES, CARPET }

@export var pattern := Pattern.PLAIN
## Tapete: Grund, danach Musterfarben. Boden: die Farben, die sich abwechseln.
@export var colors: Array[Color] = [Color.WHITE]
## Nur Tapete: Farbe der Holztaefelung darunter.
@export var panel_color := Color("fbf3e6")


func is_floor() -> bool:
	return slot == &"floor"
