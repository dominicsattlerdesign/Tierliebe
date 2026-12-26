class_name FishLook
extends Node
## Glanz der Schuppen und wehende Flossen. Gilt fuer jede Fischart, deren Mesh "..._fins" heisst.

const FIN := preload("res://animals/goldfish/fin.gdshader")

@export var life: IdleLife
@export var body: MeshInstance3D
@export var fins: MeshInstance3D
## Wie weit die Flossenraender wehen (Meter) und wie schnell in Ruhe.
@export var flutter := 0.020
@export var flutter_speed := 3.4

var _fin := ShaderMaterial.new()


func _ready() -> void:
	var source := fins.mesh.surface_get_material(0) as BaseMaterial3D
	_fin.shader = FIN
	_fin.set_shader_parameter(&"albedo", source.albedo_texture)
	_fin.set_shader_parameter(&"amount", flutter)
	_fin.set_shader_parameter(&"speed", flutter_speed)
	fins.set_surface_override_material(0, _fin)
	fins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in body.mesh.get_surface_count():
		var scales := body.mesh.surface_get_material(i) as StandardMaterial3D
		if scales.resource_name.ends_with("_body"):
			scales = scales.duplicate()
			scales.metallic_specular = 0.55
			scales.clearcoat_enabled = true
			scales.clearcoat = 0.45
			scales.clearcoat_roughness = 0.28
			scales.rim_enabled = true
			scales.rim = 0.15
			scales.rim_tint = 0.6
			body.set_surface_override_material(i, scales)
