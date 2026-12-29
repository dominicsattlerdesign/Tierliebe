class_name LeadTrail
extends Node3D
## Leuchtende Hufspuren zeigen den Weg beim Fuehren; was hinter dem Tier liegt, verschwindet. An den Stationen schwebt
## ein goldenes Hufeisen.

const SPACING := 0.62
const ASIDE := 0.13
const HIGH := 0.95

var path: WalkPath

var _prints := MultiMeshInstance3D.new()
var _signs: Array[Node3D] = []
var _clock := 0.0
var _glow: StandardMaterial3D


func _init(new_path: WalkPath, stations: Array) -> void:
	name = "LeadTrail"
	path = new_path
	var model := PropLook.create(preload("res://game/models/items/pony_hoofprint.glb"))
	var mesh := PropLook.meshes(model)[0]
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh.mesh
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.70, 0.10)
	var count := floori(path.length / SPACING)
	many.instance_count = count
	for i in count:
		# Vom Ende her: So lassen sich die ersten einfach weglassen
		var meters := path.length - (i + 0.5) * SPACING
		var ahead := path.way(meters)
		var spot := path.at(meters) + ahead.orthogonal() * ASIDE * (1.0 if i % 2 == 0 else -1.0)
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(ahead.x, ahead.y)).scaled(Vector3.ONE * 1.2), Vector3(spot.x, Garden.height_at(spot) + 0.015, spot.y)))
	_prints.multimesh = many
	_prints.material_override = glow
	_prints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_prints)
	_glow = glow
	for share: float in stations:
		var at := path.at(path.length * share)
		var shoe := MeshInstance3D.new()
		shoe.mesh = mesh.mesh
		shoe.material_override = glow
		shoe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shoe.scale = Vector3.ONE * 1.7
		var holder := Node3D.new()
		holder.position = Vector3(at.x, Garden.height_at(at) + HIGH, at.y)
		# Aufrecht statt flach am Boden
		shoe.rotation.x = PI / 2
		holder.add_child(shoe)
		add_child(holder)
		_signs.append(holder)
	model.free()


func show_from(meters: float) -> void:
	_prints.multimesh.visible_instance_count = clampi(ceili((path.length - meters) / SPACING - 0.5), 0, _prints.multimesh.instance_count)


## Diese Station ist erreicht.
func reach(station: int) -> void:
	var shoe := _signs[station]
	var tween := shoe.create_tween()
	tween.tween_property(shoe, ^"scale", Vector3.ONE * 1.5, 0.15)
	tween.tween_property(shoe, ^"scale", Vector3.ONE * 0.01, 0.35)
	tween.tween_callback(shoe.hide)


func _process(delta: float) -> void:
	_clock += delta
	# Sie glimmen sanft auf und ab
	_glow.albedo_color = Color(1.0, 0.70, 0.10).lerp(Color(1.0, 0.86, 0.38), 0.5 + 0.5 * sin(_clock * 3.0))
	for i in _signs.size():
		_signs[i].rotation.y = _clock * 1.6 + i
		(_signs[i].get_child(0) as Node3D).position.y = 0.05 * sin(_clock * 2.4 + i)
