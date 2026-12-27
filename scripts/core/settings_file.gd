extends RefCounted
## The options files, as JSON: reading them only gives plain values.
## They used to be ConfigFile (.cfg), that can rebuild any Godot object: an old one is read as text, line by line.

## `old_path` is read only while there is nothing in `path`. The caller checks the type of every value
static func read(path: String, old_path: String) -> Dictionary:
	if FileAccess.file_exists(path):
		var data: Variant = _parse(FileAccess.get_file_as_string(path))
		return data if data is Dictionary else {}
	var values := {}
	if FileAccess.file_exists(old_path):
		for line in FileAccess.get_file_as_string(old_path).split("\n"):
			values[line.get_slice("=", 0)] = _parse(line.get_slice("=", 1))
	return values

static func write(path: String, values: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(values, "\t"))

## null if it is not JSON, without printing an error
static func _parse(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null
