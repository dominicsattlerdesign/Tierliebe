class_name PropLook
## Gemeinsame Materialien aller Moebel und Gegenstaende, eins je Materialart.
##
## Die GLBs aus blender_src/props bringen ihre Farben in den Eckpunkten mit und nennen ihre Materialien nach der
## Art (wood, fabric, plush, ceramic, metal, glass, pane, plain, leaf, foliage, glow). Wer hier etwas aendert, aendert alle Dinge im Raum.

const STRUCTURE := "res://game/models/structure/%s.png"

## Der Fuchs ist das Hellste im Raum: Alle Dinge sind etwas gedaempft, damit sein weisses Fell leuchtet.
const CALM := Color(0.74, 0.725, 0.71)

static var _materials: Dictionary[StringName, Material] = {}


## Erzeugt das Modell mit den gemeinsamen Materialien.
static func create(model: PackedScene) -> Node3D:
	var node := model.instantiate() as Node3D
	for mesh in meshes(node):
		for i in mesh.mesh.get_surface_count():
			var kind := mesh.mesh.surface_get_material(i).resource_name
			mesh.set_surface_override_material(i, material(kind))
			if kind == "glass" and mesh.mesh.get_surface_count() == 1:
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func meshes(node: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		found.append(node)
	for child in node.get_children():
		found.append_array(meshes(child))
	return found


## Umgebender Quader in den Koordinaten des Knotens.
static func bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh in meshes(node):
		var to_node := Transform3D.IDENTITY
		var step: Node = mesh
		while step != node:
			to_node = (step as Node3D).transform * to_node
			step = step.get_parent()
		var part := to_node * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


static func material(kind: StringName) -> Material:
	if _materials.has(kind):
		return _materials[kind]
	if kind == &"leaf":
		var leaf := ShaderMaterial.new()
		leaf.resource_name = kind
		leaf.shader = preload("res://game/props/leaf.gdshader")
		_materials[kind] = leaf
		return leaf
	var m := StandardMaterial3D.new()
	m.resource_name = kind
	m.vertex_color_use_as_albedo = true
	m.albedo_color = CALM
	m.metallic_specular = 0.4
	match kind:
		&"wood":
			_structure(m, "wood", 0.0, 1.1)
			m.roughness = 0.55
		&"fabric":
			_structure(m, "fabric", 0.6, 2.4)
			m.roughness = 0.95
			m.metallic_specular = 0.2
			_soft_edge(m, 0.25)
		&"plush":
			_structure(m, "plush", 0.8, 2.6)
			m.roughness = 1.0
			m.metallic_specular = 0.1
			_soft_edge(m, 0.45)
		&"ceramic":
			m.roughness = 0.22
			m.metallic_specular = 0.5
		&"metal":
			m.roughness = 0.3
			m.metallic = 0.4
			m.metallic_specular = 0.6
		&"glass":
			m.roughness = 0.06
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic_specular = 0.7
		&"pane":
			# Grosse Scheiben: fast ohne Spiegelung, sonst liegt ein grauer Schleier ueber dem Tier dahinter
			m.roughness = 0.3
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic_specular = 0.05
		&"foliage":
			# Blaetter an Land: duenn, von beiden Seiten zu sehen, und sie wiegen sich nicht wie im Wasser
			m.roughness = 0.6
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.backlight_enabled = true
			m.backlight = Color(0.16, 0.2, 0.08)
		&"glow":
			# Lampen leuchten in ihrer eigenen Farbe
			m.albedo_color = Color.WHITE
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_:
			m.roughness = 0.6
	_materials[kind] = m
	return m


static func _structure(m: StandardMaterial3D, texture: String, depth: float, tiles_per_meter: float) -> void:
	m.albedo_texture = load(STRUCTURE % texture)
	m.uv1_scale = Vector3.ONE * tiles_per_meter
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if depth > 0.0:
		m.normal_enabled = true
		m.normal_scale = depth
		m.normal_texture = load(STRUCTURE % (texture + "_normal"))


## Heller, weicher Rand wie bei Stoff im Gegenlicht.
static func _soft_edge(m: StandardMaterial3D, strength: float) -> void:
	m.rim_enabled = true
	m.rim = strength
	m.rim_tint = 0.7
