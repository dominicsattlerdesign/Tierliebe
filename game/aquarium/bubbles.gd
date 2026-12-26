class_name Bubbles
extends MultiMeshInstance3D
## Alle Luftblasen des Aquariums in einem einzigen Zeichenaufruf. Sie steigen schlaengelnd auf und platzen oben.

const MOST := 90

## Hoehe der Wasseroberflaeche.
var surface := 2.7

## je Blase: Ort, Groesse, Takt, Alter
var _at: PackedVector3Array = []
var _size: PackedFloat32Array = []
var _beat: PackedFloat32Array = []
var _age: PackedFloat32Array = []


func _ready() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 10
	ball.rings = 6
	var look := ShaderMaterial.new()
	look.shader = preload("res://game/aquarium/bubble.gdshader")
	look.render_priority = 1
	ball.material = look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = ball
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-8, -1, -8), Vector3(16, 8, 16))


func blow(from: Vector3, count := 1, spread := 0.05, size := 0.07) -> void:
	for i in count:
		if _at.size() >= MOST:
			return
		_at.append(from + Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * spread)
		_size.append(size * randf_range(0.6, 1.35))
		_beat.append(randf() * TAU)
		_age.append(0.0)


func count() -> int:
	return _at.size()


func _process(delta: float) -> void:
	for i in range(_at.size() - 1, -1, -1):
		_age[i] += delta
		var sway := sin(_age[i] * 5.0 + _beat[i]) * 0.22
		_at[i] += Vector3(sway * cos(_beat[i]), 0.55 + _size[i] * 5.0, sway * sin(_beat[i])) * delta * minf(_age[i] * 3.0 + 0.2, 1.0)
		if _at[i].y > surface:
			_at.remove_at(i)
			_size.remove_at(i)
			_beat.remove_at(i)
			_age.remove_at(i)
	multimesh.visible_instance_count = _at.size()
	for i in _at.size():
		var wobble := 1.0 + 0.09 * sin(_age[i] * 11.0 + _beat[i])
		var grown := _size[i] * minf(_age[i] * 6.0, 1.0)
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(grown * wobble, grown / wobble, grown * wobble)), _at[i]))
