class_name FollowCamera
extends Node3D
## Kamera, die dem Tier ruhig folgt. Drehen, zoomen und umsehen; beim Pflegen kommt sie von selbst naeher.
## enter() gleitet zu einem Gehege, leave() zurueck zur Ansicht von vorher.

## Ansicht des Wohnzimmers.
@export var room_view: CameraView
@export var rotate_speed := 0.3
@export var smoothing := 6.0
## So lange dauert das Gleiten zu einem Gehege und zurueck.
@export var glide_seconds := 1.3

var target: Node3D
## Welche Ansicht gerade gilt; Knoten, um den sie kreist (null = Zimmermitte).
var view: CameraView
var center: Node3D
## Umsehen: Der Blick bleibt, wo er ist, statt dem Tier zu folgen.
var free := false
## Solange das Kind ein Spielzeug fuehrt, folgt die Kamera dem Tier nicht; sie bleibt genau stehen.
var still := false:
	set(value):
		still = value
		if still and not is_gliding():
			_focus = position

var _yaw := 0.0
var _pitch := 0.0
var _distance := 0.0
var _focus := Vector3.ZERO
## Ansicht vor dem Heranfahren.
var _before: Array = []
## Ansicht des Zimmers, solange man bei einem Gehege ist.
var _outside: Array = []
## 0 = gerade losgefahren, 1 = angekommen.
var _glide := 1.0
var _glide_from: Array = []

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	view = room_view if room_view != null else CameraView.new()
	room_view = view
	reset_view()
	snap()


func reset_view() -> void:
	_yaw = _near_turn(_start_yaw())
	_pitch = view.pitch_deg
	_distance = view.distance
	free = false


func _start_yaw() -> float:
	return view.yaw_deg + (rad_to_deg(center.global_rotation.y) if center != null else 0.0)


## Derselbe Winkel, aber ohne unnoetige ganze Drehung dorthin.
func _near_turn(degrees: float) -> float:
	return degrees + 360.0 * roundf((_yaw - degrees) / 360.0)


## Gleitet zu einem Gehege und nimmt es in die Mitte.
func enter(home: PetHome) -> void:
	set_close(false)
	if _outside.is_empty():
		_outside = [_yaw, _pitch, _distance, free, _focus, target]
	center = home
	target = home.pet.model
	view = home.view()
	reset_view()
	_start_glide()


## Zurueck zur Ansicht vor enter().
func leave() -> void:
	if _outside.is_empty():
		return
	set_close(false)
	center = null
	view = room_view
	_yaw = _near_turn(_outside[0])
	_pitch = _outside[1]
	_distance = _outside[2]
	free = _outside[3]
	_focus = _outside[4]
	target = _outside[5]
	_outside = []
	_start_glide()


## Zeigt zwei Orte zugleich, bis reset_view() kommt.
func show_both(one: Vector3, two: Vector3) -> void:
	set_close(false)
	var middle := (one + two) / 2.0
	_focus = Vector3(clampf(middle.x, -view.pan_limit.x, view.pan_limit.x), middle.y, clampf(middle.z, -view.pan_limit.y, view.pan_limit.y))
	set_view(_near_turn(_start_yaw()), 15.0, maxf(one.distance_to(two) * 1.15 + 2.4, 3.6))
	free = true
	_start_glide()


func is_gliding() -> bool:
	return _glide < 1.0


func _start_glide() -> void:
	_glide = 0.0
	_glide_from = [position, rotation.x, rotation.y, camera.position.z]


## Ansicht zum Einrichten: von schraeg oben, alles im Bild.
func show_decorating() -> void:
	set_view(_near_turn(_start_yaw()), view.decorate_pitch_deg, view.decorate_distance)
	free = false


func set_view(yaw_deg: float, pitch_deg: float, distance: float) -> void:
	_yaw = yaw_deg
	_pitch = clampf(pitch_deg, view.min_pitch_deg, view.max_pitch_deg)
	_distance = clampf(distance, view.min_distance, view.max_distance)


func snap() -> void:
	_glide = 1.0
	_focus = _wanted_focus()
	position = _focus
	rotation = Vector3(deg_to_rad(-_pitch), deg_to_rad(_yaw), 0.0)
	camera.position = Vector3(0.0, 0.0, _distance)


## Faehrt zum Pflegen heran und mit false wieder zurueck.
func set_close(close: bool) -> void:
	if close and _before.is_empty():
		_before = [_pitch, _distance]
		free = false
		_distance = minf(_distance, view.close_distance)
		_pitch = minf(_pitch, view.close_pitch_deg)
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
	var middle := center.global_position if center != null else Vector3.ZERO
	_focus.x = clampf(_focus.x, middle.x - view.pan_limit.x, middle.x + view.pan_limit.x)
	_focus.z = clampf(_focus.z, middle.z - view.pan_limit.y, middle.z + view.pan_limit.y)


func _wanted_focus() -> Vector3:
	var middle := center.global_position if center != null else Vector3.ZERO
	var focus := middle
	var height := view.look_height
	if target != null:
		# Weit weg bleibt der Raum in der Mitte, nah dran das Tier
		var near := view.follow_between.x
		var far := view.follow_between.y
		var share := remap(clampf(_distance, near, far), near, far, 1.0, view.far_share)
		focus = middle.lerp(target.global_position, share)
		if view.follow_height:
			height = lerpf(height, target.global_position.y - middle.y, share)
	return Vector3(focus.x, middle.y + height, focus.z)


func _process(delta: float) -> void:
	var t := 1.0 - exp(-smoothing * delta)
	if not free and (not still or is_gliding()):
		_focus = _wanted_focus()
	if _glide < 1.0:
		# Sanft anfahren und sanft ankommen, auch wenn das Ziel sich dabei noch bewegt
		_glide = minf(_glide + delta / glide_seconds, 1.0)
		var k := smoothstep(0.0, 1.0, _glide)
		position = (_glide_from[0] as Vector3).lerp(_focus, k)
		rotation.x = lerpf(_glide_from[1], deg_to_rad(-_pitch), k)
		rotation.y = lerpf(_glide_from[2], deg_to_rad(_yaw), k)
		camera.position.z = lerpf(_glide_from[3], _distance, k)
		return
	position = position.lerp(_focus, t * 0.6)
	rotation.x = lerpf(rotation.x, deg_to_rad(-_pitch), t)
	rotation.y = lerpf(rotation.y, deg_to_rad(_yaw), t)
	camera.position.z = lerpf(camera.position.z, _distance, t)
