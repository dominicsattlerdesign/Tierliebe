class_name IdleLife
extends Node
## Laesst ein Tier lebendig wirken: Haltungen mit Schleife und Uebergaengen, dazu zufaelliges
## Blinzeln, Zucken und Mundgesten wie Gaehnen.
##
## Reine Darstellung ohne Spiellogik: Wann das Tier sitzt oder schlaeft, entscheidet jemand
## anderes ueber go_to(). Die Haltungen bilden eine Reihe (rennen, laufen, stehen, sitzen, schlafen); der Weg
## fuehrt immer ueber die Nachbarn. Blinzeln, Zucken und Gesten laufen auf eigenen AnimationPlayern und
## duerfen nur Knochen bewegen, die die Haltungen nicht nutzen.

## Eine Haltung ist erreicht und ihre Schleife laeuft.
signal posture_reached(posture: StringName)
## Ein Bissen ist gekaut und geschluckt; left = wie viele noch folgen.
signal bite_taken(left: int)
## Eine Runde Schlecken beim Trinken ist geschluckt; left = wie viele noch folgen.
signal sip_taken(left: int)

## AnimationPlayer aus dem GLB.
@export var player: AnimationPlayer
## Haltungen der Reihe nach, von bewegt zu schlafend. Laufen und Rennen geschehen auf der Stelle.
@export var postures: Array[StringName] = [&"run", &"walk", &"stand", &"sit", &"sleep"]
## Schleife je Haltung.
@export var loops: Array[StringName] = [&"run", &"walk", &"idle", &"sit", &"sleep"]
## Uebergang von jeder Haltung zur naechsten; einer weniger als Haltungen.
@export var transitions_down: Array[StringName] = [&"run_stop", &"walk_stop", &"sit_down", &"lie_down"]
## Derselbe Weg zurueck.
@export var transitions_up: Array[StringName] = [&"run_start", &"walk_start", &"stand_up", &"wake_up"]
@export var start_posture: StringName = &"stand"
## Diese Schleifen laufen erst zu Ende, bevor gewechselt wird (sonst rutschen die Pfoten).
@export var finish_loop_of: Array[StringName] = [&"run", &"walk"]
## Tempo in m/s, bei dem die Pfoten beim Laufen nicht rutschen; fuer alle, die das Tier bewegen.
@export var walk_speed := 0.333
## Dasselbe beim Rennen.
@export var run_speed := 1.313
## Engste Kurve beim Laufen und beim Rennen, als 1 / Radius in Metern.
@export var walk_curve_limit := 2.2
@export var run_curve_limit := 1.0
## Das ganze Tier; turn() und steer drehen es um die Hochachse. Leer = nur die Schritte, jemand anderes dreht.
@export var body: Node3D
## Winkel, fuer die es Clips zum Umdrehen gibt (turn_left_90, turn_right_90 ...).
@export var turn_angles: Array[int] = [45, 90, 180]
## In diesen Haltungen sind die Augen zu, es wird also nicht geblinzelt.
@export var eyes_closed_in: Array[StringName] = [&"sleep"]
@export var blink: StringName = &"blink"
@export var twitches: Array[StringName] = []
## Mundgesten, die im Stehen und Sitzen ab und zu von selbst kommen.
@export var random_gestures: Array[StringName] = []
## Diese Geste folgt auf das Aufwachen; leer = keine.
@export var gesture_after_sleep: StringName = &""
## Auftritt, wenn das Tier nach dem Schlafen wieder steht, etwa sich strecken; leer = keiner.
@export var act_after_sleep: StringName = &""
## Einmalige Auftritte wie der Freudentanz beginnen und enden in dieser Haltung.
@export var act_posture: StringName = &"stand"
## Clips fuers Fressen: hinunter, ein Bissen (wird wiederholt), wieder hoch. Gibt es zu einem Auftritt eine
## Mundgeste mit der Endung "_mouth", laeuft sie von selbst mit.
@export var eat_clips: Array[StringName] = [&"eat_start", &"eat_bite", &"eat_stop"]
## Dasselbe fuers Trinken.
@export var drink_clips: Array[StringName] = [&"drink_start", &"drink_lap", &"drink_stop"]
## Diese Geste folgt auf das Fressen und Trinken; leer = keine.
@export var gesture_after_eating: StringName = &"lick"
## Kuerzeste und laengste Pause in Sekunden.
@export var blink_pause := Vector2(1.8, 5.5)
@export var twitch_pause := Vector2(4.0, 11.0)
@export var gesture_pause := Vector2(12.0, 28.0)
@export_range(0.0, 1.0, 0.05) var double_blink_chance := 0.2
## Weicher Wechsel zwischen Schleife und Uebergang in Sekunden.
@export_range(0.0, 1.0, 0.05) var blend_time := 0.25
## Schaltet alles ab, etwa wenn spaeter eine andere Animation das Tier steuert.
@export var active := true:
	set(value):
		active = value
		if is_node_ready():
			_apply_active()

## Aktuelle Haltung; waehrend eines Uebergangs noch die alte.
var posture: StringName:
	get:
		return postures[_current]

## Gewuenschte Kurve beim Laufen und Rennen als 1 / Radius in Metern; positiv = nach links, 0 = geradeaus.
## Das Tier biegt weich ein und nimmt hoechstens die engste Kurve, die zum Tempo passt.
var steer := 0.0

var _curve := 0.0
var _curve_goal := 0.0
var _current := 0
var _target := -1
## Haltung, zu der gerade gewechselt wird; -1 = kein Uebergang.
var _next := -1
## Gewuenschter Auftritt, der auf act_posture wartet, und ob gerade einer laeuft.
var _act: StringName = &""
var _acting := false
## Hat geschlafen und seitdem noch nicht wieder gestanden.
var _slept := false
## Clips, die nach dem laufenden Auftritt noch folgen.
var _act_queue: Array[StringName] = []
## Drehung des naechsten bzw. laufenden Auftritts im Bogenmass und wie viel davon schon geschehen ist.
var _turn := 0.0
var _turned := 0.0
var _blink_player: AnimationPlayer
var _twitch_player: AnimationPlayer
var _gesture_player: AnimationPlayer
var _blink_in := 1.0
var _twitch_in := 3.0
var _gesture_in := 10.0
var _last_position := 0.0


func _ready() -> void:
	_blink_player = _make_overlay("Blink")
	_twitch_player = _make_overlay("Twitch")
	_gesture_player = _make_overlay("Gesture")
	_current = maxi(postures.find(start_posture), 0)
	if _target < 0:
		_target = _current
	player.animation_finished.connect(_on_animation_finished)
	_apply_active()


## Wechselt in eine Haltung. Ein laufender Uebergang wird erst beendet.
func go_to(new_posture: StringName) -> void:
	var index := postures.find(new_posture)
	if index < 0:
		push_warning("IdleLife: Haltung '%s' gibt es nicht." % new_posture)
		return
	_target = index
	_act = &""
	stop_eating()
	if not _acting:
		_act_queue.clear()
	_try_step()


## Spielt einmal eine Ganzkoerper-Animation wie den Freudentanz. Das Tier geht dafuer erst in act_posture
## und bleibt danach dort.
func act(animation: StringName) -> void:
	if not player.has_animation(animation):
		push_warning("IdleLife: Animation '%s' fehlt." % animation)
		return
	if _acting:
		return
	go_to(act_posture)
	_act = animation
	_turn = 0.0
	if _current == _target:
		_try_step()


## Frisst etwas vom Boden direkt vor den Pfoten: bueckt sich, nimmt so viele Bissen und richtet sich wieder auf.
func eat(bites := 3) -> void:
	_consume(eat_clips, bites)


## Trinkt etwas vom Boden direkt vor den Pfoten; sips = Runden zu je vier Zungenschlaegen.
func drink(sips := 3) -> void:
	_consume(drink_clips, sips)


## clips: hinunter, Wiederholung, wieder hoch.
func _consume(clips: Array[StringName], times: int) -> void:
	if _acting or times < 1:
		return
	act(clips[0])
	if _act == clips[0] or current_act() == clips[0]:
		_act_queue.clear()
		for i in times:
			_act_queue.append(clips[1])
		_act_queue.append(clips[2])


## Hoert nach dem laufenden Bissen oder Schluck auf zu fressen oder zu trinken.
func stop_eating() -> void:
	if is_eating() or is_drinking():
		_act_queue = _act_queue.filter(func(clip: StringName) -> bool: return clip != eat_clips[1] and clip != drink_clips[1])


## Frisst gerade, vom Buecken bis zum Aufrichten.
func is_eating() -> bool:
	return current_act() in eat_clips


## Trinkt gerade, vom Buecken bis zum Aufrichten.
func is_drinking() -> bool:
	return current_act() in drink_clips


## Dreht sich mit kleinen Schritten auf der Stelle um; positiv = nach links. Bei den Winkeln aus turn_angles
## stehen die Pfoten dabei still, dazwischen wird der naechste Clip genommen und sie rutschen etwas.
func turn(degrees: float) -> void:
	if _acting or is_zero_approx(degrees):
		return
	var nearest := turn_angles[0]
	for angle in turn_angles:
		if absf(angle - absf(degrees)) < absf(nearest - absf(degrees)):
			nearest = angle
	var clip := StringName("turn_%s_%d" % ["left" if degrees > 0.0 else "right", nearest])
	if not player.has_animation(clip):
		push_warning("IdleLife: Animation '%s' fehlt." % clip)
		return
	go_to(act_posture)
	_act = clip
	_turn = deg_to_rad(degrees)
	if _current == _target:
		_try_step()


## Tempo in m/s, das zu den Pfoten passt, auch beim Anlaufen und Anhalten; damit bewegt das Spiel das Tier vorwaerts.
func current_speed() -> float:
	if _acting:
		return 0.0
	var from := _speed_in(posture)
	if _next < 0 or player.current_animation_length <= 0.0:
		return from
	return lerpf(from, _speed_in(postures[_next]), smoothstep(0.0, 1.0, player.current_animation_position / player.current_animation_length))


## Kurve, die das Tier gerade geht (1 / Radius, positiv = links).
func current_curve() -> float:
	return _curve


## Dieselbe Kurve im Verhaeltnis zur engsten moeglichen, -1 bis 1.
func curve_share() -> float:
	return clampf(_curve / _curve_limit(), -1.0, 1.0)


## Laeuft oder rennt gerade, auch beim Anlaufen und Abbremsen, aber nicht mehr auf dem Weg in den Stand.
func is_moving() -> bool:
	return not _acting and _speed_in(heading_for()) > 0.0


func _curve_limit() -> float:
	return remap(clampf(current_speed(), walk_speed, run_speed), walk_speed, run_speed, walk_curve_limit, run_curve_limit)


func _follow_curve(delta: float) -> void:
	var limit := _curve_limit()
	var ease_in := 1.0 - exp(-delta * 7.0)
	_curve_goal = lerpf(_curve_goal, clampf(steer, -limit, limit) if is_moving() else 0.0, ease_in)
	_curve = lerpf(_curve, _curve_goal, ease_in)
	if body:
		body.rotate_y(_curve * current_speed() * delta)


func _speed_in(which: StringName) -> float:
	return walk_speed if which == &"walk" else run_speed if which == &"run" else 0.0


## Augen offen und nicht dabei einzuschlafen.
func is_awake() -> bool:
	return _eyes_free()


func is_gesturing() -> bool:
	return is_node_ready() and _gesture_player.is_playing()


func is_acting() -> bool:
	return _acting


## Name des laufenden Auftritts, sonst leer.
func current_act() -> StringName:
	return player.current_animation if _acting else &""


## Haltung, die gilt oder in die gerade gewechselt wird.
func heading_for() -> StringName:
	return postures[_next] if _next >= 0 else posture


func _try_step() -> void:
	if is_node_ready() and active and _next < 0 and not _acting and not _must_finish_loop():
		_step()


## Spielt eine Mundgeste (gaehnen, hecheln, kauen, schlecken) ueber die laufende Haltung.
## Gibt false zurueck, wenn das Tier schlaeft oder gerade eine andere Geste laeuft.
func gesture(animation: StringName) -> bool:
	if not is_node_ready() or not active or not _eyes_free() or _gesture_player.is_playing():
		return false
	_play(_gesture_player, animation)
	return true


func _process(delta: float) -> void:
	_follow_curve(delta)
	if _acting and _turn != 0.0 and player.is_playing():
		_turn_to(smoothstep(0.0, 1.0, player.current_animation_position / player.current_animation_length))
	if _next < 0 and not _acting and _target != _current:
		# Auf das Ende der Laufschleife oder einer Geste gewartet
		if not _must_finish_loop() or player.current_animation_position < _last_position:
			_step()
	_last_position = player.current_animation_position if player.is_playing() else 0.0
	_gesture_in -= delta
	if _gesture_in <= 0.0 and not random_gestures.is_empty():
		if _next < 0 and not _acting and not loops[_current] in finish_loop_of:
			gesture(random_gestures.pick_random())
		_gesture_in = randf_range(gesture_pause.x, gesture_pause.y)
	_blink_in -= delta
	if _blink_in <= 0.0:
		if _eyes_free() and not _gesture_player.is_playing():
			_play(_blink_player, blink)
		var again := randf() < double_blink_chance
		_blink_in = 0.45 if again else randf_range(blink_pause.x, blink_pause.y)
	_twitch_in -= delta
	if _twitch_in <= 0.0 and not twitches.is_empty() and not _gesture_player.is_playing():
		_play(_twitch_player, twitches.pick_random())
		_twitch_in = randf_range(twitch_pause.x, twitch_pause.y)


## Einen Schritt Richtung Ziel gehen oder die Schleife der aktuellen Haltung spielen.
func _step() -> void:
	if _act and _current == _target and posture == act_posture:
		_acting = true
		_turned = 0.0
		var clip := _act
		_act = &""
		_play_act(clip, _blend())
		return
	var ahead := _current + signi(_target - _current)
	if _current == _target or _gesture_blocks(ahead):
		_next = -1
		if player.current_animation != loops[_current]:
			_play(player, loops[_current], _blend())
			if _current == _target:
				posture_reached.emit(posture)
	elif _target > _current:
		_next = _current + 1
		_play(player, transitions_down[_current], _blend())
	else:
		_next = _current - 1
		_play(player, transitions_up[_next], blend_time)


func _on_animation_finished(finished: StringName) -> void:
	if active and _acting and not _act_queue.is_empty():
		if finished == eat_clips[1]:
			bite_taken.emit(_act_queue.count(eat_clips[1]))
		elif finished == drink_clips[1]:
			sip_taken.emit(_act_queue.count(drink_clips[1]))
		_play_act(_act_queue.pop_front(), 0.0)
	elif active and _acting:
		_acting = false
		if finished in [eat_clips[2], drink_clips[2]] and gesture_after_eating:
			gesture(gesture_after_eating)
		_turn_to(1.0)
		_turn = 0.0
		_step()
	elif active and _next >= 0:
		var slept := posture in eyes_closed_in
		_slept = _slept or slept
		_current = _next
		_next = -1
		if slept and _target == _current and gesture_after_sleep:
			gesture(gesture_after_sleep)
		if _slept and posture == act_posture:
			_slept = false
			# Nur wer stehen bleiben will, streckt sich; wer weiter soll, laeuft gleich los
			if _target == _current and not _act and act_after_sleep:
				_act = act_after_sleep
				_turn = 0.0
		_step()


## Auftritt samt passender Mundgeste. Die geht vor, damit sie genau im Takt des Koerpers laeuft.
func _play_act(clip: StringName, blend: float) -> void:
	_play(player, clip, blend)
	var mouth := StringName(clip + "_mouth")
	if _gesture_player.has_animation(mouth):
		# Eine andere Geste (etwa Gaehnen) klingt kurz aus, sonst schnappen Lider und Mund zu
		var fade := 0.15 if _gesture_player.is_playing() and _gesture_player.current_animation != mouth else 0.0
		if fade == 0.0:
			_gesture_player.stop()
		_gesture_player.play(mouth, fade, player.speed_scale)


## Dieselbe Kurve wie in foxbuild/postures.py turn(), sonst rutschen die Pfoten.
func _turn_to(progress: float) -> void:
	if body and _turn != 0.0:
		body.rotate_y(_turn * progress - _turned)
		_turned = _turn * progress


## Laufschleifen beginnen und enden genau in der Pose des Uebergangs, Ueberblenden wuerde die Pfoten ziehen.
func _blend() -> float:
	return 0.0 if loops[_current] in finish_loop_of else blend_time


func _must_finish_loop() -> bool:
	return _next < 0 and _target != _current and loops[_current] in finish_loop_of \
			and player.is_playing() and player.current_animation == loops[_current]


## Gesten bewegen auch die Lider; vor dem Einschlafen muessen sie fertig sein.
func _gesture_blocks(index: int) -> bool:
	return postures[index] in eyes_closed_in and _gesture_player.is_playing()


func _eyes_free() -> bool:
	if posture in eyes_closed_in:
		return false
	return _next < 0 or not postures[_next] in eyes_closed_in


func _apply_active() -> void:
	set_process(active)
	if not active:
		# Angefangenes Blinzeln oder Zucken laeuft zu Ende, damit kein Auge halb offen bleibt
		player.pause()
	elif _next >= 0 or _acting:
		player.play()
	else:
		_step()
		if not player.is_playing():
			player.play()


func _play(target: AnimationPlayer, animation: StringName, blend := -1.0) -> void:
	if target.has_animation(animation):
		target.play(animation, blend)
	else:
		push_warning("IdleLife: Animation '%s' fehlt." % animation)


func _make_overlay(overlay_name: String) -> AnimationPlayer:
	var overlay := AnimationPlayer.new()
	overlay.name = overlay_name
	add_child(overlay)
	overlay.root_node = overlay.get_path_to(player.get_node(player.root_node))
	for library in player.get_animation_library_list():
		overlay.add_animation_library(library, player.get_animation_library(library))
	return overlay
