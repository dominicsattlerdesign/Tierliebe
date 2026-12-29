class_name DoorView
## Was man durch die offene Gartentuer sieht, solange der andere Bereich nicht gezeichnet wird: eine kleine gemalte
## Nische. Sie beginnt in der Wand und geht nach hinten (-Z).

const HALF := 1.06
const DEEP := 2.9
const HIGH := 2.72


## Vom Zimmer aus: die Terrasse, dahinter Wiese, Buesche und Himmel.
static func garden() -> MeshInstance3D:
	var view := MeshSketch.new()
	view.gradient(-HALF, HALF, 0.0, HIGH, -DEEP, Color("e6f4f6"), Color("8fcbe8"))
	view.hill(Vector2(-0.7, 0.75), 1.1, -DEEP + 0.02, 0.0, Vector2(-HALF, HALF), Color("a9cf8a"))
	view.hill(Vector2(0.8, 0.6), 0.95, -DEEP + 0.03, 0.0, Vector2(-HALF, HALF), Color("96c377"))
	view.quad(-HALF, HALF, 0.0, 0.62, -DEEP + 0.04, Color("8dbd66"))
	for bush: Array in [[-0.85, 0.42, "6faa58"], [-0.42, 0.3, "80b966"], [0.62, 0.34, "80b966"], [0.95, 0.46, "6faa58"]]:
		view.hill(Vector2(bush[0], 0.45), bush[1], -DEEP + 0.05, 0.0, Vector2(-HALF, HALF), Color(bush[2]))
	_box(view, Color("d9cbb4"), Color("a3cc7e"), Color("b9e0ee"), Color("b8dcee"))
	return _mesh(view)


## Vom Garten aus: der warme Flur.
static func house() -> MeshInstance3D:
	var view := MeshSketch.new()
	view.gradient(-HALF, HALF, 0.0, HIGH, -DEEP, Color("e9d2b4"), Color("f3e3cd"))
	view.quad(-HALF, HALF, 0.0, 0.16, -DEEP + 0.02, Color("fbf4e8"))
	_box(view, Color("c99d6d"), Color("e3cbab"), Color("efdcc2"), Color("e9d8c0"))
	return _mesh(view)


static func _box(view: MeshSketch, ground: Color, low: Color, high: Color, top: Color) -> void:
	view.add([Vector3(-HALF, 0.004, 0), Vector3(HALF, 0.004, 0), Vector3(HALF, 0.004, -DEEP), Vector3(-HALF, 0.004, -DEEP)], ground, Vector3.UP)
	view.add([Vector3(-HALF, HIGH, 0), Vector3(HALF, HIGH, 0), Vector3(HALF, HIGH, -DEEP), Vector3(-HALF, HIGH, -DEEP)], top, Vector3.UP)
	for side: float in [-HALF, HALF]:
		view.add([Vector3(side, 0, 0), Vector3(side, 0, -DEEP), Vector3(side, HIGH, -DEEP), Vector3(side, HIGH, 0)], [low, low, high, high], Vector3.RIGHT)


static func _mesh(view: MeshSketch) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	var mesh := view.build(material, false)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh
