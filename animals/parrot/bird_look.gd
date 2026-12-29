class_name BirdLook
extends Node
## Weicher Lichtsaum auf dem Gefieder und glaenzender Schnabel. Gilt fuer jede Vogelart mit denselben Materialnamen.

@export var skeleton: Skeleton3D


func _ready() -> void:
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var look := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if look == null:
				continue
			var plumes := look.resource_name.ends_with("_feather")
			if plumes or look.resource_name.ends_with("_body"):
				look = look.duplicate()
				look.metallic_specular = 0.35
				look.rim_enabled = true
				look.rim = 0.35
				look.rim_tint = 0.75
				if plumes:
					# Duenne Federn lassen etwas Licht durch
					look.backlight_enabled = true
					look.backlight = Color(0.22, 0.18, 0.14)
					mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				mesh.set_surface_override_material(i, look)
