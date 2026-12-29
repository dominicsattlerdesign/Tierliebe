class_name ChaseToy
extends PetActivity
## Spielt mit dem, was das Kind bewegt: hinschauen, naeher kommen, lauern, jagen, springen, fangen, zwischendurch
## ueberlegen. Fuer jede Tierart dasselbe Verhalten; welche Spielzuege sie kennt, steht in PlayStyle. PlayTime gibt
## dieses Verhalten jedem Tier von aussen mit.

## Schlaege und Spruenge mit vorhandenen Clips. from = ab hier beginnt der Clip, air = Sprung von bis (Sekunden im Clip),
## high = so hoch dabei, hits = dann koennte es treffen, reach = so weit vor der Koerpermitte, wide = so genau muss es
## sein, up = so hoch kommt es heran.
const STRIKES: Dictionary[StringName, Dictionary] = {
	&"pounce": {"clip": &"play", "from": 1.72, "air": [2.27, 2.76], "high": 0.0, "hits": [2.74], "reach": 0.60, "wide": 0.48, "up": 0.95, "lunge": 1.25},
	&"leap": {"clip": &"play", "from": 1.85, "air": [2.27, 2.80], "high": 0.24, "hits": [2.52, 2.72], "reach": 0.55, "wide": 0.5, "up": 1.5, "lunge": 1.0},
	&"invite": {"clip": &"play", "from": 0.0, "air": [2.27, 2.76], "high": 0.0, "hits": [2.74], "reach": 0.60, "wide": 0.48, "up": 0.95, "lunge": 1.1},
	&"swipe": {"clip": &"bat", "from": 0.0, "air": [0.0, 0.0], "high": 0.0, "hits": [0.71, 1.26, 1.83], "reach": 0.50, "wide": 0.45, "up": 1.0, "lunge": 0.0},
	&"paw": {"clip": &"play", "from": 0.0, "air": [0.2, 1.4], "high": 0.0, "hits": [0.8, 1.2, 1.7, 2.3], "reach": 0.6, "wide": 0.48, "up": 0.7, "lunge": 1.0},
	&"peck": {"clip": &"nibble", "from": 0.0, "air": [0.0, 0.0], "high": 0.0, "hits": [0.7, 1.5, 2.3], "reach": 0.42, "wide": 0.62, "up": 1.5, "lunge": 0.0},
	&"pick": {"clip": &"sniff", "from": 0.35, "air": [0.0, 0.0], "high": 0.0, "hits": [0.75, 0.95, 1.2], "reach": 0.52, "wide": 0.5, "up": 0.7, "lunge": 0.0},
	&"nose": {"clip": &"sniff", "from": 0.35, "air": [0.0, 0.0], "high": 0.0, "hits": [0.9], "reach": 0.62, "wide": 0.55, "up": 0.9, "lunge": 0.0},
	&"jump": {"clip": &"jump_up", "from": 0.08, "air": [0.42, 0.84], "high": 0.42, "hits": [0.60, 0.74], "reach": 0.42, "wide": 0.5, "up": 1.6, "lunge": 0.8},
}
const Stalk := preload("res://game/pet/activities/stalk.gd")
## So viel Lust kostet ein Schlag, bei wem das Spielzeug beliebt ist.
const TIRING := 0.06
const BORING_PER_SECOND := 0.004
## Jeder Schlag bringt diesen Teil der Wirkung des Spielzeugs.
const SHARE := 0.25
const EAGER := 1.7
const ENERGY := 1.2

var home: PetHome
var play: PlayTime
var gaze: GazeLayer
var toy: LooseToy

var _last: StringName = &""
var _quiet_until := 25.0
var _clock := 0.0
var _last_at := Vector3.ZERO
## Haelt das Spielzeug unter den Pfoten, so lange noch.
var _holding := 0.0
var _hit := false
## Nach dem Fangen kommt noch "hold": So lange laesst es nicht los.
var _will_hold := false
## Schnappt gerade zu, um es wegzutragen, statt es anzustossen.
var _snatches := false
## Das hat es dem Kind schon gebracht; erst wenn das Kind es wieder in der Hand hatte, holt es das noch einmal.
var _brought: LooseToy


func _process(delta: float) -> void:
	_clock += delta
	if is_instance_valid(_brought) and _brought.in_hand:
		_brought = null


## Das Kind bietet dieses Spielzeug an.
func follow(new_toy: LooseToy) -> void:
	toy = new_toy


func _is_offered() -> bool:
	return is_instance_valid(toy) and toy == play.offered()


func wish() -> float:
	if brain.current == self and _is_offered():
		return 0.55
	if _clock < _quiet_until or needs.is_low(&"energy") or needs.is_low(&"hunger") or needs.is_low(&"thirst") or play.toy_to_try(home) == null:
		return 0.0
	return 0.2


func style() -> PlayStyle:
	return (toy.item as ToyData).styles[pet.animal.id]


func run() -> void:
	_quiet_until = _clock + randf_range(60.0, 110.0)
	var alone := not _is_offered()
	if alone:
		toy = play.toy_to_try(home)
	if toy == null:
		return
	_last = &""
	gaze.watch_thing(func() -> Vector3: return play.guide.bait_in_world(toy) if is_instance_valid(toy) else pet.model.global_position)
	pet.react(&"curious", 5.0)
	if pet.life.posture == &"sit" and not alone:
		# Erst einmal nur mit den Augen
		await wait(randf_range(0.3, 1.0))
	var rounds := randi_range(1, 2) if alone else 1000
	while rounds > 0 and not cancelled and _still_there(alone):
		rounds -= 1
		var move := _choose()
		if move == null:
			await _do("watch:1.5")
			continue
		_last = move.id
		if _fetches(move):
			play.will_fetch(toy)
		_hit = false
		_will_hold = Array(move.steps).any(func(step: String) -> bool: return step.begins_with("hold"))
		var whole := true
		for step in move.steps:
			if cancelled or not _still_there(alone) or not await _do(step):
				whole = false
				break
		if whole and move.special != "" and is_instance_valid(toy):
			play.has_shown(home, toy, move)
		_let_go()
		if not cancelled and not alone:
			# Ein Atemzug, damit es nicht wie aufgezogen wirkt
			await _do("watch:%.1f" % randf_range(0.2, 0.9))
	_let_go()
	_be_eager(1.0)
	pet.walker.hop = 0.0
	gaze.rest()
	if not cancelled and play.player_of(home).is_bored and not alone:
		pet.react(&"", 1.0)
		await posture(&"sit")
		await wait(2.0)


func _still_there(alone: bool) -> bool:
	if not is_instance_valid(toy) or play.player_of(home).is_bored or needs.is_low(&"energy"):
		return false
	return play.can_reach(home, toy) if alone else _is_offered()


## Sucht einen Spielzug aus, der gerade passt; derselbe kommt selten zweimal hintereinander.
func _choose() -> PlayMove:
	var reachable := play.can_reach(home, toy)
	var far := _distance()
	var fitting: Array[PlayMove] = []
	var left := 0.0
	for move in style().moves:
		if not reachable and _needs_contact(move) or move.within > 0.0 and far > move.within or far < move.beyond \
				or move.moving != 0 and (toy.pace > 0.35) != (move.moving > 0) or _fetches(move) and (toy.in_hand or toy == _brought):
			continue
		fitting.append(move)
		left += _weight(move)
	left *= randf()
	for move in fitting:
		left -= _weight(move)
		if left <= 0.0:
			return move
	return null


func _weight(move: PlayMove) -> float:
	return move.weight * (0.2 if move.id == _last else 1.0)


func _fetches(move: PlayMove) -> bool:
	return Array(move.steps).any(func(step: String) -> bool: return step.begins_with("fetch"))


func _needs_contact(move: PlayMove) -> bool:
	for step in move.steps:
		if step.get_slice(":", 0) in ["strike", "creep", "dribble", "nudge", "hold", "fetch"]:
			return true
	return false


func _do(step: String) -> bool:
	var what := step.get_slice(":", 0)
	var how := step.get_slice(":", 1) if ":" in step else ""
	match what:
		"watch":
			await _watch(float(how))
		"sit":
			if await posture(&"sit"):
				await _watch(float(how))
		"near":
			await _get_near(float(how), false)
		"chase":
			await _get_near(float(how), true)
		"circle":
			await _circle()
		"back":
			await _step_back()
		"creep":
			return await _creep()
		"swoop":
			return await _swoop()
		"strike":
			return await _strike(STRIKES[StringName(how)])
		"fetch":
			return await _fetch(how)
		"dribble":
			await _dribble(int(how))
		"nudge":
			if _distance() < 1.1:
				_nudge(1.1)
				play.took_part(home, toy)
		"hold":
			return await _hold(float(how))
		"clip":
			for clip in how.split("|"):
				if pet.life.player.has_animation(clip):
					await perform(clip)
					break
			if is_instance_valid(toy) and not cancelled:
				play.took_part(home, toy)
			play.tire(home, BORING_PER_SECOND * 4.0)
	return not cancelled


# --- wo ist es ---------------------------------------------------------------------------------------------------------

## Wo es gerade gehen darf; der Papagei draussen woanders als in der Voliere.
func _map() -> RoomMap:
	return pet.walker.room


func _bait() -> Vector3:
	# Raeumt das Kind es mittendrin weg, bringt es die Bewegung noch dort zu Ende, wo es war
	if is_instance_valid(toy):
		_last_at = play.bait_in(home, toy)
	return _last_at


func _spot() -> Vector2:
	var at := _bait()
	return Vector2(at.x, at.z)


func _distance() -> float:
	return pet.spot().distance_to(_spot())


func _forward() -> Vector2:
	return Vector2(pet.model.basis.z.x, pet.model.basis.z.z).normalized()


## Seitlich daneben, im Bogenmass.
func _aside() -> float:
	return absf(angle_difference(pet.model.rotation.y, PetWalker.yaw_to(pet.spot(), _spot())))


# --- Bausteine ---------------------------------------------------------------------------------------------------------

func _watch(seconds: float) -> void:
	var left := seconds
	var turned := false
	while left > 0.0 and not cancelled and is_instance_valid(toy):
		var tick: float = await brain.ticked
		left -= tick
		play.tire(home, BORING_PER_SECOND * tick)
		if is_instance_valid(toy) and not turned and _aside() > 1.0 and _distance() > 0.3 and pet.life.posture != &"sit":
			turned = true
			var since := _clock
			_be_eager(1.4)
			await look_at_point(_spot())
			_be_eager(1.0)
			left -= _clock - since


## Laeuft hin und dem Spielzeug nach, bis es so nah ist; hurry = rennt.
func _get_near(close: float, hurry: bool) -> void:
	if pet.walker is PetFlyer:
		if play.can_reach(home, toy) and toy.nest() != null:
			await _perch_beside()
			return
		# Er schaut von einer Stange aus zu oder landet daneben
		if play.can_reach(home, toy):
			var beside := _spot() + (pet.spot() - _spot()).normalized() * close
			pet.walker.go(_map().nearest_free(_map().keep_inside(beside)))
		else:
			pet.walker.go_near(_bait())
		if await pet.walker.finished and not cancelled and is_instance_valid(toy):
			await look_at_point(_spot())
		return
	var goal := Vector2.INF
	var left := 9.0
	var again := 0.0
	# Im Spiel geht es flinker zur Sache als sonst
	_be_eager(EAGER if hurry else 1.25)
	while left > 0.0 and not cancelled and is_instance_valid(toy):
		var there := _spot()
		var far := pet.spot().distance_to(there)
		# Aus dem Lauf heraus kommt es noch ein Stueck weiter, bis es steht
		if far < close + (0.45 if pet.life.posture == &"run" else 0.15) and not pet.walker.is_perched():
			break
		if again <= 0.0 and (goal.distance_to(there) > 0.4 or not pet.walker.is_busy()):
			goal = there
			again = 0.35
			# Wer jagt, haelt mitten darauf zu, sonst bremst es viel zu frueh
			var stand := _map().keep_inside(there if hurry else there + (pet.spot() - there).normalized() * close)
			if not _map().is_free(stand):
				stand = _map().nearest_free(stand)
			if pet.spot().distance_to(stand) < 0.35 and not pet.walker.is_perched():
				break
			pet.walker.go(stand, NAN, false, hurry)
		var tick: float = await brain.ticked
		left -= tick
		again -= tick
		play.tire(home, BORING_PER_SECOND * tick)
	if pet.walker.is_busy() and not cancelled:
		pet.walker.stop()
	var patience := 3.0
	while pet.life.is_moving() and patience > 0.0 and not cancelled:
		patience -= await brain.ticked
	if not cancelled and is_instance_valid(toy) and _aside() > (0.7 if hurry else 0.35):
		await look_at_point(_spot())
	_be_eager(1.0)


## In der Voliere: auf die Stange, von der er am besten heran kommt, oder auf den Boden daneben.
func _perch_beside() -> void:
	var flyer := pet.walker as PetFlyer
	if _in_beak_reach(pet.model.position):
		await look_at_point(_spot())
		return
	var at := _bait()
	var best: PetFlyer.Seat
	var least := INF
	for seat: PetFlyer.Seat in flyer.seats.call():
		var pose := seat.pose().origin
		var way := pose - at
		var far := Vector2(way.x, way.z).length() + 0.7 * absf(way.y + 0.55)
		if far < least and not seat.piece.node is HangingPiece:
			least = far
			best = seat
	if best != null and (_in_beak_reach(best.pose().origin) or at.y > 1.6):
		flyer.fly_to(best, _spot())
	else:
		var away := pet.spot() - _spot()
		var beside := _spot() + (away.normalized() if away.length() > 0.05 else Vector2.DOWN) * 0.5
		flyer.go(_map().nearest_free(_map().keep_inside(beside)))
	if await flyer.finished and not cancelled and is_instance_valid(toy):
		await look_at_point(_spot())


func _in_beak_reach(from: Vector3) -> bool:
	var way := _bait() - from
	return Vector2(way.x, way.z).length() < 0.9 and way.y > -0.35 and way.y < 1.4


## Fliegt durch das Band hindurch auf die andere Seite und nimmt es dabei ein Stueck mit.
func _swoop() -> bool:
	var flyer := pet.walker as PetFlyer
	if flyer == null or toy.nest() == null or flyer.is_airborne() or not play.can_reach(home, toy):
		return false
	var there := _spot()
	var across: PetFlyer.Seat
	var most := 0.4
	for seat: PetFlyer.Seat in flyer.seats.call():
		var pose := seat.pose().origin
		var spot := Vector2(pose.x, pose.z)
		var far := (spot - pet.spot()).normalized().dot((there - pet.spot()).normalized()) + 0.2 * spot.distance_to(pet.spot())
		if far > most and not seat.piece.node is HangingPiece and spot.distance_to(pet.spot()) > 0.8:
			most = far
			across = seat
	flyer.via = _bait()
	if across != null:
		flyer.fly_to(across, there)
	else:
		flyer.go(_map().nearest_free(_map().keep_inside(there + (there - pet.spot()).normalized() * 1.0)))
	var struck := false
	var patience := 12.0
	while patience > 0.0 and not cancelled and flyer.is_busy():
		patience -= await brain.ticked
		if not is_instance_valid(toy):
			break
		if struck or not flyer.is_airborne():
			continue
		flyer.via = _bait()
		if flyer.body.position.distance_to(_bait()) < 0.75:
			struck = true
			flyer.via = Vector3.INF
			var way := Vector3(flyer._speed.x, 0.6, flyer._speed.z)
			if _will_hold:
				# Er nimmt es im Schnabel mit bis zur Landung
				_grab(3.5)
			else:
				play.guide.flick(way * 1.4)
			play.struck(home, toy, true, _tiring())
			home.effects.sparkle(&"star", _bait(), 3)
	flyer.via = Vector3.INF
	_count(struck)
	return not cancelled


## So viel flinker als sonst laeuft und dreht es sich.
func _be_eager(much: float) -> void:
	pet.walker.eager = much


## Geht ein Stueck um das Spielzeug herum und schaut es von der Seite an.
func _circle() -> void:
	var there := _spot()
	var way := (pet.spot() - there).normalized().rotated(randf_range(0.9, 1.6) * (1.0 if randf() < 0.5 else -1.0))
	var stand := _map().nearest_free(_map().keep_inside(there + way * randf_range(1.0, 1.4)))
	if await walk_to(stand) and is_instance_valid(toy):
		await look_at_point(_spot())


## Huscht ein Stueck weg und lauert von dort.
func _step_back() -> void:
	var there := _spot()
	var way := (pet.spot() - there).normalized().rotated(randf_range(-0.6, 0.6))
	var stand := _map().nearest_free(_map().keep_inside(pet.spot() + way * randf_range(1.2, 1.8)))
	if await walk_to(stand, NAN, false, true) and is_instance_valid(toy):
		await look_at_point(_spot())


## Schleicht sich geduckt an; wer den Clip nicht hat, geht einfach leise naeher.
func _creep() -> bool:
	if not pet.life.player.has_animation(&"sneak") or not _map().is_free(pet.spot().move_toward(_spot(), 0.5)):
		await _get_near(1.1, false)
		return not cancelled
	if _distance() > 1.5:
		await _get_near(1.2, false)
	if cancelled or not is_instance_valid(toy):
		return false
	if _aside() > 0.2 and not await look_at_point(_spot()):
		return false
	pet.react(&"curious", 6.0)
	var most := maxf(_distance() - 0.5, 0.0)
	return await perform_moving(&"sneak", func(t: float) -> float: return minf(Stalk.crept(t), most))


## Springt oder tatzt. Der Clip spielt wie immer; das Tier wird dabei im Sprung zum Spielzeug hin bewegt.
func _strike(what: Dictionary) -> bool:
	var clip: StringName = what.clip
	if not pet.life.player.has_animation(clip) or not is_instance_valid(toy):
		return false
	# Weiter weg kaeme es mit dem Satz gar nicht hin
	if _distance() > what.reach + what.lunge + 0.3 or pet.walker.is_perched():
		await _get_near(maxf(what.reach + what.lunge * 0.7, 0.6), true)
	if cancelled or not is_instance_valid(toy):
		return false
	if pet.walker is PetFlyer and toy.nest() != null and (toy.item as ToyData).kind == ToyData.Kind.LURE and not _in_beak_reach(pet.model.position):
		# Es ist schon weitergezogen: hinterher, statt ins Leere zu schnappen
		return await _swoop()
	if _aside() > 0.75:
		_be_eager(EAGER)
		var ok := await look_at_point(_spot())
		_be_eager(1.0)
		if not ok:
			return false
	if not _begin(clip):
		return false
	var life := pet.life
	var patience := 5.0
	while life.current_act() != clip and patience > 0.0 and not cancelled:
		patience -= await brain.ticked
	if life.current_act() != clip:
		return false
	if what.from > 0.0:
		life.player.seek(what.from, true)
		var mouth := life.get_node(^"Gesture") as AnimationPlayer
		if mouth.current_animation == String(clip) + "_mouth":
			mouth.seek(what.from, true)
	var start := pet.spot()
	var push := Vector2.ZERO
	var turn := pet.model.rotation.y
	var aimed := false
	var next := 0
	var hits: Array = what.hits
	var struck := false
	while life.current_act() == clip:
		var t := life.player.current_animation_position
		var air: Array = what.air
		if air[1] > air[0] and t >= air[0] - 0.05 and t < lerpf(air[0], air[1], 0.6):
			# Beim Absprung steht die Richtung fest; in der ersten Haelfte des Satzes lenkt es noch etwas nach
			if not aimed:
				start = pet.spot()
			if is_instance_valid(toy):
				var way := _spot() - start
				var wanted := way.normalized() * clampf(way.length() - what.reach, -0.1, what.lunge)
				push = push.lerp(wanted, 0.35) if aimed else wanted
				turn = pet.model.rotation.y + clampf(angle_difference(pet.model.rotation.y, PetWalker.yaw_to(start, _spot())), -1.0, 1.0)
			aimed = true
		if aimed and t <= air[1] + 0.1:
			var share := smoothstep(air[0], air[1], t)
			var at := start + push * share
			# Steht es schon dicht an einem Moebel, darf es davon weg springen, aber nie hinein
			if _map().is_free(at) or not _map().is_free(start) and _map().is_free(start + push):
				pet.model.position.x = at.x
				pet.model.position.z = at.y
			pet.model.rotation.y = lerp_angle(pet.model.rotation.y, turn, share * 0.5)
			pet.walker.hop = maxf(what.high, push.length() * 0.14) * 4.0 * clampf((t - air[0]) / (air[1] - air[0]), 0.0, 1.0) * clampf((air[1] - t) / (air[1] - air[0]), 0.0, 1.0)
		elif aimed:
			pet.walker.hop = 0.0
		if next < hits.size() and t >= hits[next]:
			next += 1
			if is_instance_valid(toy) and _touches(what):
				if not struck:
					struck = true
					play.struck(home, toy, true, _tiring())
				_react_of_toy(what)
		await brain.ticked
	pet.walker.hop = 0.0
	_count(struck)
	return not cancelled


## Der Versuch ist vorbei: Freude, Muehe und was PlayTime davon wissen muss. Ein Treffer ist dort schon gemeldet.
func _count(struck: bool) -> void:
	_hit = struck
	if is_instance_valid(toy):
		if not struck:
			play.struck(home, toy, false, _tiring())
		for need in toy.item.effects:
			needs.add(need, toy.item.effects[need] * SHARE * (1.0 if struck else 0.5))
	needs.add(&"energy", -ENERGY)
	if struck:
		pet.react(&"happy", 5.0)


func _tiring() -> float:
	return TIRING * lerpf(2.2, 1.0, style().keen)


func _begin(clip: StringName) -> bool:
	if cancelled:
		return false
	pet.life.act(clip)
	return true


## Sind Pfoten oder Schnauze jetzt dort, wo das Spielzeug ist?
func _touches(what: Dictionary) -> bool:
	var at := _bait()
	if pet.walker is PetFlyer:
		# Er sitzt vielleicht oben auf einer Stange
		var level := at.y - pet.model.position.y
		return _distance() < what.reach + what.wide and level > -0.45 and level < what.up and play.can_reach(home, toy)
	return (pet.spot() + _forward() * what.reach).distance_to(Vector2(at.x, at.z)) < what.wide and at.y < what.up and play.can_reach(home, toy)


## Was das Spielzeug dabei macht: Die Feder huepft weg, der Ball rollt davon, die Maus bleibt unter den Pfoten.
func _react_of_toy(what: Dictionary) -> void:
	var data := toy.item as ToyData
	if _snatches:
		if not toy.in_hand:
			toy.held_by = home
			toy.speed = Vector3.ZERO
			_carry(toy)
		return
	var side := _forward().rotated(randf_range(-0.8, 0.8))
	match data.kind:
		ToyData.Kind.LURE:
			play.guide.flick(Vector3(side.x, 1.2, side.y) * 1.6)
			if what.clip == &"play" or pet.walker is PetFlyer:
				_grab(2.2 if _will_hold else 0.8)
		ToyData.Kind.BALL:
			_nudge(2.0)
		ToyData.Kind.DRAG:
			if what.clip == &"play":
				_grab(2.2 if _will_hold else 1.0)
			elif not toy.in_hand:
				toy.push(Vector3(side.x, 1.0, side.y) * 0.9)
			else:
				play.guide.flick(Vector3(side.x, 0, side.y) * 1.5)
	home.effects.sparkle(&"star", _bait() + Vector3.UP * 0.1, 3)


## Stupst einen Ball an; in der Hand des Kindes weicht er nur ein wenig aus.
func _nudge(strength: float) -> void:
	if not is_instance_valid(toy) or not play.can_reach(home, toy):
		return
	var way := (home.global_basis * Vector3(_forward().x, 0, _forward().y)).normalized().rotated(Vector3.UP, randf_range(-0.6, 0.6))
	if toy.in_hand:
		play.guide.flick(way * strength)
	else:
		# Kleine Tiere stupsen schwaecher
		strength *= lerpf(0.7, 1.0, home.global_basis.x.length()) if toy.nest() == null else 1.0
		if toy.nest() != null:
			# Im Kaefig ist die Wand nah
			way = (toy.get_parent() as Node3D).global_basis.inverse().orthonormalized() * way
			strength *= 1.15
		toy.push(way * strength + Vector3.UP * strength * 0.4)


## Schiebt den Ball mit der Nase vor sich her.
func _dribble(times: int) -> void:
	for i in times:
		await _get_near(0.5, true)
		if cancelled or not is_instance_valid(toy) or _distance() > 0.95:
			return
		_nudge(1.7)
		play.struck(home, toy, false, TIRING * 0.6)
		_hit = true
		needs.add(&"joy", 1.5)
		await wait(0.5)


# --- festhalten --------------------------------------------------------------------------------------------------------

func _grab(seconds: float) -> void:
	toy.held_by = home
	_holding = seconds
	_keep_under_paws()


func _keep_under_paws() -> void:
	while _holding > 0.0 and is_instance_valid(toy) and toy.held_by == home:
		var tick: float = await brain.ticked
		_holding -= tick
		if not is_instance_valid(toy) or toy.held_by != home:
			break
		var at := pet.spot() + _forward() * (0.52 if toy.nest() == null else 0.66)
		if pet.walker is PetFlyer and toy.nest() != null and (toy.item as ToyData).kind == ToyData.Kind.LURE:
			# Im Schnabel
			toy.position = toy.position.lerp(pet.model.position + Vector3(_forward().x * 0.42, 0.62, _forward().y * 0.42), 1.0 - exp(-16.0 * tick))
			continue
		var there := (toy.get_parent() as Node3D).to_local(home.to_global(Vector3(at.x, 0.0, at.y)))
		var ground := toy.ground
		if not ground.is_free(Vector2(there.x, there.z), toy.radius() * 0.6):
			# Dort steht etwas: Es bleibt liegen, wo es ist
			there = toy.position
		there.y = ground.height_at(Vector2(there.x, there.z)) + toy.rest_height()
		toy.position = toy.position.lerp(there, 1.0 - exp(-16.0 * tick))
	_let_go()


func _let_go() -> void:
	_holding = 0.0
	if is_instance_valid(toy) and toy.held_by == home:
		toy.held_by = null
		if not toy.in_hand:
			toy.push(Vector3.UP * 0.2)


## Haelt es fest und bearbeitet es, wenn es wirklich gefangen ist.
func _hold(seconds: float) -> bool:
	if not _hit or not is_instance_valid(toy) or toy.held_by != home and toy.in_hand:
		return false
	_let_go()
	_grab(seconds)
	if pet.life.player.has_animation(&"knead"):
		await perform(&"knead")
	elif toy.nest() != null and pet.life.player.has_animation(&"gnaw"):
		await perform(&"gnaw")
	elif toy.nest() != null and pet.life.player.has_animation(&"nibble"):
		await perform(&"nibble")
	elif (toy.item as ToyData).kind != ToyData.Kind.BALL and pet.life.player.has_animation(&"chew"):
		pet.life.gesture(&"chew")
		await wait(minf(seconds, 2.0))
	else:
		await wait(minf(seconds, 1.5))
	return not cancelled


# --- bringen ----------------------------------------------------------------------------------------------------------

## Rennt hinterher, schnappt es und bringt es dem Kind.
func _fetch(strike: String) -> bool:
	for i in 3:
		if cancelled or not is_instance_valid(toy) or toy.in_hand:
			return false
		_snatches = true
		_be_eager(EAGER)
		# Was noch rollt, faengt es im Sprung; was liegt, hebt es auf
		await _strike(STRIKES[StringName(strike if i == 0 and strike != "" else "pounce" if toy.pace > 0.5 else "pick")])
		_snatches = false
		if is_instance_valid(toy) and toy.held_by == home:
			return await bring(toy, self)
	return false


## Traegt ein Spielzeug im Maul zum Kind und legt es davor. by = das Verhalten, das gerade laeuft.
func bring(what: LooseToy, by: PetActivity) -> bool:
	toy = what
	if what.held_by != home:
		what.held_by = home
		_carry(what)
	_be_eager(EAGER)
	pet.walker.go(home.world.spot_near_player(), NAN, false, true)
	var ok: bool = await pet.walker.finished
	_be_eager(1.0)
	if ok and not by.cancelled and is_instance_valid(what) and what.held_by == home:
		await by.look_at_point(camera_spot())
	if not is_instance_valid(what) or what.held_by != home:
		return false
	what.held_by = null
	if what.in_hand:
		return false
	var ahead := (home.global_basis * Vector3(_forward().x, 0.0, _forward().y)).normalized()
	what.push(ahead * 0.35)
	if not ok or by.cancelled:
		return false
	_brought = what
	play.has_brought(home, what)
	_hit = true
	return true


## Solange es das Spielzeug haelt, ist das im Maul.
func _carry(what: LooseToy) -> void:
	var mouth := pet.life.get_node(^"Gesture") as AnimationPlayer
	while is_instance_valid(what) and what.held_by == home:
		if mouth.current_animation != "carry":
			mouth.play(&"carry", 0.12)
		elif mouth.current_animation_position > 10.0:
			mouth.seek(2.0)
		var tick: float = await brain.ticked
		if not is_instance_valid(what) or what.held_by != home:
			break
		var ahead := Vector3(_forward().x, 0.0, _forward().y)
		var there := home.to_global(pet.mouth_position() + ahead * what.radius() * 0.55 + Vector3.DOWN * 0.01)
		what.position = what.position.lerp((what.get_parent() as Node3D).to_local(there), 1.0 - exp(-26.0 * tick))
		what.rotation.y = lerp_angle(what.rotation.y, pet.model.global_rotation.y + (PI / 2 if not what.rolls() else 0.0), 1.0 - exp(-12.0 * tick))
	if mouth.current_animation == "carry":
		# Der Schluss des Clips macht das Maul wieder zu
		mouth.seek(mouth.current_animation_length - 0.25)
