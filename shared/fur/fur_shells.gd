class_name FurShells
extends Node
## Legt Shell-Fell ueber ein beliebiges Tier-Mesh.
##
## Kennt keine Spiellogik und kein bestimmtes Tier. Das Mesh muss nur die im
## Shader beschriebenen Fell-Attribute mitbringen. Ohne diesen Node bleibt das
## GLB ein voll nutzbares, kurzhaariges Modell.

const SHELL_SHADER := preload("res://shared/fur/fur_shell.gdshader")
## Rechnet das Licht je Eckpunkt statt je Pixel; auf Handys deutlich billiger, kaum ein Unterschied.
const FAST_SHADER := preload("res://shared/fur/fur_shell_fast.gdshader")
## Der Schatten kommt mit wenigen Dreiecken aus.
const SHADOW_LOD_BIAS := 0.15
const STRANDS := preload("res://shared/fur/fur_strands_3d.png")

## Mesh, das Fell bekommt.
@export var target: MeshInstance3D
## Surface-Index des Fell-Materials.
@export var surface := 0
## Anzahl Schichten bei voller Qualitaet, 0 = Fell aus. FurQuality zeichnet davon je nach Lage nur einen Teil.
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

## 0 = feine Haare, 1 = dickere, die auch mit wenigen Schichten geschlossen wirken.
@export_range(0.0, 1.0, 0.05) var coarse := 0.0:
	set(value):
		if not is_equal_approx(coarse, value):
			coarse = value
			_queue_rebuild()

## Einfacheres Licht fuer Handys.
@export var fast_light := false:
	set(value):
		if fast_light != value:
			fast_light = value
			_queue_rebuild()
## Unter 1 nehmen Haut und Fell frueher eine vereinfachte Fassung des Meshes (LODs aus dem Import).
@export_range(0.05, 1.0, 0.01) var lod_bias := 1.0:
	set(value):
		lod_bias = value
		if target != null:
			target.lod_bias = value

var _queued := false
var _detail := 1.0
var _shells: Array[ShaderMaterial] = []
var _skin: BaseMaterial3D
var _shadow: MeshInstance3D


## Welcher Anteil der Schichten gezeichnet wird. Kleine Aenderungen werden uebergangen, damit das Fell
## bei langsamer Kamerafahrt nicht staendig umspringt.
func set_detail(value: float) -> void:
	var wanted := roundi(layers * value)
	if absi(wanted - layer_count()) > layer_count() * 0.1 or (value >= 1.0 and _detail < 1.0):
		_detail = value
		_queue_rebuild()


## So viele Schichten werden gerade gezeichnet.
func layer_count() -> int:
	return clampi(roundi(layers * _detail), mini(layers, 2), layers)


func _ready() -> void:
	rebuild()


func _queue_rebuild() -> void:
	if is_node_ready() and not _queued:
		_queued = true
		rebuild.call_deferred()


## Stellt die Materialkette neu ein. Das Material aus dem GLB bleibt unveraendert, vorhandene Schichten
## werden weiterverwendet, damit ein Wechsel im laufenden Spiel nicht stockt.
func rebuild() -> void:
	_queued = false
	if target == null or target.mesh == null:
		push_warning("FurShells: kein Ziel-Mesh gesetzt.")
		return
	var source := target.mesh.surface_get_material(surface) as BaseMaterial3D
	if source == null:
		push_warning("FurShells: Surface %d hat kein Standardmaterial." % surface)
		return
	var count := layer_count()
	while _shells.size() < count:
		var shell := ShaderMaterial.new()
		shell.set_shader_parameter("albedo_texture", source.albedo_texture)
		shell.set_shader_parameter("albedo_color", source.albedo_color)
		shell.set_shader_parameter("orm_texture", source.ao_texture)
		shell.set_shader_parameter("strands", STRANDS)
		_shells.append(shell)
	for i in _shells.size():
		var shell := _shells[i]
		shell.next_pass = _shells[i + 1] if i + 1 < count else null
		if i < count:
			shell.shader = FAST_SHADER if fast_light else SHELL_SHADER
			shell.set_shader_parameter("layer", float(i + 1) / count)
			shell.set_shader_parameter("length_scale", length_scale)
			shell.set_shader_parameter("comb_strength", comb_strength)
			shell.set_shader_parameter("gravity", gravity)
			shell.set_shader_parameter("coarse", coarse)
	if _skin == null:
		_skin = source.duplicate() as BaseMaterial3D
	# Haut minimal abdunkeln, damit kurzhaarige Stellen nicht heller als das Fell wirken
	_skin.albedo_color = source.albedo_color * (Color(0.93, 0.93, 0.93) if count > 0 else Color.WHITE)
	_skin.next_pass = _shells[0] if count > 0 else null
	target.set_surface_override_material(surface, _skin)
	target.lod_bias = lod_bias
	_split_shadow()
	target.extra_cull_margin = maxf(target.extra_cull_margin, 0.2 * length_scale)


## Den Schatten wirft ein unsichtbarer Zwilling ohne Fell. Sonst liefe jede Schicht auch durch den Schattenpass,
## und das Fell kostete fast doppelt so viele Dreiecke.
func _split_shadow() -> void:
	if _shadow != null or target.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return
	_shadow = MeshInstance3D.new()
	_shadow.name = "%s_shadow" % target.name
	_shadow.mesh = target.mesh
	_shadow.skin = target.skin
	_shadow.lod_bias = SHADOW_LOD_BIAS
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	target.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	target.add_sibling.call_deferred(_shadow)
	_shadow.skeleton = target.skeleton
	_shadow.transform = target.transform
