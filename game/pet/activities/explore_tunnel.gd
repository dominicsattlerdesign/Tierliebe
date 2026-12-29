extends PetActivity
## Schnuppert am Tunnel und laeuft hindurch.

var _quiet_until := 25.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func wish() -> float:
	if _clock < _quiet_until or needs.is_low(&"energy") or world.furnishing.usable(&"tunnel").is_empty():
		return 0.0
	return 0.18


func run() -> void:
	_quiet_until = _clock + 45.0
	var tunnels := world.furnishing.usable(&"tunnel")
	if tunnels.is_empty():
		return
	var tunnel: Furnishing.Placed = tunnels.pick_random()
	var side := 1.0 if randf() < 0.5 else -1.0
	var enter := tunnel.beside(Vector2(tunnel.data.passage * side, 0))
	var leave := tunnel.beside(Vector2(-tunnel.data.passage * side, 0))
	if not world.map.is_free(enter) or not world.map.is_free(leave):
		return
	if not await walk_to(enter, PetWalker.yaw_to(enter, tunnel.spot), true):
		return
	if randf() < 0.5 and not await perform(&"sniff"):
		return
	if not await walk_to(leave, NAN, false, false, true):
		return
	for need in tunnel.data.effects:
		needs.add(need, tunnel.data.effects[need])
	if randf() < 0.4:
		await perform(&"joy")
