extends Node
## Nur fuer die Testszene: Tasten 1-4 wechseln die Haltung, 5-8 spielen Mundgesten,
## 9 der Freudentanz; F froehlich, G neugierig, T traurig, N neutral.

const POSTURES: Dictionary[Key, StringName] = {KEY_1: &"stand", KEY_2: &"sit", KEY_3: &"sleep", KEY_4: &"walk"}
const GESTURES: Dictionary[Key, StringName] = {KEY_5: &"yawn", KEY_6: &"pant", KEY_7: &"chew", KEY_8: &"lick"}

const MOODS: Dictionary[Key, StringName] = {KEY_F: &"happy", KEY_G: &"curious", KEY_T: &"sad", KEY_N: &""}

@export var life: IdleLife
@export var moods: MoodLayer


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if POSTURES.has(key.keycode):
		life.go_to(POSTURES[key.keycode])
	elif GESTURES.has(key.keycode):
		life.gesture(GESTURES[key.keycode])
	elif MOODS.has(key.keycode):
		moods.show_mood(MOODS[key.keycode])
	elif key.keycode == KEY_9:
		moods.show_mood(&"happy")
		life.act(&"joy")
