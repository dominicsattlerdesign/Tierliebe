extends SceneTree
## Packt die importierten Modelle vor dem Export kleiner, ohne ein Byte ihres Inhalts zu aendern:
##   godot --headless --path . --script res://tools/pack_scenes.gd
## Godot verdichtet sie beim Import in Haeppchen von 4 KB und findet Wiederholungen darum kaum. Hier wird jede Datei
## in einem Stueck verdichtet; die Groesse der Stuecke steht im Dateikopf, das Spiel laedt sie ganz normal.
## Wie gruendlich, steht in project.godot (compression/formats/zstd).
## Aendert nur den Zwischenspeicher .godot/imported. Nach einem neuen Import einfach noch einmal ausfuehren.

const FOLDER := "res://.godot/imported/"
const MAGIC := "RSCC"


func _initialize() -> void:
	var names := Array(DirAccess.get_files_at(FOLDER)).filter(func(file: String) -> bool: return file.ends_with(".scn"))
	var sizes: Array = [0, 0]
	var broken := 0
	for file: String in names:
		var path := FOLDER + file
		sizes[0] += FileAccess.get_size(path)
		if not _pack(path):
			broken += 1
			push_error("Nicht gepackt: " + path)
		sizes[1] += FileAccess.get_size(path)
	print("%d Modelle: %.1f MB -> %.1f MB, %d Fehler" % [names.size(), sizes[0] / 1e6, sizes[1] / 1e6, broken])
	quit(1 if broken > 0 else 0)


func _pack(path: String) -> bool:
	var head := FileAccess.open(path, FileAccess.READ)
	if head.get_buffer(4).get_string_from_ascii() != MAGIC:
		return true
	var mode := head.get_32()
	var block := head.get_32()
	var total := head.get_32()
	head.close()
	if block > total:
		# Schon in einem Stueck
		return true
	var content := _content(path, total)
	var packed := content.compress(FileAccess.COMPRESSION_ZSTD)
	if mode != FileAccess.COMPRESSION_ZSTD or content.size() != total or packed.decompress(total, FileAccess.COMPRESSION_ZSTD) != content:
		return false
	var fresh := path + ".neu"
	var out := FileAccess.open(fresh, FileAccess.WRITE)
	out.store_buffer(MAGIC.to_ascii_buffer())
	for number: int in [mode, total + 1, total, packed.size()]:
		out.store_32(number)
	out.store_buffer(packed)
	out.store_buffer(MAGIC.to_ascii_buffer())
	out.close()
	# Erst tauschen, wenn sich das Neue genauso liest wie das Alte
	if _content(fresh, total) != content:
		DirAccess.remove_absolute(fresh)
		return false
	DirAccess.rename_absolute(fresh, path)
	return _note(path)


## Entpackt Stueck fuer Stueck, so wie Godot es beim Laden tut.
func _content(path: String, total: int) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	file.seek(8)
	var block := file.get_32()
	file.seek(16)
	var lengths: Array[int] = []
	@warning_ignore("integer_division")
	for i in total / block + 1:
		lengths.append(file.get_32())
	var content := PackedByteArray()
	for length in lengths:
		var left := mini(block, total - content.size())
		if left > 0:
			content.append_array(file.get_buffer(length).decompress(left, FileAccess.COMPRESSION_ZSTD))
	return content


## Godot merkt sich eine Pruefsumme; stimmt sie nicht, importiert es das Modell beim naechsten Start neu.
func _note(path: String) -> bool:
	var beside := path.get_basename() + ".md5"
	var text := FileAccess.get_file_as_string(beside)
	var at := text.find("dest_md5=\"")
	if at < 0:
		return false
	at += "dest_md5=\"".length()
	FileAccess.open(beside, FileAccess.WRITE).store_string(text.left(at) + FileAccess.get_md5(path) + text.substr(at + 32))
	return true
