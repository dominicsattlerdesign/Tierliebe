class_name SaveFile
## Liest und schreibt Spielstaende als JSON. Schreibt erst eine neue Datei und tauscht dann, der vorige Stand bleibt
## als Sicherung liegen: Ein Absturz mitten im Speichern kostet nichts.

const VERSION := 1


static func write(path: String, content: Dictionary) -> bool:
	content["version"] = VERSION
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		push_warning("SaveFile: %s laesst sich nicht schreiben (%s)." % [path, error_string(FileAccess.get_open_error())])
		return false
	var ok := file.store_string(JSON.stringify(content, "\t"))
	file.close()
	if not ok or _parse(path + ".new").is_empty():
		push_warning("SaveFile: %s wurde nicht vollstaendig geschrieben." % path)
		return false
	# Nur ein lesbarer Stand darf die Sicherung ersetzen
	if not _parse(path).is_empty():
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".new", path) == OK


## Leer, wenn es keinen lesbaren Stand gibt.
static func read(path: String) -> Dictionary:
	for candidate: String in [path, path + ".new", path + ".bak"]:
		var content := _parse(candidate)
		if not content.is_empty():
			return content
	return {}


static func _parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data
