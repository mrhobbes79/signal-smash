extends Node
## Self check of SIGNAL SMASH. Run it with tests/run.sh: it needs a copy of the project and a HOME of its own,
## because it deletes the saves in user://.
## Arguments after "--": names of suites in tests/suites/, or suite:test,test. It exits with 1 if anything failed.

const SUITES := "res://tests/suites/"
const TEST_LIMIT := 150.0  ## Seconds of the clock before a test is called hung

var _label := "setup"
var _deadline := 0
var _done := false
var _tests := 0
var _passed := 0
var _failed := 0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var sandbox := OS.get_environment("SS_SANDBOX")
	if sandbox.is_empty() or not FileAccess.file_exists(sandbox.path_join(".ss-sandbox")) \
			or not OS.get_user_data_dir().begins_with(sandbox):
		printerr("Self check not run: it deletes the saves in user://. Use tests/run.sh")
		_done = true
		get_tree().quit(2)
		return
	await get_tree().process_frame
	get_tree().current_scene = null  # This node stays when the scene changes
	var wanted := OS.get_cmdline_user_args()
	if wanted.is_empty():
		for file in DirAccess.get_files_at(SUITES):
			if file.ends_with(".gd") and file != "pck.gd":
				wanted.append(file.get_basename())
	for entry in wanted:
		var parts := entry.split(":")
		await _run_suite(parts[0], parts[1].split(",") if parts.size() > 1 else PackedStringArray())
	_done = true
	print("END tests=%d pass=%d fail=%d" % [_tests, _passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

func _run_suite(suite_name: String, only: PackedStringArray) -> void:
	_label = suite_name
	var script: GDScript = load(SUITES + suite_name + ".gd")
	if script == null or not script.can_instantiate():
		_fail("the suite does not load")
		return
	var names: Array = script.get_script_method_list().map(func(method: Dictionary) -> String: return method.name) \
		.filter(func(method: String) -> bool: return method.begins_with("test_"))
	if not only.is_empty():
		for test in only:
			if test not in names:
				_fail("no test called %s" % test)
		names = names.filter(func(test: String) -> bool: return test in only)
	if OS.get_environment("SS_ORDER") == "reverse":
		names.reverse()
	for test: String in names:
		await _reset()
		var suite: Node = script.new()
		suite.process_mode = PROCESS_MODE_ALWAYS
		_label = "%s.%s" % [suite_name, test]
		suite.label = _label
		add_child(suite)
		print("TEST ", _label)
		_deadline = Time.get_ticks_msec() + int(TEST_LIMIT * 1000.0)
		await suite.call(test)
		_deadline = 0
		_tests += 1
		_passed += suite.checks - suite.failures
		_failed += suite.failures
		if suite.checks == 0:
			_fail("it checked nothing")
		suite.release_all()
		suite.queue_free()

func _fail(what: String) -> void:
	_failed += 1
	print("FAIL %s: %s" % [_label, what])

func _process(_delta: float) -> void:
	if _deadline > 0 and Time.get_ticks_msec() > _deadline:
		_fail("hung for %d s" % TEST_LIMIT)
		_done = true
		get_tree().quit(1)

func _exit_tree() -> void:
	if not _done:
		_fail("the game quit by itself")

## The same starting point for every test, whatever ran before
func _reset() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	for device in InputManager._connected_joypads.duplicate():
		Input.joy_connection_changed.emit(device, false)
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
		get_tree().current_scene = null
	await get_tree().process_frame
	await get_tree().process_frame
	_wipe("user://")
	for autoload: Node in [InputManager, Progression, Unlocks, GameMgr, CampaignData]:
		_renew(autoload)
	Progression.tutorial_shown = true  # Or the main menu opens the tutorial
	LocaleManager._current_language = "es"
	VisualQuality.level = VisualQuality.MEDIUM
	VisualQuality.is_auto = true
	VisualQuality.reduced_motion = false
	VisualQuality.frame_counter = false
	FxPool._last_flash_ms = -10000
	load("res://scenes/minigames/minigame_test.gd").autostart_scene = ""
	load("res://scenes/main/conference_mode.gd").is_attract = false
	AudioManager.stop_music()
	seed(1)

## Gives an autoload the variables of a new one, whatever they are
func _renew(autoload: Node) -> void:
	var fresh: Node = autoload.get_script().new()
	for property in fresh.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			autoload.set(property.name, fresh.get(property.name))
	fresh.free()

## Only reachable inside the sandbox of run.sh
func _wipe(path: String) -> void:
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	for sub in DirAccess.get_directories_at(path):
		if sub not in ["logs", "shader_cache", "vulkan"]:
			_wipe(path.path_join(sub))
