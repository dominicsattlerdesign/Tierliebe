extends Node
## Nur fuer die Testszene: Tasten 1-4 wechseln die Haltung, 5-8 spielen Mundgesten,
## 9 der Freudentanz; F froehlich, G neugierig, T traurig, N neutral;
## R rennen, A und D links und rechts umdrehen, S ganz umdrehen; W Wind.

const POSTURES: Dictionary[Key, StringName] = {KEY_1: &"stand", KEY_2: &"sit", KEY_3: &"sleep", KEY_4: &"walk", KEY_R: &"run"}
const TURNS: Dictionary[Key, float] = {KEY_A: 90.0, KEY_D: -90.0, KEY_S: 180.0}
const GESTURES: Dictionary[Key, StringName] = {KEY_5: &"yawn", KEY_6: &"pant", KEY_7: &"chew", KEY_8: &"lick"}

const MOODS: Dictionary[Key, StringName] = {KEY_F: &"happy", KEY_G: &"curious", KEY_T: &"sad", KEY_N: &""}

@export var life: IdleLife
@export var moods: MoodLayer
@export var fur: FurMotion
@export var strong_wind := Vector3(1.2, 0.0, 0.5)

@onready var _calm_wind := fur.wind


## Der Fuchs laeuft hier auf der Stelle; das Fell soll trotzdem den Fahrtwind spueren.
func _process(_delta: float) -> void:
	fur.travel = life.body.global_basis.z * life.current_speed()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if POSTURES.has(key.keycode):
		life.go_to(POSTURES[key.keycode])
	elif GESTURES.has(key.keycode):
		life.gesture(GESTURES[key.keycode])
	elif TURNS.has(key.keycode):
		life.turn(TURNS[key.keycode])
	elif MOODS.has(key.keycode):
		moods.show_mood(MOODS[key.keycode])
	elif key.keycode == KEY_W:
		fur.wind = strong_wind if fur.wind == _calm_wind else _calm_wind
	elif key.keycode == KEY_9:
		moods.show_mood(&"happy")
		life.act(&"joy")
