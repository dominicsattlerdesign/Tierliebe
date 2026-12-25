extends CanvasLayer
## Nur fuer die Testszene und nur auf Geraeten mit Touch-Bedienung: Antippen startet die naechste Bewegung,
## das Feld oben zeigt Fellstufe und Bildrate und schaltet beim Antippen die Fellstufe um.

const TAP_SECONDS := 0.3
const TAP_PIXELS := 24.0
## Mehr Bildpunkte an der kurzen Seite sieht man auf einem Handy kaum, sie kosten aber viel.
const SHORT_SIDE := 1080.0
const LEVEL_NAMES: Array[String] = ["automatisch", "hoch", "mittel", "niedrig"]

@export var life: IdleLife
@export var moods: MoodLayer
@export var quality: FurQuality
@export var keys: Node
@export var camera: Camera3D
## Am PC zum Ausprobieren einschalten.
@export var force := false

var _status: Button
var _hint: Label
var _next := 0
var _pressed_at := {}
var _moved := false
var _wait := 0.0
var _frames := 0
var _seconds := 0.0

## Name und was dabei geschieht, der Reihe nach.
@onready var _actions: Array[Array] = [
	["Laufen", func() -> void: life.go_to(&"walk")],
	["Kurve laufen", func() -> void: keys.held_steer = 9.0],
	["Rennen", func() -> void: keys.held_steer = 0.0; life.go_to(&"run")],
	["Kurve rennen", func() -> void: keys.held_steer = -9.0],
	["Stehen", func() -> void: keys.held_steer = 0.0; life.go_to(&"stand")],
	["Umdrehen", func() -> void: life.turn(180.0)],
	["Fressen", func() -> void: life.eat()],
	["Freudentanz", func() -> void: moods.show_mood(&"happy", 6.0); life.act(&"joy")],
	["Sitzen", func() -> void: life.go_to(&"sit")],
	["Hecheln", func() -> void: life.gesture(&"pant")],
	["Schlafen", func() -> void: life.go_to(&"sleep")],
	["Aufwachen", func() -> void: life.go_to(&"stand")],
]


func _ready() -> void:
	if not force and not OS.has_feature("mobile"):
		set_process(false)
		queue_free()
		return
	_status = Button.new()
	_status.flat = true
	_status.focus_mode = Control.FOCUS_NONE
	_status.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_status.pressed.connect(_next_level)
	_hint = Label.new()
	_hint.text = "Antippen: %s" % _actions[0][0]
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for item: Control in [_status, _hint]:
		add_child(item)
		item.add_theme_color_override("font_color", Color.WHITE)
		item.add_theme_color_override("font_outline_color", Color(0.15, 0.18, 0.22))
		item.add_theme_constant_override("outline_size", 8)
	get_viewport().size_changed.connect(_fit)
	_fit()


## Hoch- und Querformat: der Fuchs passt immer ganz ins Bild, Text bleibt neben Kameraloch und Gestenleiste.
func _fit() -> void:
	var window := Vector2(get_window().size)
	camera.keep_aspect = Camera3D.KEEP_WIDTH if window.x < window.y else Camera3D.KEEP_HEIGHT
	get_viewport().scaling_3d_scale = clampf(SHORT_SIDE / minf(window.x, window.y), 0.5, 1.0)
	var view := get_viewport().get_visible_rect().size
	var font := roundi(minf(view.x, view.y) * 0.036)
	var edge := font * 1.5
	for item: Control in [_status, _hint]:
		item.add_theme_font_size_override("font_size", font)
	_status.position = Vector2(edge, edge * 2.0)
	_status.size = Vector2(view.x - 2.0 * edge, font * 4.5)
	_hint.position = Vector2(0, view.y - edge * 3.5)
	_hint.size = Vector2(view.x, font * 2.0)


func _process(delta: float) -> void:
	_frames += 1
	_seconds += delta
	_wait -= delta
	if _wait > 0.0:
		return
	var level := LEVEL_NAMES[quality.current]
	if quality.level == FurQuality.Level.AUTO:
		level = "automatisch (%s)" % level
	var size := Vector2(get_window().size) * get_viewport().scaling_3d_scale
	_status.text = "%d Bilder/s, Fell %s, %d Schichten\n%s, %d x %d" % [
			roundi(_frames / maxf(_seconds, 0.001)), level, quality.furs[0].layer_count(),
			RenderingServer.get_video_adapter_name(), size.x, size.y]
	_wait = 1.0
	_frames = 0
	_seconds = 0.0


func _next_level() -> void:
	quality.level = ((quality.level + 1) % LEVEL_NAMES.size()) as FurQuality.Level
	_wait = 0.0


func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if touch.pressed:
		_moved = not _pressed_at.is_empty()
		_pressed_at[touch.index] = [touch.position, Time.get_ticks_msec()]
	elif _pressed_at.has(touch.index):
		var start: Array = _pressed_at[touch.index]
		_pressed_at.erase(touch.index)
		var quick: bool = Time.get_ticks_msec() - start[1] < TAP_SECONDS * 1000.0
		if not _moved and quick and touch.position.distance_to(start[0]) < TAP_PIXELS:
			_do_next()


func _do_next() -> void:
	var action: Array = _actions[_next]
	action[1].call()
	_next = (_next + 1) % _actions.size()
	_hint.text = "%s\nAntippen: %s" % [action[0], _actions[_next][0]]
