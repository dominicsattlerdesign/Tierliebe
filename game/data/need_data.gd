class_name NeedData
extends Resource
## Beschreibt ein Beduerfnis. Der Wert laeuft von 0 bis 100, und 100 ist immer gut: satt, wach, sauber ...

@export var id: StringName
@export var title := ""
@export var icon: Texture2D
@export var color := Color.WHITE
@export_range(0.0, 100.0) var start := 80.0
## Spielzeit in Minuten, bis ein voller Wert leer waere.
@export_range(5.0, 600.0) var minutes_to_empty := 80.0
## Darunter zeigt das Tier, dass ihm etwas fehlt.
@export_range(0.0, 100.0) var low_below := 35.0
