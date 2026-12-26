class_name Mood
extends Resource
## Eine Stimmung: Pose aus dem GLB plus Gesichtsformen und Schwanzwedeln. Gespielt wird sie von MoodLayer.

@export var name: StringName
## Animation mit der stehenden Pose (Lider, Mund, Ohren, Blick, Schwanz).
@export var pose: StringName
## Formschluessel und ihre Staerke, z. B. {&"mouth_smile": 1.0}.
@export var shapes: Dictionary[StringName, float] = {}
## Wedeln: Ausschlag je Schwanzglied in Grad und Schlaege pro Sekunde.
@export_range(0.0, 20.0, 0.5) var wag_degrees := 0.0
@export_range(0.0, 6.0, 0.1) var wag_speed := 3.0
## Kopf schief legen, in Grad; die Seite wechselt ab und zu.
@export_range(0.0, 30.0, 0.5) var head_tilt := 0.0
## Eigene Dauer des Wechsels in diese Stimmung; 0 = die von MoodLayer.
@export_range(0.0, 3.0, 0.01) var blend_time := 0.0
## Wird schlaefrig: der Kopf sackt um so viele Grad ab, die Lider fallen zu, dann schreckt es wieder hoch.
@export_range(0.0, 30.0, 0.5) var doze := 0.0
## Zittern des Kopfes in Grad.
@export_range(0.0, 5.0, 0.1) var tremble := 0.0
## Kopf wegdrehen, in Grad; ab und zu schielt das Tier kurz zurueck.
@export_range(0.0, 60.0, 1.0) var look_away := 0.0
## Fell straeuben, 0 bis 1.
@export_range(0.0, 1.0, 0.05) var bristle := 0.0
## Mundgeste, mit der die Stimmung beginnt, z. B. &"yawn"; leer = keine.
@export var opening_gesture: StringName
