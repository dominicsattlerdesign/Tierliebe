extends PetActivity
## Schnuppert am Tunnel und laeuft hindurch.

var _quiet_until := 25.0
var _clock := 0.0
## Gerade mitten im Tunnel; dann laeuft es erst zu Ende.
var _is_inside := false


func _process(delta: float) -> void:
	_clock += delta


func wish() -> float:
	if _clock < _quiet_until or needs.is_low(&"energy") or world.usable(&"tunnel").is_empty():
		return 0.0
	return 0.18


func can_be_interrupted() -> bool:
	return not _is_inside


func run() -> void:
	_is_inside = false
	_quiet_until = _clock + 45.0
	var tunnels := world.usable(&"tunnel")
	if tunnels.is_empty():
		return
	var tunnel: Furnishing.Placed = tunnels.pick_random()
	var side := 1.0 if randf() < 0.5 else -1.0
	var enter := tunnel.beside(Vector2(tunnel.data.passage * side, 0))
	var leave := tunnel.beside(Vector2(-tunnel.data.passage * side, 0))
	if not world.map.is_free(enter) or not world.map.is_free(leave):
		return
	if world.is_spot_taken(leave, 0.8) or world.is_spot_taken(enter, 0.8):
		return
	if not await walk_to(enter, PetWalker.yaw_to(enter, tunnel.spot), true):
		return
	if randf() < 0.5 and pet.life.player.has_animation(&"sniff") and not await perform(&"sniff"):
		return
	_is_inside = true
	var through := await walk_to(leave, NAN, false, false, true)
	_is_inside = false
	if not through:
		return
	for need in tunnel.data.effects:
		needs.add(need, tunnel.data.effects[need])
	if randf() < 0.4:
		await perform(&"joy")
