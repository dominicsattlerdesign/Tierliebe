class_name SnakeLook
extends PetLook
## Faerbt die Schlange: Grundfarbe, Musterfarbe und eins von fuenf Mustern, dazu die Augen. Der Shader mischt alles aus
## wenigen Masken; so gibt es jede Kombination, ohne ein Bild je Schlange.

const SHADER := preload("res://animals/snake/snake_skin.gdshader")
const CREAM := Color(1.0, 0.965, 0.87)

@export var body: MeshInstance3D
@export var lids: MeshInstance3D
@export var eyes: Array[MeshInstance3D] = []
@export_group("Haut")
@export var skin: Texture2D
@export var relief: Texture2D
@export var pattern_a: Texture2D
@export var pattern_b: Texture2D

var _skin := ShaderMaterial.new()
var _lid: StandardMaterial3D


func _ready() -> void:
	_skin.shader = SHADER
	for sheet: StringName in [&"skin", &"relief", &"pattern_a", &"pattern_b"]:
		_skin.set_shader_parameter(sheet, get(sheet))
	for i in body.mesh.get_surface_count():
		if body.mesh.surface_get_material(i).resource_name.ends_with("_body"):
			body.set_surface_override_material(i, _skin)
	for i in lids.mesh.get_surface_count():
		if lids.mesh.surface_get_material(i).resource_name.ends_with("_eyelid"):
			_lid = lids.mesh.surface_get_material(i).duplicate()
			_lid.roughness = 0.5
			lids.set_surface_override_material(i, _lid)


func wear(looks: Dictionary[StringName, LookData]) -> void:
	if not is_node_ready():
		await ready
	var ground := (looks[&"skin"] as CoatColors).ground
	var marks := marks_on(ground, (looks[&"marks"] as CoatColors).ground)
	var pattern := (looks[&"pattern"] as CoatColors).layout
	var way := Vector3.ZERO
	if pattern in [1, 2, 3]:
		way[pattern - 1] = 1.0
	_skin.set_shader_parameter(&"ground", ground)
	_skin.set_shader_parameter(&"marks", marks)
	_skin.set_shader_parameter(&"belly", ground.lerp(CREAM, 0.62))
	_skin.set_shader_parameter(&"seam", ground.lerp(CREAM, 0.55))
	_skin.set_shader_parameter(&"which", way)
	_skin.set_shader_parameter(&"back", 1.0 if pattern == 4 else 0.0)
	var above := marks if pattern == 4 else ground
	_lid.albedo_color = Color(above.r * 0.92, above.g * 0.92, above.b * 0.92)
	for ball in eyes:
		var look: Texture2D = looks[&"eyes"].texture() if looks.has(&"eyes") else null
		var material: BaseMaterial3D = null
		if look != null:
			material = ball.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
			material.albedo_texture = look
		ball.set_surface_override_material(0, material)


## Ein Muster in der Grundfarbe waere nicht zu sehen; dann wird es dieselbe Farbe, nur dunkler oder heller.
static func marks_on(ground: Color, wanted: Color) -> Color:
	if Vector3(ground.r - wanted.r, ground.g - wanted.g, ground.b - wanted.b).length() > 0.12:
		return wanted
	return ground.darkened(0.42) if ground.get_luminance() > 0.35 else ground.lightened(0.30)


## 0 = glaenzt, 1 = stumpf und staubig.
func show_dust(amount: float) -> void:
	_skin.set_shader_parameter(&"dull", amount)
