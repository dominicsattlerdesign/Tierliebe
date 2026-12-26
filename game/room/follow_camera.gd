class_name FollowCamera
extends Node3D
## Kamera, die dem Tier ruhig folgt. Drehen, zoomen und umsehen; beim Pflegen kommt sie von selbst naeher.

@export var start_yaw_deg := 24.0
@export var start_pitch_deg := 27.0
@export var start_distance := 9.4
@export var min_distance := 2.1
@export var max_distance := 10.5
@export var min_pitch_deg := 7.0
@export var max_pitch_deg := 75.0
@export var rotate_speed := 0.3
@export var smoothing := 6.0
## Hoehe, auf die sie schaut.
@export var look_height := 0.42
## So weit darf man den Blick vom Tier wegschieben.
@export var room_limit := Vector2(3.8, 3.0)

var target: Node3D
## Umsehen: Der Blick bleibt, wo er ist, statt dem Tier zu folgen.
var free := false

var _yaw := 0.0
var _pitch := 0.0
var _distance := 0.0
var _focus := Vector3.ZERO
## Ansicht vor dem Heranfahren.
var _before: Array = []

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	reset_view()
	snap()


func reset_view() -> void:
	_yaw = start_yaw_deg + 360.0 * roundf((_yaw - start_yaw_deg) / 360.0)
	_pitch = start_pitch_deg
	_distance = start_distance
	free = false


func set_view(yaw_deg: float, pitch_deg: float, distance: float) -> void:
	_yaw = yaw_deg
	_pitch = clampf(pitch_deg, min_pitch_deg, max_pitch_deg)
	_distance = clampf(distance, min_distance, max_distance)


func snap() -> void:
	_focus = _wanted_focus()
	position = _focus
	rotation = Vector3(deg_to_rad(-_pitch), deg_to_rad(_yaw), 0.0)
	camera.position = Vector3(0.0, 0.0, _distance)


## Faehrt zum Pflegen heran und mit false wieder zurueck.
func set_close(close: bool) -> void:
	if close and _before.is_empty():
		_before = [_pitch, _distance]
		free = false
		_distance = minf(_distance, 3.3)
		_pitch = minf(_pitch, 20.0)
	elif not close and not _before.is_empty():
		_pitch = _before[0]
		_distance = _before[1]
		_before = []


func orbit(relative: Vector2) -> void:
	set_view(_yaw - relative.x * rotate_speed, _pitch + relative.y * rotate_speed, _distance)


func zoom(factor: float) -> void:
	set_view(_yaw, _pitch, _distance * factor)


## Verschiebt den Blick durch den Raum (Bildpunkte).
func pan(relative: Vector2) -> void:
	free = true
	var scale_now := camera.position.z * 0.0011
	var side := Vector3(basis.x.x, 0, basis.x.z).normalized()
	var ahead := Vector3.UP.cross(side).normalized()
	_focus += (ahead * relative.y - side * relative.x) * scale_now
	_focus.x = clampf(_focus.x, -room_limit.x, room_limit.x)
	_focus.z = clampf(_focus.z, -room_limit.y, room_limit.y)


func _wanted_focus() -> Vector3:
	if target == null:
		return Vector3(0, look_height, 0)
	# Weit weg bleibt der Raum in der Mitte, nah dran das Tier
	var share := remap(clampf(_distance, 3.0, 9.0), 3.0, 9.0, 1.0, 0.45)
	return Vector3(target.global_position.x * share, look_height, target.global_position.z * share)


func _process(delta: float) -> void:
	var t := 1.0 - exp(-smoothing * delta)
	if not free:
		_focus = _wanted_focus()
	position = position.lerp(_focus, t * 0.6)
	rotation.x = lerpf(rotation.x, deg_to_rad(-_pitch), t)
	rotation.y = lerpf(rotation.y, deg_to_rad(_yaw), t)
	camera.position.z = lerpf(camera.position.z, _distance, t)
