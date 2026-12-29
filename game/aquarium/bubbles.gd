class_name Bubbles
extends MultiMeshInstance3D
## Alle Luftblasen des Aquariums in einem einzigen Zeichenaufruf. Sie steigen schlaengelnd auf und platzen oben.

const MOST := 90
const CLEAR := Color(0.78, 0.93, 1.0, 0.0)
## Blasen zum Spielen schimmern bunt.
const BRIGHT: Array[Color] = [Color(1.0, 0.72, 0.86, 0.7), Color(0.66, 0.9, 1.0, 0.7), Color(1.0, 0.9, 0.62, 0.7), Color(0.78, 0.76, 1.0, 0.7), Color(0.7, 1.0, 0.84, 0.7)]

## Hoehe der Wasseroberflaeche.
var surface := 2.7

## je Blase: Ort, Groesse, Takt, Alter
var _at: PackedVector3Array = []
var _size: PackedFloat32Array = []
var _beat: PackedFloat32Array = []
var _age: PackedFloat32Array = []
## Eigenes Steigen in Metern je Sekunde; 0 = je nach Groesse. Nur solche sind zum Spielen und lassen sich zerplatzen.
var _slow: PackedFloat32Array = []
## Bleibt gleich, solange es die Blase gibt.
var _name: PackedInt32Array = []
var _named := 0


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
	multimesh.use_colors = true
	multimesh.mesh = ball
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-8, -1, -8), Vector3(16, 8, 16))


func blow(from: Vector3, count := 1, spread := 0.05, size := 0.07, slow := 0.0) -> void:
	for i in count:
		if _at.size() >= MOST:
			return
		_at.append(from + Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * spread)
		_size.append(size * randf_range(0.6, 1.35))
		_beat.append(randf() * TAU)
		_age.append(0.0)
		_slow.append(slow)
		_named += 1
		_name.append(_named)


func count() -> int:
	return _at.size()


## Die naechste Blase zum Spielen, die noch nicht zu hoch ist; -1 = keine.
func to_play(near: Vector3, highest: float) -> int:
	var best := -1
	var least := INF
	for i in _at.size():
		if _slow[i] > 0.0 and _age[i] > 0.4 and _at[i].y < highest and _at[i].distance_to(near) < least:
			least = _at[i].distance_to(near)
			best = _name[i]
	return best


## Wo diese Blase in so vielen Sekunden ist; INF = es gibt sie nicht mehr.
func where(which: int, later := 0.0) -> Vector3:
	var i := _name.find(which)
	return _at[i] + Vector3.UP * _slow[i] * later if i >= 0 else Vector3.INF


## Sie zerplatzt in lauter kleine.
func pop(which: int) -> bool:
	var i := _name.find(which)
	if i < 0:
		return false
	var at := _at[i]
	_forget(i)
	blow(at, 7, 0.13, 0.05)
	return true


func _forget(i: int) -> void:
	for list: Variant in [_at, _size, _beat, _age, _slow, _name]:
		list.remove_at(i)


func _process(delta: float) -> void:
	for i in range(_at.size() - 1, -1, -1):
		_age[i] += delta
		var sway := sin(_age[i] * 5.0 + _beat[i]) * 0.22
		_at[i] += Vector3(sway * cos(_beat[i]), _slow[i] if _slow[i] > 0.0 else 0.55 + _size[i] * 5.0, sway * sin(_beat[i])) * delta * minf(_age[i] * 3.0 + 0.2, 1.0)
		if _at[i].y > surface:
			_forget(i)
	multimesh.visible_instance_count = _at.size()
	for i in _at.size():
		var wobble := 1.0 + 0.09 * sin(_age[i] * 11.0 + _beat[i])
		var grown := _size[i] * minf(_age[i] * 6.0, 1.0)
		multimesh.set_instance_color(i, BRIGHT[_name[i] % BRIGHT.size()] if _slow[i] > 0.0 else CLEAR)
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(grown * wobble, grown / wobble, grown * wobble)), _at[i]))
