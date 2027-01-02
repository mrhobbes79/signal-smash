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

## The gear was renamed: what each piece does is what it did
func test_gear_stats_and_vendor_lists() -> void:
	var expected := [
		"antenna 5 10 0 5 common beam_focus GEAR_60GHZ",
		"antenna 5 5 5 10 common beam_focus GEAR_LTE_CPE",
		"antenna 10 0 5 5 common gps_sync GEAR_HIGH_GAIN",
		"antenna 15 5 5 5 common massive_mimo GEAR_OMNI_BEAM",
		"antenna 20 -5 10 0 common long_range_beam GEAR_DISH",
		"radio 5 5 10 5 common stable_link GEAR_DUAL_BAND_AP",
		"radio 5 15 -5 0 common quick_link GEAR_LIGHT_CPE",
		"radio 10 5 15 0 common stable_link GEAR_LTE_BASE",
		"radio 10 10 5 0 common gps_sync GEAR_MULTIUSER_AP",
		"radio 15 -5 5 0 common long_range_beam GEAR_LONG_AP",
		"radio 20 0 10 5 rare massive_mimo GEAR_MIMO_SECTOR",
		"router 0 5 10 0 common stable_link GEAR_INDOOR_ROUTER",
		"router 0 10 5 0 common fast_routing GEAR_BUDGET_ROUTER",
		"router 0 10 15 0 rare edge_routing GEAR_BILLING_ROUTER",
		"router 0 15 10 0 rare fast_routing GEAR_CORE_ROUTER",
	]
	var found: Array = []
	var ids := {}
	var vendors := {}
	for item: Equipment in EquipmentLoader.load_all_equipment():
		found.append("%s %d %d %d %d %s %s %s" % [item.type, item.stat_range, item.stat_speed, item.stat_stability,
			item.stat_power, item.rarity, item.special_passive, item.description])
		ids[item.id] = true
		vendors[item.vendor] = true
	found.sort()
	expected.sort()
	ok(found == expected, "the fifteen pieces keep their numbers")
	ok(ids.size() == expected.size(), "%d different ids" % ids.size())
	var made: Array = vendors.keys()
	var listed: Array = Progression.PHASE_VENDOR_UNLOCKS[Progression.Phase.LEYENDA].duplicate()
	made.sort()
	listed.sort()
	ok(made == listed, "the last rank lists the vendors of the data %s %s" % [listed, made])
	for phase: int in Progression.PHASE_VENDOR_UNLOCKS:
		ok(Progression.PHASE_VENDOR_UNLOCKS[phase].all(func(vendor: String) -> bool: return vendor in made), "rank %d lists vendors that exist" % phase)

func test_third_party_notices() -> void:
	var text: String = load("res://scripts/utils/notices.gd").text()
	ok(text.contains("Copyright 2026 Mesquite Tech S.A. de C.V. (Rigel Open Labs)"), "says whose game it is")
	ok(text.contains(Engine.get_license_text()), "the license of Godot, whole")
	var components := Engine.get_copyright_info()
	var absent: Array = components.filter(func(component: Dictionary) -> bool: return not text.contains(component.name)) \
		.map(func(component: Dictionary) -> String: return component.name)
	ok(components.size() > 20 and absent.is_empty(), "%d components, absent: %s" % [components.size(), absent])
	var holders := 0
	var missing := 0
	for component: Dictionary in components:
		for part: Dictionary in component.parts:
			for holder: String in part.copyright:
				holders += 1
				missing += int(not text.contains(holder))
	ok(holders > 50 and missing == 0, "%d copyright lines, %d missing" % [holders, missing])
	var licenses := Engine.get_license_info()
	var short: Array = licenses.keys().filter(func(license: String) -> bool: return not text.contains(licenses[license]))
	ok(licenses.size() > 5 and short.is_empty(), "%d license texts, missing: %s" % [licenses.size(), short])
