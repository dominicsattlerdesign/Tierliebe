class_name CameraView
extends Resource
## Wie FollowCamera einen Lebensraum zeigt. Entfernungen in Metern des Wohnzimmers.

@export var yaw_deg := 24.0
@export var pitch_deg := 27.0
@export var distance := 9.4
@export var min_distance := 2.1
@export var max_distance := 10.5
@export var min_pitch_deg := 7.0
@export var max_pitch_deg := 75.0
## Hoehe, auf die sie schaut.
@export var look_height := 0.42
## Von nahem folgt sie dem Tier auch nach oben und unten (Aquarium).
@export var follow_height := false
## So weit darf man den Blick aus der Mitte schieben.
@export var pan_limit := Vector2(3.8, 3.0)
## Naeher als x folgt sie ganz dem Tier, weiter als y nur noch zum Anteil far_share.
@export var follow_between := Vector2(3.0, 9.0)
@export_range(0.0, 1.0, 0.05) var far_share := 0.45
@export_group("Pflegen und Einrichten")
@export var close_distance := 3.3
@export var close_pitch_deg := 20.0
@export var decorate_distance := 9.5
@export var decorate_pitch_deg := 48.0
## So weit reichen die Schatten; kleiner = feiner.
@export var shadow_distance := 15.0
