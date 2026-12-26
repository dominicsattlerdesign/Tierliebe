extends Node
## Misst nacheinander, was wie viel Rechenzeit kostet. Nur fuer die Testszene.

signal progress(text: String)
signal finished(report: String)

const SETTLE_SECONDS := 1.5

@export var measure_seconds := 2.5

var quality: FurQuality
var life: IdleLife

var _scale := 1.0
var _msaa := Viewport.MSAA_DISABLED
var _lights: Array[DirectionalLight3D] = []
var _layers: Array[int] = []


func run() -> void:
	var view := get_viewport()
	var level := quality.level
	_scale = view.scaling_3d_scale
	_msaa = view.msaa_3d
	_lights.assign(owner_scene().find_children("*", "DirectionalLight3D"))
	_layers.assign(quality.furs.map(func(fur: FurShells) -> int: return fur.layers))
	var sync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	life.go_to(&"run")

	var keep := func() -> void: pass
	var cases: Array[Array] = [
		["hoch", func() -> void: quality.level = FurQuality.Level.HIGH],
		["mittel", keep],
		["niedrig", func() -> void: quality.level = FurQuality.Level.LOW],
		["ohne Fell", _without_fur],
		["halbe Pixel", func() -> void: view.scaling_3d_scale = _scale * 0.5],
		["ohne Glaettung", func() -> void: view.msaa_3d = Viewport.MSAA_DISABLED],
		["ein Licht", func() -> void: _only_light(true)],
		["ohne Schatten", func() -> void: _only_light(false)],
		["noch einmal", keep],
	]
	var lines: Array[String] = ["%s, %s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name()],
			"%d x %d, %s" % [int(view.size.x * _scale), int(view.size.y * _scale), RenderingServer.get_current_rendering_method()]]
	for i in cases.size():
		progress.emit("Messung %d von %d ..." % [i + 1, cases.size()])
		_reset(view)
		cases[i][1].call()
		lines.append("%s: %s" % [cases[i][0], await _measure(view)])

	_reset(view)
	quality.level = level
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), false)
	DisplayServer.window_set_vsync_mode(sync)
	life.go_to(&"stand")
	finished.emit("\n".join(lines))


func owner_scene() -> Node:
	return quality.owner.get_parent()


func _reset(view: Viewport) -> void:
	quality.level = FurQuality.Level.MEDIUM
	view.scaling_3d_scale = _scale
	view.msaa_3d = _msaa
	for light in _lights:
		light.visible = true
	_lights[0].shadow_enabled = true
	for i in _layers.size():
		quality.furs[i].layers = _layers[i]


func _without_fur() -> void:
	for fur in quality.furs:
		fur.layers = 0


## Entweder nur das Hauptlicht oder alle Lichter ohne Schatten.
func _only_light(single: bool) -> void:
	_lights[0].shadow_enabled = single
	for light in _lights.slice(1):
		light.visible = not single


func _measure(view: Viewport) -> String:
	await get_tree().create_timer(SETTLE_SECONDS).timeout
	var start := Time.get_ticks_usec()
	var frames := 0
	var gpu := 0.0
	var cpu := 0.0
	while Time.get_ticks_usec() - start < measure_seconds * 1e6:
		await get_tree().process_frame
		frames += 1
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid())
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(view.get_viewport_rid())
	var seconds := (Time.get_ticks_usec() - start) / 1e6
	return "%.1f ms, GPU %.1f, CPU %.1f, %d Sch." % [1000.0 * seconds / frames, gpu / frames, cpu / frames, quality.furs[0].layer_count()]
