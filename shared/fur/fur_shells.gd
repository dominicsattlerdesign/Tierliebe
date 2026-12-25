class_name FurShells
extends Node
## Legt Shell-Fell ueber ein beliebiges Tier-Mesh.
##
## Kennt keine Spiellogik und kein bestimmtes Tier. Das Mesh muss nur die im
## Shader beschriebenen Fell-Attribute mitbringen. Ohne diesen Node bleibt das
## GLB ein voll nutzbares, kurzhaariges Modell.

const SHELL_SHADER := preload("res://shared/fur/fur_shell.gdshader")
const STRANDS := preload("res://shared/fur/fur_strands_3d.png")

## Mesh, das Fell bekommt.
@export var target: MeshInstance3D
## Surface-Index des Fell-Materials.
@export var surface := 0
## Anzahl Schichten: Desktop 32-48, Mobil 10-16, 0 = Fell aus.
@export_range(0, 48) var layers := 42:
	set(value):
		layers = value
		_queue_rebuild()
@export_range(0.0, 2.0, 0.01) var length_scale := 1.0:
	set(value):
		length_scale = value
		_queue_rebuild()
@export_range(0.0, 2.0, 0.01) var comb_strength := 0.9:
	set(value):
		comb_strength = value
		_queue_rebuild()
@export_range(0.0, 1.0, 0.01) var gravity := 0.25:
	set(value):
		gravity = value
		_queue_rebuild()

var _queued := false


func _ready() -> void:
	rebuild()


func _queue_rebuild() -> void:
	if is_node_ready() and not _queued:
		_queued = true
		rebuild.call_deferred()


## Baut die Materialkette neu auf. Das Material aus dem GLB bleibt unveraendert.
func rebuild() -> void:
	_queued = false
	if target == null or target.mesh == null:
		push_warning("FurShells: kein Ziel-Mesh gesetzt.")
		return
	var source := target.mesh.surface_get_material(surface) as BaseMaterial3D
	if source == null:
		push_warning("FurShells: Surface %d hat kein Standardmaterial." % surface)
		return
	var next: Material = null
	for i in range(layers, 0, -1):
		var shell := ShaderMaterial.new()
		shell.shader = SHELL_SHADER
		shell.set_shader_parameter("albedo_texture", source.albedo_texture)
		shell.set_shader_parameter("albedo_color", source.albedo_color)
		shell.set_shader_parameter("orm_texture", source.ao_texture)
		shell.set_shader_parameter("strands", STRANDS)
		shell.set_shader_parameter("layer", float(i) / layers)
		shell.set_shader_parameter("length_scale", length_scale)
		shell.set_shader_parameter("comb_strength", comb_strength)
		shell.set_shader_parameter("gravity", gravity)
		shell.next_pass = next
		next = shell
	var skin := source.duplicate() as BaseMaterial3D
	# Haut minimal abdunkeln, damit kurzhaarige Stellen nicht heller als das Fell wirken
	if layers > 0:
		skin.albedo_color *= Color(0.93, 0.93, 0.93)
	skin.next_pass = next
	target.set_surface_override_material(surface, skin)
	target.extra_cull_margin = maxf(target.extra_cull_margin, 0.2 * length_scale)
