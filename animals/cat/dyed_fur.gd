class_name DyedFur
extends FurShells
## Fell, das im laufenden Spiel eine andere Farbe bekommen kann.
##
## Fast schwarze Stellen der Textur haelt die Fellschicht fuer gemalte Striche und laesst sie kahl. Fuer dunkle Felle
## leitet dieses Skript aus dem gemeinsamen Shader eine Fassung mit niedrigerer Schwelle ab; der gemeinsame bleibt gleich.

const COMMON := "res://shared/fur/fur_shell.gdshaderinc"
const USUAL := "< 0.22)"
const LOWER := "< 0.028)"

static var _dark_shaders: Dictionary[Shader, Shader] = {}

## null = die Textur aus dem Modell.
var texture: Texture2D
## Durchsichtig = die Farbe aus dem Modell.
var color := Color.TRANSPARENT
var is_dark := false


func dye(new_texture: Texture2D, new_color: Color, dark: bool) -> void:
	texture = new_texture
	color = new_color
	is_dark = dark
	if is_node_ready():
		rebuild()


func rebuild() -> void:
	super()
	if _skin == null:
		return
	var source := target.mesh.surface_get_material(surface) as BaseMaterial3D
	var plain := source.albedo_color if color.a == 0.0 else color
	var picture := source.albedo_texture if texture == null else texture
	_skin.albedo_texture = picture
	_skin.albedo_color = plain * (Color(0.93, 0.93, 0.93) if layer_count() > 0 else Color.WHITE)
	for i in _shells.size():
		_shells[i].set_shader_parameter("albedo_texture", picture)
		_shells[i].set_shader_parameter("albedo_color", plain)
		if is_dark and i < layer_count():
			_shells[i].shader = _dark(FAST_SHADER if fast_light else SHELL_SHADER)


static func _dark(usual: Shader) -> Shader:
	if not _dark_shaders.has(usual):
		var common := (load(COMMON) as ShaderInclude).code
		assert(common.count(USUAL) == 1, "DyedFur: Die Schwelle im Fell-Shader heisst jetzt anders.")
		var shader := Shader.new()
		shader.code = usual.code.replace('#include "%s"' % COMMON, common.replace(USUAL, LOWER))
		_dark_shaders[usual] = shader
	return _dark_shaders[usual]
