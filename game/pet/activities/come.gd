extends PetActivity
## Kommt an die Stelle, die das Kind antippt.

var target := Vector2.ZERO


func run() -> void:
	if await walk_to(target, NAN, false, true):
		await look_at_point(camera_spot())
		await wait(3.0)
