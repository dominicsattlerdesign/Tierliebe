class_name DailyTasks
extends Node
## Jeden Tag drei kleine Aufgaben: eine kleine, eine mittlere und eine besondere. Niemand muss sie machen; wer einen Tag
## auslaesst, verliert nichts, und was geschafft, aber nicht abgeholt wurde, wird am naechsten Tag gutgeschrieben.

signal changed
signal finished(task: Task)

class Task:
	var data: TaskData
	var progress := 0.0
	var claimed := false
	## Bei "verschiedene": wer oder was schon gezaehlt hat.
	var seen: Array[String] = []

	func is_done() -> bool:
		return progress >= data.target

const LOOK_EVERY := 5.0

var tasks: Array[Task] = []
var book: CoinBook
var inventory: Inventory
var homes: Array[PetHome] = []

var _day := ""
var _yesterday: Array[StringName] = []
var _look_in := LOOK_EVERY


func listen_to(deeds: Deeds) -> void:
	deeds.done.connect(_on_deed)


## Sobald alle Tiere da sind; danach schaut es selbst nach dem Datum.
func start() -> void:
	_look_at_date()
	set_process(true)


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOK_EVERY
		_look_at_date()


func open_rewards() -> int:
	return tasks.filter(func(task: Task) -> bool: return task.is_done() and not task.claimed).size()


## Holt die Belohnung ab; genau einmal.
func claim(task: Task) -> bool:
	if not task in tasks or not task.is_done() or task.claimed:
		return false
	task.claimed = true
	book.pay(task.data.coins(), "Tagesaufgabe geschafft!")
	changed.emit()
	return true


func _on_deed(what: StringName, home: PetHome, item: StringName, amount: float) -> void:
	_look_at_date()
	for task in tasks:
		if task.is_done() or not task.data.counts(what, home, item):
			continue
		if task.data.distinct != &"":
			var who := String(home.id if task.data.distinct == &"home" else item)
			if who in task.seen:
				continue
			task.seen.append(who)
			amount = 1.0
		var before := task.progress
		task.progress = minf(task.progress + amount, task.data.target)
		if task.is_done():
			finished.emit(task)
			changed.emit()
		elif floori(before / 10.0) != floori(task.progress / 10.0) or what != &"playing":
			changed.emit()


func _look_at_date() -> void:
	var date: String = book.today.call()
	# Nur vorwaerts: Eine zurueckgestellte Uhr bringt keine neuen Aufgaben
	if date <= _day and not tasks.is_empty():
		return
	for task in tasks:
		claim(task)
	_yesterday.assign(tasks.map(func(task: Task) -> StringName: return task.data.id))
	_day = maxs(date, _day)
	_choose()
	changed.emit()


static func maxs(a: String, b: String) -> String:
	return a if a > b else b


func _choose() -> void:
	tasks.clear()
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(_day)
	for size: TaskData.Size in [TaskData.Size.SPECIAL, TaskData.Size.MEDIUM, TaskData.Size.SMALL]:
		var fitting := _fitting(size, true)
		if fitting.is_empty():
			fitting = _fitting(size, false)
		if not fitting.is_empty():
			var task := Task.new()
			task.data = fitting[dice.randi() % fitting.size()]
			tasks.push_front(task)


## fresh = nichts, was gestern schon dran war.
func _fitting(size: TaskData.Size, fresh: bool) -> Array[TaskData]:
	return TaskData.all().filter(func(data: TaskData) -> bool:
		return data.size == size and data.is_possible(homes, inventory) and not (fresh and data.id in _yesterday) \
				and not tasks.any(func(task: Task) -> bool: return task.data.group == data.group and data.group != &""))


func to_save() -> Dictionary:
	return {"day": _day, "yesterday": _yesterday.map(func(id: StringName) -> String: return String(id)), "tasks": tasks.map(func(task: Task) -> Dictionary:
		return {"id": String(task.data.id), "progress": snappedf(task.progress, 0.1), "seen": task.seen, "claimed": task.claimed})}


func from_save(saved: Dictionary) -> void:
	_day = str(saved.get("day", ""))
	if saved.get("yesterday") is Array:
		for id: Variant in saved.yesterday:
			_yesterday.append(StringName(str(id)))
	if not saved.get("tasks") is Array:
		return
	for entry: Variant in saved.tasks:
		var data := TaskData.find(StringName(str(entry.get("id", "")))) if entry is Dictionary else null
		if data == null or tasks.any(func(other: Task) -> bool: return other.data == data):
			continue
		var task := Task.new()
		task.data = data
		var progress: Variant = entry.get("progress")
		task.progress = clampf(float(progress), 0.0, data.target) if progress is float or progress is int else 0.0
		task.claimed = entry.get("claimed") == true
		if entry.get("seen") is Array:
			for who: Variant in entry.seen:
				task.seen.append(str(who))
		tasks.append(task)
