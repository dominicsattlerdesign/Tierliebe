extends Node
## Misst nacheinander, was wie viel Rechenzeit kostet. Nur fuer die Testszene.

signal progress(text: String)
signal finished(report: String)

const SETTLE_SECONDS := 1.5
## Vorlauf, damit der Grafikchip bei der ersten Messung schon seinen Dauertakt hat.
const WARM_UP_SECONDS := 6.0

@export var measure_seconds := 2.5

var quality: FurQuality
var life: IdleLife

var _scale := 1.0
var _lights: Array[DirectionalLight3D] = []
var _layers: Array[int] = []


func run() -> void:
	var view := get_viewport()
	var level := quality.level
	_scale = view.scaling_3d_scale
	_lights.assign(owner_scene().find_children("*", "DirectionalLight3D"))
	_layers.assign(quality.furs.map(func(fur: FurShells) -> int: return fur.layers))
	var sync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	life.go_to(&"run")

	var keep := func() -> void: pass
	var cases: Array[Array] = [
		["mittel", keep],
		["hoch", func() -> void: quality.level = FurQuality.Level.HIGH],
		["niedrig", func() -> void: quality.level = FurQuality.Level.LOW],
		["ohne Fell", _without_fur],
		["ohne Fuchs", func() -> void: _fox().visible = false],
		["halbe Pixel", func() -> void: view.scaling_3d_scale = _scale * 0.5],
		["26 Schichten", func() -> void: _hold(func(fur: FurShells) -> void: fur.set_detail(0.62))],
		["Licht wie 15d", func() -> void: owner_scene().get_node("TouchTest").use_mobile_light(false)],
		["ohne Boden", func() -> void: owner_scene().get_node("Floor").visible = false],
		["ohne Schatten", func() -> void: _lights[0].shadow_enabled = false],
		["von aussen", func() -> void: _outer_first(true)],
		["noch einmal", keep],
	]
	var lines: Array[String] = ["%s, %s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name()],
			"%d x %d, %s" % [int(view.size.x * _scale), int(view.size.y * _scale), RenderingServer.get_current_rendering_method()]]
	progress.emit("Aufwaermen ...")
	_reset(view)
	await get_tree().create_timer(WARM_UP_SECONDS).timeout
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


func _fox() -> Node3D:
	return quality.owner as Node3D


## Stufe mittel, aber eine Einstellung anders; FurQuality darf sie waehrenddessen nicht zuruecksetzen.
func _hold(change: Callable) -> void:
	await get_tree().process_frame
	quality.set_process(false)
	for fur in quality.furs:
		change.call(fur)


func _reset(view: Viewport) -> void:
	quality.set_process(true)
	_fox().visible = true
	owner_scene().get_node("TouchTest").use_mobile_light(true)
	_outer_first(false)
	owner_scene().get_node("Floor").visible = true
	quality.level = FurQuality.Level.MEDIUM
	view.scaling_3d_scale = _scale
	_lights[0].shadow_enabled = true
	for i in _layers.size():
		quality.furs[i].layers = _layers[i]


func _without_fur() -> void:
	for fur in quality.furs:
		fur.layers = 0


## Aeussere Fellschichten zuerst zeichnen: spart verdeckte Pixel, gibt aber ein Punktmuster. Nur zum Vergleich.
func _outer_first(on: bool) -> void:
	for fur in quality.furs:
		var material := fur.target.get_surface_override_material(fur.surface).next_pass
		var order := 0
		while material != null:
			material.render_priority = order if on else 0
			order -= 1
			material = material.next_pass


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
