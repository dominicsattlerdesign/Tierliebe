class_name RoomEffects
extends Node3D
## Orte in den Koordinaten des Zuhauses. Aufsteigende Herzen, Sterne und Schaum aus denselben Modellen wie die Symbole.

const MODELS: Dictionary[StringName, PackedScene] = {
	&"heart": preload("res://game/models/items/heart.glb"),
	&"star": preload("res://game/models/items/star.glb"),
	&"foam": preload("res://game/models/items/foam.glb"),
}
const MOST := 40


func sparkle(kind: StringName, at: Vector3, count := 1) -> void:
	for i in count:
		if get_child_count() >= MOST:
			return
		var piece := PropLook.create(MODELS[kind])
		for mesh in PropLook.meshes(piece):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
		var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (0.04 if count == 1 else 0.28)
		piece.position = at + side * 0.4
		piece.scale = Vector3.ONE * 0.01
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			piece.rotation.y = camera.global_rotation.y - global_rotation.y + randf_range(-0.35, 0.35)
		var foam := kind == &"foam"
		var size := randf_range(0.7, 1.1)
		var life := 4.5 if foam else 1.5
		var tween := piece.create_tween()
		tween.tween_property(piece, "scale", Vector3.ONE * size, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(i * 0.05)
		tween.parallel().tween_property(piece, "position", at + side + Vector3.UP * (0.05 if foam else 0.55), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tween.tween_property(piece, "scale", Vector3.ONE * 0.01, 0.3)
		tween.tween_callback(piece.queue_free)
