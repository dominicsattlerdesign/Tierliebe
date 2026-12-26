@tool
extends EditorScenePostImport
## Import-Skript fuer Tier-GLBs (im Import-Dock unter "Import Script" eingetragen).
##
## Godot ergaenzt in jeder Animation Spuren fuer alle Knochen, die irgendeine andere
## Animation bewegt. Damit wuerde etwa das Blinzeln den Schwanz anhalten. Hier fliegen
## Spuren raus, die durchgehend der Ruhepose entsprechen; gewollte Posen bleiben.
## Ausserdem wirft nur das groesste Mesh Schatten: Augen, Zaehne und Zunge liegen ohnehin darin.


func _post_import(scene: Node) -> Object:
	for player: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
		for animation_name in player.get_animation_list():
			_strip(player.get_animation(animation_name), player.get_node(player.root_node))
	_only_body_casts_shadow(scene)
	return scene


func _only_body_casts_shadow(scene: Node) -> void:
	var meshes := scene.find_children("*", "MeshInstance3D", true, false)
	var body: MeshInstance3D = null
	for mesh: MeshInstance3D in meshes:
		if body == null or mesh.get_aabb().get_volume() > body.get_aabb().get_volume():
			body = mesh
	for mesh: MeshInstance3D in meshes:
		if mesh != body:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _strip(animation: Animation, root: Node) -> void:
	for track in range(animation.get_track_count() - 1, -1, -1):
		var path := animation.track_get_path(track)
		var skeleton := root.get_node_or_null(NodePath(path.get_concatenated_names())) as Skeleton3D
		if skeleton == null or path.get_subname_count() == 0:
			continue
		var bone := skeleton.find_bone(path.get_subname(0))
		if bone >= 0 and _is_rest(animation, track, skeleton.get_bone_rest(bone)):
			animation.remove_track(track)


func _is_rest(animation: Animation, track: int, rest: Transform3D) -> bool:
	for key in animation.track_get_key_count(track):
		var value: Variant = animation.track_get_key_value(track, key)
		match animation.track_get_type(track):
			Animation.TYPE_POSITION_3D:
				if value.distance_to(rest.origin) > 0.0001:
					return false
			Animation.TYPE_ROTATION_3D:
				if value.angle_to(rest.basis.get_rotation_quaternion()) > 0.002:
					return false
			Animation.TYPE_SCALE_3D:
				if value.distance_to(rest.basis.get_scale()) > 0.0005:
					return false
			_:
				return false
	return true
