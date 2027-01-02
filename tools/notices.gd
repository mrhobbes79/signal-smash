extends SceneTree
## Writes the third-party notices that go next to a build:
## godot --headless --path . -s tools/notices.gd -- /path/to/THIRD-PARTY-NOTICES.txt

func _init() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("Cannot write " + path)
		quit(1)
		return
	file.store_string(load("res://scripts/utils/notices.gd").text())
	quit()
