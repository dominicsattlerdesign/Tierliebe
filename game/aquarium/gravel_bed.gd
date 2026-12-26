class_name GravelBed
extends Node3D
## Bodengrund in jeder Beckengroesse: ein flacher Block mit Steinchen-Textur und darauf lose, echte Steinchen.

const THICK := 0.25
## Lose Steinchen je Quadratmeter.
const LOOSE := 18.0

var _block := MeshInstance3D.new()
var _loose := MultiMeshInstance3D.new()
var _look := ShaderMaterial.new()
var _stone := StandardMaterial3D.new()


func _init() -> void:
	_look.shader = preload("res://game/aquarium/gravel.gdshader")
	_look.set_shader_parameter(&"stones", preload("res://game/aquarium/gravel.png"))
	_look.set_shader_parameter(&"picks", preload("res://game/aquarium/gravel.png"))
	_look.set_shader_parameter(&"caustics", preload("res://game/aquarium/caustics.png"))
	_stone.vertex_color_use_as_albedo = true
	_stone.vertex_color_is_srgb = true
	_stone.roughness = 0.6
	_stone.metallic_specular = 0.35
	add_child(_block)
	add_child(_loose)
	_block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_loose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func lay(item: GravelData, size: Vector2) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(size.x, THICK, size.y)
	box.material = _look
	_block.mesh = box
	_block.position.y = -THICK / 2.0
	for i in 4:
		_look.set_shader_parameter(["tone_a", "tone_b", "tone_c", "tone_d"][i], item.colors[i])
	_look.set_shader_parameter(&"sand", 1.0 if item.sand else 0.0)
	var stones := MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.use_colors = true
	stones.mesh = PropLook.meshes((preload("res://game/models/aquarium/pebble.glb") as PackedScene).instantiate())[0].mesh
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	stones.instance_count = roundi(size.x * size.y * LOOSE * (0.12 if item.sand else 1.0))
	for i in stones.instance_count:
		var wide := dice.randf_range(0.12, 0.24)
		var turn := Basis.from_euler(Vector3(dice.randf_range(-0.4, 0.4), dice.randf() * TAU, dice.randf_range(-0.4, 0.4))).scaled(Vector3.ONE * wide)
		var at := Vector3(dice.randf_range(-0.5, 0.5) * (size.x - wide), wide * dice.randf_range(-0.12, 0.10), dice.randf_range(-0.5, 0.5) * (size.y - wide))
		stones.set_instance_transform(i, Transform3D(turn, at))
		stones.set_instance_color(i, item.colors[dice.randi() % 4] * dice.randf_range(0.88, 1.05) * Color(0.85, 0.85, 0.85))
	_loose.multimesh = stones
	_loose.material_override = _stone


func show_dirt(dirt: float) -> void:
	_look.set_shader_parameter(&"dirt", dirt)
	_stone.albedo_color = Color.WHITE.lerp(Color(0.78, 0.78, 0.6), dirt)


func show_light(light: Color, shimmer: float) -> void:
	_look.set_shader_parameter(&"light", light)
	_look.set_shader_parameter(&"shimmer", shimmer)
