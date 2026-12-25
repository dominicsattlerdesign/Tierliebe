extends Node
## Nur fuer die Testszene: Tasten 1-4 wechseln die Haltung, 5-8 spielen Mundgesten.

const POSTURES: Dictionary[Key, StringName] = {KEY_1: &"stand", KEY_2: &"sit", KEY_3: &"sleep", KEY_4: &"walk"}
const GESTURES: Dictionary[Key, StringName] = {KEY_5: &"yawn", KEY_6: &"pant", KEY_7: &"chew", KEY_8: &"lick"}

@export var life: IdleLife


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if POSTURES.has(key.keycode):
		life.go_to(POSTURES[key.keycode])
	elif GESTURES.has(key.keycode):
		life.gesture(GESTURES[key.keycode])
