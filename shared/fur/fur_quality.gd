class_name FurQuality
extends Node
## Waehlt, wie fein Shell-Fell gezeichnet wird: nach Geraet, Bildrate und Entfernung zur Kamera.
##
## Kennt keine Spiellogik. Stellt nur `detail` und `coarse` der FurShells ein; ohne diesen Node
## zeichnen sie immer alle Schichten.

enum Level { AUTO, HIGH, MEDIUM, LOW }

## Anteil der Schichten und wie grob die Haare sind, je Stufe.
const DETAIL := {Level.HIGH: 1.0, Level.MEDIUM: 0.52, Level.LOW: 0.38}
const COARSE := {Level.HIGH: 0.0, Level.MEDIUM: 0.4, Level.LOW: 1.0}
## Ab wann vereinfachte Meshes genuegen (siehe FurShells.lod_bias) und ob das einfachere Licht gilt.
const LOD_BIAS := {Level.HIGH: 1.0, Level.MEDIUM: 0.15, Level.LOW: 0.1}
const FAST_LIGHT := {Level.HIGH: false, Level.MEDIUM: true, Level.LOW: true}
## So lange nach dem Start oder einem Wechsel zaehlt die Bildrate nicht (Laden, Shader).
const SETTLE_SECONDS := 3.0
const MEASURE_SECONDS := 2.0
## Ein Bild, das laenger dauert, war eine Unterbrechung und keine zu hohe Last.
const HICCUP_SECONDS := 0.25

@export var furs: Array[FurShells] = []
## Nach diesem Mesh richtet sich die Entfernung.
@export var target: MeshInstance3D
## AUTO beginnt passend zum Geraet und geht nur herunter, wenn es ruckelt.
@export var level := Level.AUTO:
	set(value):
		level = value
		_restart()
## Ab hier (Meter, bei Kamera-Blickwinkel 32 Grad und 800 Pixeln Bildhoehe) werden es weniger Schichten.
@export_range(0.5, 10.0, 0.1) var full_detail_distance := 3.2
## Weniger als dieser Anteil wird es auch weit weg nicht.
@export_range(0.05, 1.0, 0.01) var least_detail := 0.12
## Unter diesem Anteil der moeglichen Bildrate gilt es als Ruckeln.
@export_range(0.3, 1.0, 0.05) var smooth_share := 0.75

## Die Stufe, die gerade gilt (nie AUTO).
var current := Level.HIGH

var _quiet := 0.0
var _seconds := 0.0
var _frames := 0


func _ready() -> void:
	_restart()


## Mit welcher Stufe ein Geraet beginnt.
static func level_for_device() -> Level:
	return Level.MEDIUM if OS.has_feature("mobile") or OS.has_feature("web") else Level.HIGH


## Anteil der Schichten, der bei dieser Groesse im Bild noch zu sehen ist.
## `pixels` = Bildpunkte, die ein Meter am Tier einnimmt.
func share_for(pixels: float) -> float:
	var full := 800.0 / (2.0 * full_detail_distance * tan(deg_to_rad(16.0)))
	return clampf(pixels / full, 0.0, 1.0)


func _restart() -> void:
	current = level_for_device() if level == Level.AUTO else level
	_quiet = SETTLE_SECONDS
	_seconds = 0.0
	_frames = 0
	if is_node_ready():
		_apply()


func _process(delta: float) -> void:
	_apply()
	if level == Level.AUTO and current != Level.LOW:
		watch(delta)


## Zaehlt Bilder und geht eine Stufe herunter, wenn es ueber die ganze Messzeit ruckelt.
func watch(delta: float) -> void:
	if delta > HICCUP_SECONDS:
		return
	if _quiet > 0.0:
		_quiet -= delta
		return
	_seconds += delta
	_frames += 1
	if _seconds < MEASURE_SECONDS:
		return
	if _frames / _seconds < _possible_rate() * smooth_share:
		current = Level.MEDIUM if current == Level.HIGH else Level.LOW
		_quiet = SETTLE_SECONDS
	_seconds = 0.0
	_frames = 0


func _possible_rate() -> float:
	var rate := 60.0
	var screen := DisplayServer.screen_get_refresh_rate()
	if screen > 0.0:
		rate = minf(rate, screen)
	if Engine.max_fps > 0:
		rate = minf(rate, Engine.max_fps)
	return rate


func _apply() -> void:
	var share := 1.0
	var camera := get_viewport().get_camera_3d()
	if camera != null and target != null and camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		var distance := camera.global_position.distance_to(target.global_transform * target.get_aabb().get_center())
		# Der Blickwinkel gilt je nach Kamera fuer die Hoehe oder die Breite des Bildes
		var side := get_viewport().get_visible_rect().size * get_viewport().get_final_transform().get_scale()
		var height := (side.y if camera.keep_aspect == Camera3D.KEEP_HEIGHT else side.x) * get_viewport().scaling_3d_scale
		share = share_for(height / (2.0 * maxf(distance, 0.01) * tan(deg_to_rad(camera.fov * 0.5))))
	for fur in furs:
		fur.coarse = COARSE[current]
		fur.fast_light = FAST_LIGHT[current]
		if fur.lod_bias != LOD_BIAS[current]:
			fur.lod_bias = LOD_BIAS[current]
		fur.set_detail(minf(DETAIL[current], maxf(share, least_detail)))
