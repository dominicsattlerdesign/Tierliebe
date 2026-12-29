class_name RoomSounds
extends Node
## Alle Toene des Spiels. Hoert auf die Signale der anderen Teile; ohne diesen Knoten laeuft alles stumm weiter.

signal mode_changed(mode: Mode)

## Ein Tier hat etwas von sich gegeben; andere Tiere hoeren das, auch wenn der Ton aus ist.
signal voiced(home: PetHome, sound: String)

enum Mode { ALL, NO_MUSIC, SILENT }

const FOLDER := "res://game/audio/%s.wav"
## Stimmen: <voice des Tiers>_happy_1 bis 3, _sad und _yawn.
const HAPPY := ["_happy_1", "_happy_2", "_happy_3"]
## Spielzeug, das klingt.
const TOYS: Dictionary[StringName, String] = {&"toy_bell": "jingle", &"toy_hanging": "rattle", &"toy_nibble": "gnaw", &"pig_toy_ball": "jingle", &"cat_toy_ball": "jingle"}
const VOICES := 8
const FADE_SECONDS := 3.0
## Wer Hufe hat, den hoert man gehen: Schleife -> Anteile, bei denen ein Huf aufsetzt.
const HOOVES: Dictionary[StringName, Array] = {&"walk": [0.0, 0.25, 0.5, 0.75], &"run": [0.0, 0.5], &"gallop": [0.0, 0.22, 0.44]}

@export var shop: Shop
@export var decorator: Decorator
@export var music_db := -17.0

var visited: PetHome
var mode := Mode.ALL:
	set(value):
		mode = value
		_apply_mode()
		mode_changed.emit(mode)

## Spielmusik und Schlafmusik, weich ueberblendet: 0 = wach, 1 = schlaeft.
var _music := AudioStreamPlayer.new()
var _sleep_music := AudioStreamPlayer.new()
var _drowsy := 0.0
var _players: Array[AudioStreamPlayer] = []
## Toene, die sich nicht ueberschlagen sollen: Name -> frueheste naechste Zeit.
var _quiet_until: Dictionary[String, float] = {}
var _clock := 0.0
var _hoof_share := -1.0
## In diesem Zuhause dreht sich gerade ein Laufrad.
var _wheel_home: PetHome


func _ready() -> void:
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_add_music(_music, "music")
	_add_music(_sleep_music, "music_sleep")
	_connect_all.call_deferred()
	_apply_mode()


func _add_music(player: AudioStreamPlayer, file: String) -> void:
	var stream := load(FOLDER % file) as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	player.stream = stream
	add_child(player)


func _connect_all() -> void:
	shop.bought.connect(func(_item: ItemData) -> void: play("buy"))
	decorator.said.connect(func(_text: String) -> void: play("no"))
	decorator.selected_changed.connect(func(piece: Furnishing.Placed) -> void:
		if piece != null:
			play("tap"))
	# Jeder Knopf klickt, auch die spaeter erzeugten
	get_tree().node_added.connect(_watch_button)
	for button in get_tree().root.find_children("*", "Button", true, false):
		_watch_button(button)


## Hoert einem Tier und allem um es herum zu.
func listen_to(home: PetHome) -> void:
	home.care.stroked.connect(_on_stroked.bind(home))
	home.care.sparkled.connect(func(kind: StringName, _at: Vector3, _count: int) -> void:
		if kind != &"foam":
			play("sparkle", 0.25))
	home.care.poured.connect(func(what: StringName) -> void: play("pour_" + what))
	if home is Aquarium:
		home.feeding_place().splashed.connect(func(_at: Vector2) -> void: play("drip", 0.07, _distance_db(home)))
	var toy_play := home.brain.get_node_or_null(^"UseToy")
	if toy_play != null:
		toy_play.begun.connect(func(item: ItemData) -> void: _on_toy(item, home))
	var mimic := home.brain.get_node_or_null(^"Mimic")
	if mimic != null:
		mimic.spoke.connect(_on_spoke.bind(home))
	if home.toys != null:
		home.toys.bounced.connect(func(strength: float) -> void: play("bounce", 0.06, linear_to_db(clampf(strength / 3.0, 0.08, 1.0)) + _distance_db(home)))
	home.bond.level_up.connect(func(_level: int) -> void: play("level"))
	home.furnishing.changed.connect(func() -> void:
		if decorator.active and decorator.furnishing == home.furnishing:
			play("place", 0.1))
	home.brain.find(^"Beg").asking.connect(func(_need: StringName) -> void: _say(home, "_sad"))
	home.pet.life.player.animation_started.connect(_on_animation.bind(home))
	(home.pet.life.get_node(^"Gesture") as AnimationPlayer).animation_started.connect(func(clip: StringName) -> void:
		if clip == &"yawn":
			_say(home, "_yawn")
		elif clip == &"purr" or clip == &"pant" and home == visited:
			play(String(clip), 0.0, _distance_db(home)))


## Wen man gerade nicht besucht, hoert man nur leise.
func _distance_db(home: PetHome) -> float:
	return 0.0 if home == visited or visited == null else -12.0


## Laesst ein Tier etwas sagen.
func _say(home: PetHome, what: String, pause := 0.0) -> void:
	var sound := home.animal.voice + what
	play(sound, pause, _distance_db(home), home.animal.voice_pitch)
	voiced.emit(home, sound)


func _on_toy(item: ItemData, home: PetHome) -> void:
	var sound: String = TOYS.get(item.id, "")
	if sound == "":
		return
	for i in 3:
		await get_tree().create_timer(0.6).timeout
		if home.brain.is_doing(^"UseToy"):
			play(sound, 0.0, _distance_db(home))
			voiced.emit(home, sound)


## Der Papagei macht einen Ton nach: derselbe, nur in seiner Stimmlage.
func _on_spoke(sound: String, home: PetHome) -> void:
	for i in 1 if sound.begins_with("chirp") else 2:
		await get_tree().create_timer(0.35 if i == 0 else 1.05).timeout
		if home.pet.life.current_act() == &"talk":
			play(sound, 0.0, _distance_db(home), 1.0 if sound.begins_with("chirp") else 1.35)
	voiced.emit(home, sound)


func _watch_button(node: Node) -> void:
	if node is Button and not node.pressed.is_connected(_click):
		node.pressed.connect(_click)


func _click() -> void:
	play("tap", 0.05)


## pause = so lange (Sekunden) kommt derselbe Ton nicht noch einmal.
func play(sound: String, pause := 0.0, volume_db := 0.0, pitch := 1.0) -> void:
	if mode == Mode.SILENT or _clock < _quiet_until.get(sound, 0.0):
		return
	_quiet_until[sound] = _clock + pause
	for player in _players:
		if not player.playing:
			player.stream = load(FOLDER % sound)
			player.volume_db = volume_db
			player.pitch_scale = randf_range(0.95, 1.06) * pitch
			player.play()
			return


func _on_animation(clip: StringName, home: PetHome) -> void:
	match clip:
		&"eat_bite":
			play("munch", 0.0, _distance_db(home))
		&"drink_lap":
			play("lap", 0.0, _distance_db(home))
		&"wheel":
			_wheel_home = home
		&"bubbles":
			play("bubbles", 0.0, _distance_db(home))
		&"sniff", &"gnaw", &"groom":
			if home == visited:
				play(String(clip))
		&"scratch", &"knead":
			play("scratch", 0.0, _distance_db(home))
		&"jump_down":
			play("place", 0.0, _distance_db(home) - 8.0)
		&"browse", &"hay", &"graze":
			play("hay", 0.0, _distance_db(home))
		&"wheek", &"meow", &"bark", &"whinny":
			_say(home, "_call")
		&"snort":
			play("snort", 0.0, _distance_db(home))
		&"take_off", &"flap":
			play("flutter", 0.0, _distance_db(home))
		&"chirp":
			_say(home, ["_song_1", "_song_2"].pick_random())
		&"pump":
			play("creak", 0.5, _distance_db(home))
		&"joy", &"play":
			_say(home, HAPPY.pick_random(), 1.0)


func _on_stroked(tool: ItemData, home: PetHome) -> void:
	if tool != null and home.host() is Aquarium:
		play("wipe", 0.38)
		return
	if tool == null:
		play("pet", 0.35)
	elif tool.is_consumable():
		play("foam", 0.4)
	elif tool.id == &"bird_mister":
		play("spray", 0.33)
	else:
		play("brush", 0.28)
	if tool == null and randf() < 0.004:
		_say(home, HAPPY.pick_random(), 3.0)


func _process(delta: float) -> void:
	_clock += delta
	var asleep := visited != null and visited.pet.life != null and visited.pet.life.posture == &"sleep"
	if asleep and not visited.animal.swims:
		play("breath", 4.0)
	if visited != null and visited.pet.walker is PetFlyer and visited.pet.life.player.current_animation == &"fly":
		play("flutter", 0.34, -4.0)
	if visited != null and visited.pet.life is PonyLife:
		_trot(visited.pet.life)
	if _wheel_home != null:
		if _wheel_home.pet.life.player.current_animation == &"wheel":
			play("wheel", 0.42, _distance_db(_wheel_home) * 1.5)
		else:
			_wheel_home = null
	_drowsy = move_toward(_drowsy, 1.0 if asleep else 0.0, delta / FADE_SECONDS)
	_mix_music()


## Leises Hufgetrappel im Takt der Beine.
func _trot(life: IdleLife) -> void:
	var clip := StringName(life.player.current_animation)
	var share := life.player.current_animation_position / life.player.current_animation_length if HOOVES.has(clip) else -1.0
	if share >= 0.0 and _hoof_share >= 0.0:
		for beat: float in HOOVES[clip]:
			if share >= beat and _hoof_share < beat or share < _hoof_share and beat == 0.0:
				play("hoof", 0.0, -5.0)
				break
	_hoof_share = share


func _mix_music() -> void:
	for entry: Array in [[_music, cos(_drowsy * PI / 2)], [_sleep_music, sin(_drowsy * PI / 2)]]:
		var player: AudioStreamPlayer = entry[0]
		var audible: bool = mode == Mode.ALL and entry[1] > 0.001
		player.volume_db = music_db + linear_to_db(maxf(entry[1], 0.001))
		if player.playing != audible:
			player.playing = audible


func _apply_mode() -> void:
	if _sleep_music.is_inside_tree():
		_mix_music()
	if mode == Mode.SILENT:
		for player in _players:
			player.stop()


func next_mode() -> void:
	mode = ((mode + 1) % Mode.size()) as Mode


func to_save() -> Dictionary:
	return {"mode": mode}


func from_save(saved: Dictionary) -> void:
	mode = clampi(int(saved.get("mode", 0)), 0, Mode.size() - 1) as Mode
