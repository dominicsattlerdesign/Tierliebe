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
