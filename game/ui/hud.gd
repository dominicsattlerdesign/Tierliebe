class_name Hud
extends CanvasLayer
## Die Oberflaeche ueber dem Raum: Beduerfnisse, Muenzen, Pflegeknoepfe, Shop, Inventar und Einrichten.
## Entscheidet nichts selbst, sondern ruft Care, RoomHand und Decorator auf. Zeigt immer das Tier, das man besucht.

## Ein anderes Tier wurde ausgesucht.
signal visit_wanted(home: PetHome)

const DECORATE_HINT := "Tippe etwas an und zieh es an seinen Platz. Die Pfeile zeigen, von welcher Seite es benutzt wird."
## Hoehe der Hinweise; so breit sind die Knoepfe rechts.
const HINT_TOP := 132.0
const SIDE_WIDTH := 108.0

## Pflegeknoepfe: Symbol und Aufschrift. Welche ein Tier hat, steht in AnimalData.interactions.
const CARE_BUTTONS: Dictionary[StringName, Array] = {
	&"feed": ["bowl_dry", "Füttern"], &"drink": ["drop", "Trinken"], &"pet": ["hand", "Streicheln"], &"brush": ["brush", "Pflegen"],
	&"play": ["toy_ball", "Spielen"], &"toys": ["toy_busy", "Allein spielen"], &"wheel": ["wheel_wood", "Laufrad"], &"hay": ["pig_hay_rack", "Heu"],
	&"tricks": ["trick_paw", "Tricks"], &"agility": ["dog_hurdle", "Parcours"], &"lead": ["pony_lead", "Führen"],
	&"scratch": ["cat_scratch_post", "Kratzen"], &"climb": ["cat_tree_big", "Klettern"], &"warmth": ["warmth", "Wärme"],
	&"swing": ["swing_bird", "Schaukeln"], &"talk": ["note", "Plappern"], &"fly": ["free_flight", "Freiflug"],
	&"bedding": ["litter_paper", "Einstreu"], &"watch": ["pet_goldfish", "Zuschauen"], &"clean": ["sponge", "Putzen"],
	&"water": ["drop", "Wasser"], &"gravel": ["gravel_color", "Boden"], &"light": ["light_color", "Licht"], &"sleep": ["moon", "Schlafen"],
}

## Was ein Tier dem Kind sagt, wenn etwas fehlt.
const ASKING: Dictionary[StringName, String] = {
	&"hunger": "%s hat Hunger.", &"thirst": "%s hat Durst.", &"water": "%s wünscht sich frisches Wasser.", &"warmth": "%s ist kalt. Stell die Wärmelampe ein.",
}

@export var state: GameState
@export var hand: RoomHand
@export var decorator: Decorator
@export var rig: FollowCamera
@export var sounds: RoomSounds
@export var meetings: Meetings

## Kleine Bildrate unten links, nur zum Testen auf dem Handy.
var show_frame_rate := false

## Dafuer muss ein Vogel, der gerade frei fliegt, erst nach Hause, und wer im Garten wohnt, hinaus.
const AT_HOME: Array[StringName] = [&"feed", &"drink", &"toys", &"swing", &"sleep", &"agility"]

var home: PetHome
var care: Care
var outdoors: Outdoors
var tray := ItemTray.new()
## Was ein Tier vorfuehren kann.
var tricks := TrickTray.new()
## Die Waermelampe im Terrarium.
var warmth := WarmthTray.new()
var panel := ItemPanel.new()
var friends := FriendsPanel.new()
var names := NameDialog.new()
var looks := LookEditor.new()
var moving_in := MovingIn.new()
var tags := NameTags.new()
var tasks := TasksPanel.new()

var _root := MarginContainer.new()
var _badges: Dictionary[StringName, NeedBadge] = {}
var _coins: Label
var _hearts: Label
var _bond_bar: ProgressBar
var _hint: Label
var _hint_box: PanelContainer
var _hint_tween: Tween
var _care_bar: HBoxContainer
var _decor_bar: HBoxContainer
## Solange das Kind ein Spielzeug fuehrt: ablegen oder wegraeumen.
var _toy_bar: HBoxContainer
## Solange es am Strick geht.
var _lead_bar: HBoxContainer
var _guide: ToyGuide
var _badge: Label
var _flying: Array = []
## Was dran ist, sobald er zu Hause ist.
var _after_home: StringName
var _side: VBoxContainer
var _buttons: Dictionary[StringName, Button] = {}
var _needs_row := HBoxContainer.new()
var _pets_row := HBoxContainer.new()
## Alle, die im selben Aquarium leben.
var _mates_row := HBoxContainer.new()
var _homes: Array[PetHome] = []


func _ready() -> void:
	var base := Control.new()
	base.theme = UiLook.theme()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	tags.is_quiet = func() -> bool: return decorator.active
	base.add_child(tags)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.add_child(_root)
	_fit_screen()
	get_viewport().size_changed.connect(_fit_screen)
	get_viewport().size_changed.connect(_show_pets, CONNECT_DEFERRED)
	_build_needs()
	_build_side()
	_build_bottom()
	_build_hint()

	panel.inventory = state.inventory
	panel.shop = state.shop
	base.add_child(panel)
	friends.relationships = meetings.relationships
	friends.homes = _homes
	base.add_child(friends)
	base.add_child(tasks)
	base.add_child(moving_in)
	names.book = state.book
	base.add_child(names)
	names.look_wanted.connect(restyle)
	base.add_child(looks)
	friends.rename_wanted.connect(rename)
	panel.book = state.book
	panel.rename_wanted.connect(func(pet: PetBook.Entry) -> void: rename(_living(pet)))
	panel.visit_wanted.connect(func(pet: PetBook.Entry) -> void:
		panel.close()
		visit_wanted.emit(_living(pet)))
	state.book.renamed.connect(_on_renamed)
	state.book.repainted.connect(func(pet: PetBook.Entry) -> void:
		_living(pet).pet.show_colors()
		_on_renamed(pet))
	panel.said.connect(say)
	panel.use_wanted.connect(_use_from_inventory)
	panel.get_parent().move_child(_hint_box.get_parent(), -1)
	# Aussuchen und die Namensfrage liegen ueber allem, auch ueber den Hinweisen
	base.move_child(looks, -1)
	base.move_child(names, -1)

	state.inventory.coins_changed.connect(func(coins: int) -> void: _coins.text = str(coins))
	state.inventory.changed.connect(tray.refresh)
	decorator.said.connect(say)
	decorator.selected_changed.connect(_show_selected)
	hand.food_bowl_tapped.connect(func() -> void: _open_tray(&"feed"))
	hand.tool_changed.connect(_show_tool)
	_build_frame_rate.call_deferred()


## Ein Tier ist da: Hoert ihm zu und bietet es zum Wechseln an.
func add_home(new_home: PetHome) -> void:
	_homes.append(new_home)
	tags.add_home(new_home)
	new_home.needs.changed.connect(func(need: StringName, value: float) -> void:
		if home == new_home:
			_badges[need].show_value(value))
	new_home.bond.grew.connect(func(_points: float) -> void:
		if home == new_home:
			_show_bond())
	new_home.bond.level_up.connect(func(level: int) -> void: say("%s und du: Herz-Stufe %d!" % [new_home.pet_name, level], 5.0))
	new_home.care.said.connect(say)
	var practice := new_home.brain.get_node_or_null(^"Tricks") as PracticeTricks
	if practice != null:
		practice.tried.connect(func(trick: TrickData, worked: bool) -> void:
			say(trick.tells % new_home.pet_name if worked else "%s überlegt noch. Probiert es gleich noch einmal!" % new_home.pet_name, 3.0)
			tricks.refresh())
		practice.learned.connect(func(trick: TrickData) -> void:
			say("%s kann jetzt „%s“!" % [new_home.pet_name, trick.title], 5.0)
			tricks.refresh())
	new_home.brain.find(^"Beg").asking.connect(func(need: StringName) -> void:
		# Ein ganzer Schwarm soll nicht durcheinanderrufen: Mitbewohner melden sich nur, wenn man bei ihnen ist
		if new_home.host() == new_home or home.host() == new_home.host():
			say(ASKING[need] % new_home.pet_name, 4.0))
	var walk := new_home.brain.get_node_or_null(^"Lead") as Lead
	if walk != null:
		new_home.outing.led_changed.connect(func() -> void:
			if home == new_home:
				_show_leading())
		walk.set_off.connect(func() -> void: say("Leg den Finger auf die Hufspuren und zieh %s am Strick mit." % new_home.pet_name, 7.0))
		walk.reached.connect(func(station: int) -> void: say(["%s spitzt die Ohren. Weiter geht es!", "Die Hälfte ist geschafft! %s ist stolz.", "Gleich seid ihr wieder an der Weide, %s!"][station - 1] % new_home.pet_name, 3.0))
		walk.came_back.connect(func(whole: bool) -> void: say(("Was für ein schöner Spaziergang! %s kuschelt sich an dich." if whole else "%s ist wieder auf der Weide.") % new_home.pet_name, 5.0))
	if new_home is Aviary:
		new_home.flight_changed.connect(_show_flight)
		new_home.came_home.connect(func() -> void:
			if home == new_home and _after_home != &"" and not decorator.active:
				_care_pressed(_after_home))
	_show_pets()


## Das Kind moechte einem Tier einen anderen Namen geben.
func rename(which: PetHome) -> void:
	names.ask(which.profile, which.animal, true)


## Und es soll anders aussehen.
func restyle(pet: PetBook.Entry) -> void:
	var look := await looks.change(pet, _living(pet).animal)
	if not look.is_empty():
		state.book.paint(pet, look)


func _on_renamed(pet: PetBook.Entry) -> void:
	tags.show_name(pet)
	_show_pets()
	friends.refresh()
	panel.refresh()


## Das Tier zu einem Eintrag im Buch.
func _living(pet: PetBook.Entry) -> PetHome:
	for other in _homes:
		if other.profile == pet:
			return other
	return null


## Zeigt Werte und Knoepfe dieses Tieres.
func use_home(new_home: PetHome) -> void:
	_close_tray()
	if decorator.active:
		_toggle_decorating()
	home = new_home
	care = home.care
	tray.habitat = habitat().id
	for child in _needs_row.get_children():
		_needs_row.remove_child(child)
		child.queue_free()
	_badges.clear()
	for need in home.needs.list:
		_badges[need.id] = NeedBadge.new(need)
		_needs_row.add_child(_badges[need.id])
	for what in CARE_BUTTONS:
		_buttons[what].visible = what in home.animal.interactions
		_buttons[what].icon = home.animal.button_icons.get(what, UiLook.icon(CARE_BUTTONS[what][0]))
	for i in home.animal.interactions.size():
		_care_bar.move_child(_buttons[home.animal.interactions[i]], i)
	_care_bar.reset_size()
	_after_home = &""
	_show_leading()
	_show_flight()
	show_state()
	_show_pets()


## Was man hier aufstellt und kauft: im Garten alles fuer den Garten, sonst das Zuhause des Tiers. Wer draussen wohnt,
## ist im Haus nur zu Besuch.
func habitat() -> HabitatData:
	if outdoors != null and outdoors.is_shown:
		return Garden.HABITAT
	return (_homes[0] if home.animal.habitat.lives_outside else home).animal.habitat


## Verbindet den Knopf zwischen Haus und Garten.
func use_outdoors(which: Outdoors) -> void:
	outdoors = which
	hand.outdoors = which
	outdoors.said.connect(say.bind(4.0))
	outdoors.changed.connect(func(_out: bool) -> void:
		_close_tray()
		if decorator.active:
			_toggle_decorating()
		_show_pets()
		_show_place())
	outdoors.arrived.connect(func(who: PetHome) -> void:
		if home == who and _after_home != &"" and not decorator.active:
			_care_pressed(_after_home))
	_show_place()


## Der Knopf sagt, wohin es geht.
func _show_place() -> void:
	var out := outdoors.is_shown
	_buttons[&"place_garden"].icon = UiLook.icon("place_house" if out else "place_garden")
	_buttons[&"place_garden"].text = "Haus" if out else "Garten"
	decorator.use(outdoors.garden.furnishing if out else home.furnishing)


func _change_place() -> void:
	if _guide != null:
		_guide.finish()
	if home is Aviary and home.wants_out and not outdoors.is_shown:
		home.call_home()
	outdoors.go(not outdoors.is_shown)
	say("Ab in den Garten!" if outdoors.is_shown else "Zurück ins Haus!", 2.0)


## Knoepfe zum Wechseln, sobald es mehr als ein Tier gibt.
func _show_pets() -> void:
	for row: HBoxContainer in [_pets_row, _mates_row]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	_mates_row.visible = home != null and home.inmates().size() > 1
	if _mates_row.visible:
		for fish in home.inmates():
			_mates_row.add_child(_pet_button(fish, 58, fish == home))
	if _homes.size() < 2:
		return
	# Ein Knopf je Zuhause; wer im selben Aquarium lebt, steht in der Reihe darunter
	var hosts := _homes.filter(func(other: PetHome) -> bool: return other.host() == other)
	# Viele Tiere ruecken zusammen, damit sie nicht unter die Knoepfe rechts laufen
	var room := get_viewport().get_visible_rect().size.x - SIDE_WIDTH - 200.0
	var size := clampf(room / hosts.size() - _pets_row.get_theme_constant("separation"), 48.0, 76.0)
	for other in hosts:
		_pets_row.add_child(_pet_button(other, size, home != null and home.host() == other))
	if home != null and home.is_enclosure() and not (outdoors != null and outdoors.is_shown):
		var back := Button.new()
		back.text = "Zurück"
		back.custom_minimum_size = Vector2(120, 60)
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		back.add_theme_font_override("font", UiLook.bold())
		UiLook.tint(back, UiLook.TEAL, Color.WHITE)
		back.pressed.connect(func() -> void: visit_wanted.emit(_homes[0]))
		_pets_row.add_child(back)


func _pet_button(who: PetHome, size: float, chosen: bool) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(size, size)
	button.icon = who.portrait
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = who.pet_name
	UiLook.tint(button, UiLook.GOLD if chosen else UiLook.CREAM, UiLook.BROWN, roundi(size / 2.0), 7 if size > 70.0 else 5)
	button.pressed.connect(func() -> void: visit_wanted.emit(who))
	return button


## Werte ohne Animation uebernehmen.
func show_state() -> void:
	for need in _badges:
		_badges[need].show_value(home.needs.value(need), true)
		_badges[need].queue_redraw()
	_coins.text = str(state.inventory.coins)
	_show_bond()


func say(text: String, seconds := 3.0) -> void:
	_hint.text = text
	_hint_box.visible = true
	# Bei mehreren Tieren rueckt sie neben die Tierbilder, statt sie zu verdecken
	var holder := _hint_box.get_parent() as Control
	var row := _pets_row.get_global_rect()
	# Lange Saetze brechen um, statt unter die Knoepfe am Rand zu laufen
	var beside := row.end.x if _pets_row.get_child_count() > 0 else 0.0
	# Beim Start sind die Knoepfe noch nicht angeordnet; der Bildschirm steht schon fest
	var screen := get_viewport().get_visible_rect().size.x - 170.0 - 60.0
	# Ist neben vielen Tieren kein Platz mehr, kommt sie in die Mitte darunter
	var below := screen - beside < 380.0
	var room := screen - 200.0 if below else screen - beside
	holder.offset_top = HINT_TOP if not below else maxf(row.end.y, _mates_row.get_global_rect().end.y if _mates_row.visible else 0.0) + 12.0
	var wide := UiLook.bold().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide > room else TextServer.AUTOWRAP_OFF
	_hint.custom_minimum_size.x = room if wide > room else 0.0
	_hint_box.reset_size()
	var left := (_root.size.x - _hint_box.get_combined_minimum_size().x) / 2.0
	holder.offset_left = maxf(row.end.x + 12.0 - left, 0.0) * 2.0 if _pets_row.get_child_count() > 0 and not below else 0.0
	_hint_box.modulate.a = 1.0
	if _hint_tween != null:
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_interval(seconds)
	_hint_tween.tween_property(_hint_box, "modulate:a", 0.0, 0.5)
	_hint_tween.tween_callback(_hint_box.hide)


## Platz fuer Kamera-Loch und runde Ecken lassen.
func _fit_screen() -> void:
	var edge := 18.0
	var margins := [edge, edge, edge, edge]
	if OS.has_feature("mobile"):
		var window := Vector2(DisplayServer.window_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var to_ui := get_viewport().get_visible_rect().size.x / maxf(window.x, 1.0)
		margins = [maxf(safe.position.x * to_ui, edge), maxf(safe.position.y * to_ui, edge),
				maxf((window.x - safe.end.x) * to_ui, edge), maxf((window.y - safe.end.y) * to_ui, edge)]
	for i in 4:
		_root.add_theme_constant_override(["margin_left", "margin_top", "margin_right", "margin_bottom"][i], int(margins[i]))


func _corner(horizontal: int, vertical: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = horizontal
	box.size_flags_vertical = vertical
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 12)
	_root.add_child(box)
	return box


func _build_needs() -> void:
	var corner := _corner(Control.SIZE_SHRINK_BEGIN, Control.SIZE_SHRINK_BEGIN)
	for row: HBoxContainer in [_needs_row, _pets_row, _mates_row]:
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		corner.add_child(row)
	_needs_row.add_theme_constant_override("separation", 2)
	_pets_row.add_theme_constant_override("separation", 10)
	_mates_row.add_theme_constant_override("separation", 6)


func _pill(icon: String, size: float) -> HBoxContainer:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UiLook.box(UiLook.CREAM, 30, 8))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(UiLook.picture(UiLook.icon(icon), size))
	pill.add_child(row)
	return row


func _build_side() -> void:
	_side = _corner(Control.SIZE_SHRINK_END, Control.SIZE_SHRINK_BEGIN)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_END
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 10)
	_side.add_child(top)
	var bond := _pill("heart", 36)
	_hearts = UiLook.label("1", 24, UiLook.BROWN, true)
	bond.add_child(_hearts)
	_bond_bar = ProgressBar.new()
	_bond_bar.show_percentage = false
	_bond_bar.max_value = 1.0
	_bond_bar.step = 0.001
	_bond_bar.custom_minimum_size = Vector2(76, 14)
	_bond_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bond_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bond_bar.add_theme_stylebox_override("background", UiLook.box(UiLook.SAND, 7, 0, 0))
	_bond_bar.add_theme_stylebox_override("fill", UiLook.box(Color("f0708a"), 7, 0, 0))
	bond.add_child(_bond_bar)
	top.add_child(bond.get_parent())
	var money := _pill("coin", 36)
	_coins = UiLook.label("0", 24, UiLook.BROWN, true)
	_coins.custom_minimum_size.x = 44
	money.add_child(_coins)
	top.add_child(money.get_parent())
	for entry: Array in [["bag", "Shop", func() -> void: _open_panel(true)], ["chest", "Meine Sachen", func() -> void: _open_panel(false)],
			["friends", "Freunde", _open_friends], ["tasks", "Aufgaben", _open_tasks], ["sofa", "Einrichten", _toggle_decorating], ["place_garden", "Garten", _change_place]]:
		var button := _round_button(entry[0], entry[1], 76)
		button.custom_minimum_size.x = SIDE_WIDTH
		button.size_flags_horizontal = Control.SIZE_SHRINK_END
		button.pressed.connect(entry[2])
		_buttons[StringName(entry[0])] = button
		_side.add_child(button)
	var sound := _round_button("note", "", 58)
	sound.custom_minimum_size.x = SIDE_WIDTH
	sound.size_flags_horizontal = Control.SIZE_SHRINK_END
	sound.pressed.connect(sounds.next_mode)
	_side.add_child(sound)
	var show_mode := func(mode: RoomSounds.Mode) -> void:
		sound.text = ["Ton an", "Nur Töne", "Ton aus"][mode]
		sound.add_theme_color_override("icon_normal_color", Color.WHITE if mode == RoomSounds.Mode.ALL else Color(1, 1, 1, 0.65) if mode == RoomSounds.Mode.NO_MUSIC else Color(0.6, 0.55, 0.5, 0.35))
	sounds.mode_changed.connect(show_mode)
	show_mode.call(sounds.mode)


func _round_button(icon: String, text: String, size: float) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(size + 18, size + 14)
	button.text = text
	button.icon = UiLook.icon(icon)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.add_theme_font_override("font", UiLook.bold())
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_constant_override("h_separation", 2)
	UiLook.tint(button, UiLook.CREAM, UiLook.BROWN, 28, 8)
	button.pressed.connect(func() -> void: UiLook.pop(button))
	return button


func _build_bottom() -> void:
	var bottom := _corner(Control.SIZE_SHRINK_CENTER, Control.SIZE_SHRINK_END)
	tray.inventory = state.inventory
	tray.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tray.picked.connect(_pick)
	tray.shop_wanted.connect(func(category: ItemData.Category) -> void:
		_close_tray()
		panel.open(true, category, tray.habitat))
	bottom.add_child(tray)
	tricks.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tricks.wanted.connect(func(trick: TrickData) -> void:
		# Weg damit, sonst sieht man das Kunststueck nicht
		_close_tray()
		care.show_trick(trick))
	bottom.add_child(tricks)
	warmth.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	warmth.turned.connect(func(degrees: float) -> void: care.turn_heat(degrees))
	warmth.done.connect(_close_tray)
	bottom.add_child(warmth)
	_care_bar = HBoxContainer.new()
	_care_bar.add_theme_constant_override("separation", 10)
	bottom.add_child(_care_bar)
	for what in CARE_BUTTONS:
		var button := _round_button(CARE_BUTTONS[what][0], CARE_BUTTONS[what][1], 92)
		button.pressed.connect(_care_pressed.bind(what))
		_buttons[what] = button
		_care_bar.add_child(button)
	_build_toy_bar(bottom)
	_lead_bar = HBoxContainer.new()
	_lead_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_lead_bar.visible = false
	bottom.add_child(_lead_bar)
	var homeward := Button.new()
	homeward.text = "Nach Hause"
	homeward.custom_minimum_size = Vector2(190, 68)
	homeward.add_theme_font_override("font", UiLook.bold())
	UiLook.tint(homeward, UiLook.TEAL, Color.WHITE)
	homeward.pressed.connect(func() -> void: _leading().go_home())
	_buttons[&"go_home"] = homeward
	_lead_bar.add_child(homeward)
	_decor_bar = HBoxContainer.new()
	_decor_bar.add_theme_constant_override("separation", 12)
	_decor_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_decor_bar.visible = false
	bottom.add_child(_decor_bar)
	for entry: Array in [[&"turn", "Drehen", decorator.rotate_selected], [&"store", "Wegräumen", _store_selected], [&"done", "Fertig", _toggle_decorating]]:
		var button := Button.new()
		button.text = entry[1]
		button.custom_minimum_size = Vector2(160, 64)
		button.add_theme_font_override("font", UiLook.bold())
		UiLook.tint(button, UiLook.TEAL if entry[0] == &"done" else UiLook.CREAM, Color.WHITE if entry[0] == &"done" else UiLook.BROWN)
		button.pressed.connect(entry[2])
		_buttons[entry[0]] = button
		_decor_bar.add_child(button)


## Verbindet Hand und Oberflaeche mit dem, was Spielzeug fuehrt.
func use_guide(guide: ToyGuide) -> void:
	_guide = guide
	hand.guide = guide
	guide.said.connect(say)
	guide.chosen.connect(_show_guiding)


## Zeigt verdiente Muenzen und die Tagesaufgaben.
func use_rewards(book: CoinBook, daily: DailyTasks) -> void:
	tasks.use(book, daily)
	book.paid.connect(_show_paid)
	book.achieved.connect(func(title: String, _amount: int) -> void:
		if title != "":
			say("Geschafft: %s!" % title, 5.0))
	daily.finished.connect(func(task: DailyTasks.Task) -> void: say("Tagesaufgabe geschafft: %s! Hol dir deine Münzen." % task.data.title, 5.0))
	_badge = UiLook.label("", 18, Color.WHITE, true)
	var dot := PanelContainer.new()
	var look := UiLook.box(UiLook.CORAL, 14, 2, 0)
	look.content_margin_left = 9
	look.content_margin_right = 9
	dot.add_theme_stylebox_override("panel", look)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.position = Vector2(-6, -6)
	dot.add_child(_badge)
	_buttons[&"tasks"].add_child(dot)
	var show_open := func() -> void:
		dot.visible = daily.open_rewards() > 0
		_badge.text = str(daily.open_rewards())
	daily.changed.connect(show_open)
	show_open.call()


## "+5" steigt zum Muenzbeutel auf; kommt kurz darauf noch etwas dazu, stehen sie untereinander.
func _show_paid(amount: int, _reason: String) -> void:
	var pill := _coins.get_parent().get_parent() as Control
	UiLook.pop(pill)
	var plus := PanelContainer.new()
	plus.add_theme_stylebox_override("panel", UiLook.box(UiLook.GOLD, 22, 6, 6))
	plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_child(UiLook.label("+%d" % amount, 28, UiLook.BROWN, true))
	row.add_child(UiLook.picture(UiLook.icon("coin"), 32))
	plus.add_child(row)
	plus.name = "Plus"
	_root.get_parent().add_child(plus)
	_flying = _flying.filter(func(other: Variant) -> bool: return is_instance_valid(other))
	var goal := pill.get_global_rect()
	plus.position = Vector2(goal.position.x - 116.0, goal.position.y + 52.0 + 54.0 * _flying.size())
	_flying.append(plus)
	plus.modulate.a = 0.0
	var tween := plus.create_tween()
	tween.tween_property(plus, ^"modulate:a", 1.0, 0.15)
	tween.tween_property(plus, ^"position", plus.position + Vector2(0, -8), 1.1).set_trans(Tween.TRANS_SINE)
	tween.tween_property(plus, ^"position", goal.position, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(plus, ^"modulate:a", 0.0, 0.35)
	tween.tween_callback(plus.queue_free)


func _open_tasks() -> void:
	_close_tray()
	if _guide != null:
		_guide.finish()
	_hint_box.hide()
	tasks.open()


## Sagt, was die Tiere vom Spielzeug halten.
func use_play(play: PlayTime) -> void:
	play.noticed.connect(func(pet: PetHome, toy: ToyData) -> void: say(toy.styles[pet.animal.id].notices % pet.pet_name, 3.0))
	play.caught.connect(func(pet: PetHome, toy: ToyData) -> void:
		if toy.catch_text != "":
			say(toy.catch_text % pet.pet_name, 2.5))
	play.bored.connect(func(pet: PetHome) -> void:
		if _guide.toy != null:
			say("%s macht eine Pause. Später geht es weiter!" % pet.pet_name, 4.0))


func _build_toy_bar(bottom: Control) -> void:
	_toy_bar = HBoxContainer.new()
	_toy_bar.add_theme_constant_override("separation", 12)
	_toy_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_toy_bar.visible = false
	bottom.add_child(_toy_bar)
	for entry: Array in [["Ablegen", UiLook.TEAL, func() -> void: _guide.lay_down()], ["Wegräumen", UiLook.CREAM, func() -> void: _guide.put_away()]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(170, 68)
		button.add_theme_font_override("font", UiLook.bold())
		UiLook.tint(button, entry[1], Color.WHITE if entry[1] == UiLook.TEAL else UiLook.BROWN)
		button.pressed.connect(entry[2])
		_buttons[StringName(entry[0])] = button
		_toy_bar.add_child(button)


## Fuehrt das Kind das besuchte Tier gerade am Strick?
func _leading() -> Lead:
	return home.brain.get_node(^"Lead") as Lead if home != null and home.outing != null and home.outing.is_led else null


func _show_leading() -> void:
	hand.leading = _leading()
	_lead_bar.visible = hand.leading != null
	_care_bar.visible = hand.leading == null and not decorator.active
	if hand.leading != null:
		_close_tray()


func _show_guiding(item: ToyData) -> void:
	_toy_bar.visible = item != null
	_care_bar.visible = item == null and not decorator.active
	if item != null:
		tray.visible = false


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and _guide != null and _guide.toy != null:
		_guide.finish()
		get_viewport().set_input_as_handled()


func _build_hint() -> void:
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = HINT_TOP
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.get_parent().add_child(holder)
	_hint_box = PanelContainer.new()
	_hint_box.add_theme_stylebox_override("panel", UiLook.box(UiLook.CREAM, 26, 14, 10))
	_hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_box.visible = false
	_hint = UiLook.label("", 24, UiLook.BROWN, true)
	_hint_box.add_child(_hint)
	holder.add_child(_hint_box)


func _build_frame_rate() -> void:
	if not show_frame_rate:
		return
	var rate := UiLook.label("", 15, Color(UiLook.BROWN, 0.7))
	_corner(Control.SIZE_SHRINK_BEGIN, Control.SIZE_SHRINK_END).add_child(rate)
	while is_inside_tree():
		rate.text = "%d Bilder/s" % roundi(Engine.get_frames_per_second())
		await get_tree().create_timer(0.5).timeout


## Der Knopf sagt, was als Naechstes geschieht.
func _show_flight() -> void:
	if home is Aviary:
		_buttons[&"fly"].text = "Heimrufen" if home.wants_out else "Freiflug"


func _care_pressed(what: StringName) -> void:
	_after_home = &""
	if outdoors != null and home.outing != null:
		if not outdoors.is_with(home) and not home.outing.is_on_its_way():
			outdoors.look_for(home)
		if home.outing.lives_outside:
			if what in AT_HOME and not home.is_outside():
				_close_tray()
				_after_home = what
				if not home.outing.wants_out:
					outdoors.go(true)
				return
		elif home.outing.is_on_its_way() and what in AT_HOME or what == &"feed" and home.is_outside() and not home.outing.feeding.has_bowl():
			_close_tray()
			if care.is_fast_asleep():
				say("Psst, %s schläft noch." % home.pet_name)
				return
			_after_home = what
			if not home.outing.is_on_its_way():
				outdoors.go(false)
				say("%s kommt zum Fressen ins Haus. Mit einer Futterstelle geht es auch im Garten." % home.pet_name, 5.0)
			return
	if home is Aviary and what in AT_HOME and home.wants_out and not (what == &"swing" and home.is_out and home.surroundings().find_role(&"swing") != null):
		home.call_home()
	if what in AT_HOME and home is Aviary and home.is_away() and not (what == &"swing" and home.wants_out):
		_close_tray()
		_after_home = what
		return
	match what:
		&"fly":
			_close_tray()
			home.toggle_flight()
		&"feed", &"brush", &"play", &"bedding", &"clean", &"gravel":
			_open_tray(what)
		&"drink":
			_close_tray()
			care.give_water()
		&"pet":
			_close_tray()
			rig.set_close(true)
			say(home.animal.habitat.word(&"stroke") % care.pet_name)
			if not care.brain.is_doing(^"Enjoy") and not care.is_asleep() and (not home.is_away() or home.outing != null):
				care.call_to_player()
		&"watch":
			_close_tray()
			rig.set_close(true)
			care.watch()
		&"water":
			_close_tray()
			care.freshen_water()
		&"light":
			_close_tray()
			care.next_light()
		&"wheel":
			_close_tray()
			care.run_wheel()
		&"hay":
			_close_tray()
			care.offer_hay()
		&"toys":
			_close_tray()
			care.use_toys()
		&"tricks":
			var was_open := tricks.visible
			_close_tray()
			if not was_open:
				tricks.open(home)
		&"agility":
			_close_tray()
			care.run_course()
		&"lead":
			_close_tray()
			care.lead()
		&"scratch":
			_close_tray()
			care.scratch()
		&"warmth":
			var was_shown := warmth.visible
			_close_tray()
			if not was_shown:
				warmth.open(home as Terrarium)
		&"climb":
			_close_tray()
			care.climb()
		&"swing":
			_close_tray()
			care.ride_swing()
		&"talk":
			_close_tray()
			care.chat()
		&"sleep":
			_close_tray()
			care.send_to_bed()


func _open_tray(what: StringName) -> void:
	var category: ItemData.Category = {&"feed": ItemData.Category.FOOD, &"brush": ItemData.Category.CARE, &"play": ItemData.Category.TOY, &"bedding": ItemData.Category.BEDDING, &"clean": ItemData.Category.CARE, &"gravel": ItemData.Category.GRAVEL}[what]
	var was_open := tray.visible and tray.categories == [category]
	_close_tray()
	if not was_open:
		# Futter und Pflege gehoeren zum Tier, Spielzeug zum Ort
		tray.habitat = habitat().id if what == &"play" else home.animal.habitat.id
		tray.amount_of = func(item: ItemData) -> int: return state.inventory.count(item.id)
		tray.for_playing = true
		tray.open([category])


func _close_tray() -> void:
	tray.visible = false
	tricks.visible = false
	warmth.visible = false
	hand.hold(null)


func _pick(item: ItemData) -> void:
	if decorator.active:
		outdoors.show_part_for(item as FurnitureData)
		decorator.bring(item as FurnitureData, Vector2.ZERO if home.is_enclosure() and not outdoors.is_shown else Vector2(rig.position.x, rig.position.z) - (Vector2(Garden.CENTER.x, Garden.CENTER.z) if outdoors.is_shown else Vector2.ZERO))
		tray.refresh.call_deferred()
	elif item is BeddingData:
		_close_tray()
		care.change_bedding(item)
	elif hand.tool == item:
		hand.hold(null)
	else:
		hand.hold(item, true)


func _show_tool(item: ItemData) -> void:
	if item == null:
		return
	match item.category:
		ItemData.Category.FOOD:
			say(home.animal.habitat.word(&"feed"))
		ItemData.Category.TOY:
			say(item.hint, 6.0)
		ItemData.Category.CARE:
			say(home.animal.habitat.word(&"care"))


func _open_panel(selling: bool) -> void:
	_hint_box.hide()
	_close_tray()
	if decorator.active:
		_toggle_decorating()
	panel.open(selling, habitat().categories[0] if panel.habitat != habitat().id else panel.category, habitat().id)


func _open_friends() -> void:
	_hint_box.hide()
	_close_tray()
	if decorator.active:
		_toggle_decorating()
	friends.open(home.id)


func _use_from_inventory(item: ItemData) -> void:
	panel.close()
	var for_garden := item.habitat == Garden.HABITAT.id
	if for_garden:
		if not outdoors.is_shown:
			outdoors.go(true)
	elif item is FurnitureData and outdoors.is_shown:
		outdoors.show(false)
	if not for_garden and not item.fits_habitat(home.animal.habitat.id):
		for other in _homes:
			if item.fits_habitat(other.animal.habitat.id):
				visit_wanted.emit(other)
				break
	if item is BeddingData:
		care.change_bedding(item)
	elif item is FurnitureData:
		if not decorator.active:
			_toggle_decorating()
		_pick(item)
	else:
		_open_tray({ItemData.Category.FOOD: &"feed", ItemData.Category.CARE: &"brush", ItemData.Category.TOY: &"play"}[item.category])
		hand.hold(item)


func _toggle_decorating() -> void:
	_close_tray()
	# Fliegt der Vogel frei, richtet man das Zimmer ein, in dem er ist
	if home is Aviary and home.is_away() and not decorator.active:
		visit_wanted.emit(_homes[0])
	if home.outing != null and not decorator.active and not outdoors.is_shown:
		# Seine Ecke richtet man auch ein, wenn es gerade unterwegs ist
		outdoors.show_corner(home)
	if _leading() != null:
		_leading().go_home()
	decorator.active = not decorator.active
	_care_bar.visible = not decorator.active
	_decor_bar.visible = decorator.active
	_show_selected(null)
	if decorator.active:
		tray.amount_of = decorator.in_storage
		tray.for_playing = false
		tray.habitat = habitat().id
		tray.open(habitat().placeable)
		rig.show_decorating()
		say(DECORATE_HINT, 6.0)
	else:
		if _hint.text == DECORATE_HINT:
			_hint_box.hide()
		_show_leading()
		rig.reset_view()
		if outdoors != null:
			outdoors.look_again(home)
		state.save_soon()


func _store_selected() -> void:
	decorator.store_selected()
	tray.refresh()


func _show_selected(piece: Furnishing.Placed) -> void:
	_buttons[&"turn"].disabled = piece == null
	_buttons[&"store"].disabled = piece == null


func _show_bond() -> void:
	_hearts.text = str(home.bond.level())
	_bond_bar.value = home.bond.progress()
