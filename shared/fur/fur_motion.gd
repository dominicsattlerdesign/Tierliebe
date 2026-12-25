class_name FurMotion
extends Node
## Laesst Shell-Fell nachschwingen: Einige Messpunkte am Skelett ziehen das Fell in ihrer Umgebung wie an
## einer weichen Feder hinter sich her, dazu kommt Wind.
##
## Kennt keine Spiellogik. Geschrieben werden nur Instanz-Parameter des Fell-Shaders, einmal je Mesh und Bild,
## egal wie viele Schichten es hat. Ohne diesen Node steht das Fell still.

const MAX_POINTS := 6
## Schneller bewegt sich kein Koerperteil; darueber wurde das Tier versetzt.
const TELEPORT_SPEED := 12.0

@export var skeleton: Skeleton3D
@export var meshes: Array[MeshInstance3D] = []
## Messpunkte: Knochen -> Ort in der Ruhepose (xyz, Modellraum) und Reichweite (w) in Metern.
@export var points: Dictionary[StringName, Vector4] = {}
## Wind in m/s, Weltachsen. Er kommt in Boeen.
@export var wind := Vector3(0.3, 0.0, 0.15)
## Wie weit sich langes Fell bei 1 m/s neigt.
@export_range(0.0, 3.0, 0.05) var softness := 1.5
## Schwingungen pro Sekunde und wie schnell sie abklingen (1 = gar kein Nachschwingen).
@export_range(0.5, 6.0, 0.1) var frequency := 2.2
@export_range(0.05, 1.0, 0.05) var damping := 0.4
@export_range(0.1, 4.0, 0.1) var max_bend := 2.4
@export var active := true:
	set(value):
		active = value
		set_process(value)
		if not value:
			_write(true)

## Fahrt in m/s (Weltachsen), wenn das Tier nur auf der Stelle laeuft, etwa in der Testszene.
var travel := Vector3.ZERO

var _bones: PackedInt32Array = []
var _local: PackedVector3Array = []
var _places: PackedVector3Array = []
var _last: PackedVector3Array = []
var _bend: PackedVector3Array = []
var _speed: PackedVector3Array = []
var _time := 0.0


func _ready() -> void:
	if points.size() > MAX_POINTS:
		push_warning("FurMotion: hoechstens %d Messpunkte." % MAX_POINTS)
	for bone_name: StringName in points.keys().slice(0, MAX_POINTS):
		var bone := skeleton.find_bone(bone_name)
		if bone < 0:
			push_warning("FurMotion: Knochen '%s' fehlt." % bone_name)
			continue
		var point := points[bone_name]
		for mesh in meshes:
			mesh.set_instance_shader_parameter("sway_point_%d" % _bones.size(), point)
		_bones.append(bone)
		_local.append(skeleton.get_bone_global_rest(bone).affine_inverse() * Vector3(point.x, point.y, point.z))
		_bend.append(Vector3.ZERO)
		_speed.append(Vector3.ZERO)
	# Nur hier ist die fertige Pose samt Stimmung und Wedeln sichtbar
	skeleton.skeleton_updated.connect(_measure)
	set_process(active)


## Wie stark das Fell an einem Messpunkt gerade geneigt ist (Weltachsen).
func bend_at(bone_name: StringName) -> Vector3:
	var index := _bones.find(skeleton.find_bone(bone_name))
	return _bend[index] if index >= 0 else Vector3.ZERO


func _measure() -> void:
	_places.resize(_bones.size())
	for i in _bones.size():
		_places[i] = skeleton.global_transform * (skeleton.get_bone_global_pose(_bones[i]) * _local[i])


func _process(delta: float) -> void:
	if _places.is_empty() or delta <= 0.0:
		return
	_time += delta
	if _last.is_empty():
		_last = _places.duplicate()
	var gust := 0.65 + 0.25 * sin(_time * 0.9) + 0.20 * sin(_time * 2.3 + 1.0)
	for i in _bones.size():
		var velocity := (_places[i] - _last[i]) / delta
		_last[i] = _places[i]
		if velocity.length() > TELEPORT_SPEED:
			velocity = Vector3.ZERO
		var goal := ((wind * gust - velocity - travel) * softness).limit_length(max_bend)
		_swing(i, goal, delta)
	_write(false)


## Gedaempfte Feder in kleinen Schritten, damit sie auch bei wenig Bildern pro Sekunde ruhig bleibt.
func _swing(i: int, goal: Vector3, delta: float) -> void:
	var steps := ceili(minf(delta, 0.1) / 0.01)
	var dt := minf(delta, 0.1) / steps
	var pull := TAU * frequency
	for step in steps:
		_speed[i] += ((goal - _bend[i]) * pull * pull - _speed[i] * 2.0 * damping * pull) * dt
		_bend[i] += _speed[i] * dt
	_bend[i] = _bend[i].limit_length(max_bend * 1.15)


func _write(still: bool) -> void:
	for mesh in meshes:
		for i in _bones.size():
			mesh.set_instance_shader_parameter("sway_%d" % i, Vector3.ZERO if still else _bend[i])
		mesh.set_instance_shader_parameter("sway_wind", Vector4(0, 0, 0, _time) if still \
				else Vector4(wind.x, wind.y, wind.z, _time))
