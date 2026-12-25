class_name OrbitCamera
extends Node3D
## Orbit-Kamera: dreht sich um die eigene Position, zoomt auf dieses Ziel.
##
## Maus: Ziehen (links/Mitte) = drehen, Mausrad = Zoom, C oder Doppelklick = Startansicht.
## Touch: ein Finger = drehen, zwei Finger = Zoom.

@export var start_yaw_deg := 28.0
@export var start_pitch_deg := 10.0
@export var start_distance := 2.9
@export var min_distance := 1.1
@export var max_distance := 6.0
@export var min_pitch_deg := -8.0
@export var max_pitch_deg := 85.0
@export var rotate_speed := 0.35
@export var zoom_step := 1.1
@export var smoothing := 14.0

var _yaw := 0.0
var _pitch := 0.0
var _distance := 0.0
var _touches: Dictionary[int, Vector2] = {}

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	reset_view()
	snap()


func reset_view() -> void:
	# Ganze Umdrehungen behalten, damit die Kamera den kurzen Weg zurueck nimmt
	_yaw = start_yaw_deg + 360.0 * roundf((_yaw - start_yaw_deg) / 360.0)
	_pitch = start_pitch_deg
	_distance = start_distance


## Zielansicht setzen (Grad, Grad, Meter); Grenzen werden eingehalten.
func set_view(yaw_deg: float, pitch_deg: float, distance: float) -> void:
	_yaw = yaw_deg
	_pitch = clampf(pitch_deg, min_pitch_deg, max_pitch_deg)
	_distance = clampf(distance, min_distance, max_distance)


## Sofort zur Zielansicht springen, ohne Glaettung.
func snap() -> void:
	rotation = Vector3(deg_to_rad(-_pitch), deg_to_rad(_yaw), 0.0)
	_camera.position = Vector3(0.0, 0.0, _distance)
	_keep_above_floor()


func _process(delta: float) -> void:
	var t := 1.0 - exp(-smoothing * delta)
	rotation.x = lerpf(rotation.x, deg_to_rad(-_pitch), t)
	rotation.y = lerpf(rotation.y, deg_to_rad(_yaw), t)
	_camera.position.z = lerpf(_camera.position.z, _distance, t)
	_keep_above_floor()


func _keep_above_floor() -> void:
	# Bei flachem Winkel und grossem Abstand nicht unter den Boden tauchen
	var limit := asin(clampf((global_position.y - 0.06) / maxf(_camera.position.z, 0.01), -1.0, 1.0))
	rotation.x = minf(rotation.x, limit)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
	elif event is InputEventScreenDrag:
		_on_touch_drag(event)
	elif event is InputEventMagnifyGesture:
		_zoom(1.0 / event.factor)
	elif event is InputEventPanGesture:
		_zoom(pow(zoom_step, event.delta.y))
	elif event is InputEventKey:
		if event.pressed and not event.echo and event.keycode == KEY_C:
			reset_view()
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		_on_mouse(event)


func _on_mouse(event: InputEventMouse) -> void:
	if event is InputEventMouseMotion:
		if event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE):
			_orbit(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_zoom(1.0 / zoom_step)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom(zoom_step)
			MOUSE_BUTTON_LEFT:
				if event.double_click:
					reset_view()


func _on_touch_drag(event: InputEventScreenDrag) -> void:
	if _touches.size() == 2 and _touches.has(event.index):
		var before := _touch_span()
		_touches[event.index] = event.position
		_zoom(before / maxf(_touch_span(), 1.0))
	else:
		_touches[event.index] = event.position
		if _touches.size() == 1:
			_orbit(event.relative)


func _touch_span() -> float:
	var points := _touches.values()
	return points[0].distance_to(points[1])


func _orbit(relative: Vector2) -> void:
	set_view(_yaw - relative.x * rotate_speed, _pitch + relative.y * rotate_speed, _distance)


func _zoom(factor: float) -> void:
	set_view(_yaw, _pitch, _distance * factor)
