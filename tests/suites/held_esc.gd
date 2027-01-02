extends "res://tests/suite.gd"
## Alone in its suite: when it fails, the game closes and takes the run with it.

func test_holding_esc_does_not_close_the_game() -> void:
	for from in ["res://scenes/main/training_academy.tscn", "res://scenes/main/loadout_screen.tscn"]:
		await go(from)
		key(KEY_ESCAPE, true)
		await frames(3)
		await repeat(KEY_ESCAPE, 1.5)
		key(KEY_ESCAPE, false)
		await seconds(0.3)
		ok(scene_name() != "", "ESC held from %s: the game is still open, at %s" % [from.get_file().get_basename(), scene_name()])
