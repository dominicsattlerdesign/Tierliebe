class_name PetLoader
extends Node
## Holt ein neues Tier, ohne dass das Spiel stehen bleibt: Modell und Gehege laden im Hintergrund, danach probt alles
## einmal unsichtbar, damit die Grafik nicht erst beim ersten Blick vorbereitet werden muss.

## So lange wird hoechstens geprobt; danach geht es auch ohne.
const REHEARSE_AT_MOST := 6.0
## So viele Bilder ohne neue Vorbereitung gelten als fertig.
const CALM_FRAMES := 4

## Haelt das Geladene fest, bis das Tier eingezogen ist.
var _kept: Array[Resource] = []


## Laedt alles, was der Einzug von item braucht. Danach ist LivingRoom._unlock schnell.
func fetch(item: PetItemData) -> void:
	var animal := item.animal()
	var paths: Array[String] = [animal.scene_path]
	if animal.joins == &"" and animal.habitat.scene_path != "":
		paths.append(animal.habitat.scene_path)
	for path in paths:
		if ResourceLoader.load_threaded_request(path, "", true) != OK:
			push_warning("PetLoader: '%s' laedt nicht im Hintergrund." % path)
	for path in paths:
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			_kept.append(ResourceLoader.load_threaded_get(path))
	await _rehearse(animal)


## Das Tier ist eingezogen und haelt seine Sachen jetzt selbst.
func release() -> void:
	_kept.clear()


func _rehearse(animal: AnimalData) -> void:
	var stage := Node3D.new()
	stage.visible = false
	stage.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(stage)
	stage.add_child(animal.scene.instantiate())
	# Je Bild nur ein Stueck, damit die Anzeige weiterlaeuft
	await get_tree().process_frame
	for model in _pieces(animal):
		for faded: bool in [false, true]:
			var piece := PropLook.create(model)
			if faded:
				SeeThrough.fade_materials(piece)
			stage.add_child(piece)
		await get_tree().process_frame
	await settle()
	stage.queue_free()


## Wartet, bis mehrere Bilder lang nichts mehr vorbereitet werden musste.
func settle() -> void:
	var start := Time.get_ticks_msec()
	var calm := 0
	var made := _prepared()
	while calm < CALM_FRAMES and Time.get_ticks_msec() - start < REHEARSE_AT_MOST * 1000.0:
		await get_tree().process_frame
		calm = calm + 1 if _prepared() == made else 0
		made = _prepared()


## Gehege, Einstreu und Grundausstattung.
func _pieces(animal: AnimalData) -> Array[PackedScene]:
	var habitat := animal.habitat
	var found: Array[PackedScene] = []
	if animal.joins != &"":
		return found
	var ids: Array[StringName] = [habitat.piece]
	ids.append_array(habitat.start_equipped)
	for entry: Array in habitat.start_layout:
		ids.append(StringName(str(entry[0])))
	for id in ids:
		var item := Catalog.find(id)
		var model: PackedScene = (item as BeddingData).floor_model if item is BeddingData else item.model if item != null else null
		if model != null and not model in found:
			found.append(model)
	return found


func _prepared() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH) \
			+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE)
