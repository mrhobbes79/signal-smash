extends "res://tests/suite.gd"
## Godot's --import passes with broken scripts, so everything is loaded here.

const SKIP := ["res://tests", "res://tools", "res://zz", "res://build"]

func _files(extensions: Array, folder := "res://") -> PackedStringArray:
	var found: PackedStringArray = []
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in extensions:
			found.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		var path := folder.path_join(sub)
		if not sub.begins_with(".") and path not in SKIP:
			found.append_array(_files(extensions, path))
	return found

func test_scripts_and_resources_load() -> void:
	var files := _files(["gd", "tscn", "tres", "res", "gdshader", "glsl", "translation"])
	ok(files.size() > 90, "%d files found" % files.size())
	var broken: PackedStringArray = []
	for path in files:
		var resource := load(path)
		if resource == null or (resource is GDScript and not resource.can_instantiate()):
			broken.append(path)
		elif resource is Shader:
			ShaderMaterial.new().shader = resource  # Compiled here, not by load(): run.sh counts the errors
	ok(broken.is_empty(), "all of them load %s" % broken)

func test_scenes_open() -> void:
	for path in _files(["tscn"]):
		await go(path)
		await frames(10)
		ok(scene() != null, "%s opens" % path)

func test_vendor_data() -> void:
	var listed := 0
	for file in DirAccess.get_files_at("res://data/vendors"):
		var json := JSON.new()
		if ok(json.parse(FileAccess.get_file_as_string("res://data/vendors/" + file)) == OK, file + " parses"):
			listed += json.data.equipment.size()
	var items := EquipmentLoader.load_all_equipment()
	ok(listed > 0 and items.size() == listed, "%d of %d equipment items loaded" % [items.size(), listed])
