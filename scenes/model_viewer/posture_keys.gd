extends Node
## Nur fuer die Testszene: Tasten 1, 2, 3 schalten durch die Haltungen (stehen, sitzen, schlafen).

@export var life: IdleLife


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var index := key.keycode - KEY_1
	if index >= 0 and index < life.postures.size():
		life.go_to(life.postures[index])
