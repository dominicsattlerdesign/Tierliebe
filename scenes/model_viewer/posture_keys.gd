extends Node
## Nur fuer die Testszene: Tasten 1-4 wechseln die Haltung, 5-8 spielen Mundgesten,
## 9 der Freudentanz, E fressen, V trinken, X strecken, P spielen; F froehlich, G neugierig, T traurig,
## M muede, H erschrocken, B beleidigt, N neutral;
## R rennen, A und D links und rechts umdrehen, S ganz umdrehen; W Wind;
## beim Laufen und Rennen A und D gedrueckt halten fuer eine Kurve;
## Q Fell-Qualitaet (automatisch, hoch, mittel, niedrig). Stufe und Bildrate stehen im Fenstertitel.

const POSTURES: Dictionary[Key, StringName] = {KEY_1: &"stand", KEY_2: &"sit", KEY_3: &"sleep", KEY_4: &"walk", KEY_R: &"run"}
const TURNS: Dictionary[Key, float] = {KEY_A: 90.0, KEY_D: -90.0, KEY_S: 180.0}
const GESTURES: Dictionary[Key, StringName] = {KEY_5: &"yawn", KEY_6: &"pant", KEY_7: &"chew", KEY_8: &"lick"}

const MOODS: Dictionary[Key, StringName] = {KEY_F: &"happy", KEY_G: &"curious", KEY_T: &"sad", KEY_M: &"tired", KEY_B: &"offended", KEY_N: &""}

@export var life: IdleLife
@export var moods: MoodLayer
@export var fur: FurMotion
@export var quality: FurQuality
@export var strong_wind := Vector3(1.2, 0.0, 0.5)

## Kurve, die ohne Tasten gilt, etwa beim Test auf dem Handy.
var held_steer := 0.0

@onready var _calm_wind := fur.wind

const LEVEL_NAMES: Array[String] = ["automatisch", "hoch", "mittel", "niedrig"]
var _title_wait := 0.0


## Der Fuchs laeuft hier auf der Stelle; das Fell soll trotzdem den Fahrtwind spueren.
func _process(delta: float) -> void:
	life.steer = 0.0
	if life.is_moving():
		# Reichlich; IdleLife begrenzt auf die engste Kurve, die zum Tempo passt
		life.steer = held_steer + 9.0 * (float(Input.is_physical_key_pressed(KEY_A)) - float(Input.is_physical_key_pressed(KEY_D)))
	fur.travel = life.body.global_basis.z * life.current_speed()
	_title_wait -= delta
	if _title_wait <= 0.0:
		_title_wait = 0.5
		var name_now := LEVEL_NAMES[quality.current]
		if quality.level == FurQuality.Level.AUTO:
			name_now = "automatisch (%s)" % name_now
		get_window().title = "Tierliebe - Fell %s, %d Schichten, %d Bilder/s" % [
				name_now, quality.furs[0].layer_count(), roundi(Engine.get_frames_per_second())]


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if POSTURES.has(key.keycode):
		life.go_to(POSTURES[key.keycode])
	elif GESTURES.has(key.keycode):
		life.gesture(GESTURES[key.keycode])
	elif TURNS.has(key.keycode):
		if not life.is_moving() or key.keycode == KEY_S:
			life.turn(TURNS[key.keycode])
	elif MOODS.has(key.keycode):
		moods.show_mood(MOODS[key.keycode])
	elif key.keycode == KEY_W:
		fur.wind = strong_wind if fur.wind == _calm_wind else _calm_wind
	elif key.keycode == KEY_Q:
		quality.level = ((quality.level + 1) % LEVEL_NAMES.size()) as FurQuality.Level
		_title_wait = 0.0
	elif key.keycode == KEY_H:
		startle()
	elif key.keycode == KEY_E:
		life.eat()
	elif key.keycode == KEY_V:
		life.drink()
	elif key.keycode == KEY_X:
		life.act(&"stretch")
	elif key.keycode == KEY_P:
		life.act(&"play")
	elif key.keycode == KEY_9:
		moods.show_mood(&"happy")
		life.act(&"joy")


## Schreck: ein Satz zurueck, und die Angst haelt noch etwas an. Am Boden bleibt es beim Gesicht.
func startle() -> void:
	if not life.heading_for() in [&"sit", &"sleep"]:
		life.act(&"startle")
	moods.show_mood(&"startled", 4.0)
