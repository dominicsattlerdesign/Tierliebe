extends OutdoorActivity
## Scheuert sich am Kratzpfosten: stellt sich daneben und lehnt sich wohlig an.

const FULL := 80.0

@export var role: StringName = &"rub"
@export var clip: StringName = &"cuddle"


func _init() -> void:
	likes = 0.17
	pause = 75.0


func wish() -> float:
	return 0.0 if world.furnishing.usable(role).is_empty() else super()


func run() -> void:
	rest_after()
	var posts := world.furnishing.usable(role)
	if posts.is_empty():
		return
	var post: Furnishing.Placed = posts.pick_random()
	var away := (pet.spot() - post.spot).normalized()
	var spot := post.spot + away * (post.data.footprint.x / 2.0 + pet.animal.walk_radius + 0.03)
	# Seitlich, damit der Hals am Pfosten liegt
	if not await walk_to(spot, PetWalker.yaw_to(spot, post.spot) + PI * 0.36, true) or not await perform(clip):
		return
	for need in post.data.effects:
		var gain := post.data.effects[need]
		needs.add(need, minf(gain, maxf(FULL - needs.value(need), 0.0)) if need == &"cleanliness" else gain)
	await perform(&"shake")
