extends RefCounted
## Third-party notices. A build made with Godot carries its license and those of its components, so they come from the
## engine itself: the options panel shows this text and tools/notices.gd writes it next to each build.

const HEADER := """SIGNAL SMASH
Copyright 2026 Mesquite Tech S.A. de C.V. (Rigel Open Labs)
SIGNAL SMASH is licensed under the PolyForm Strict License 1.0.0.
https://polyformproject.org/licenses/strict/1.0.0

THIRD-PARTY NOTICES
The game is made with Godot Engine. Its license and those of its components follow."""

static func text() -> String:
	var lines: PackedStringArray = [HEADER, "\n==== Godot Engine ====\n", Engine.get_license_text(), "\n==== Components ===="]
	for component: Dictionary in Engine.get_copyright_info():
		lines.append("\n" + component.name)
		for part: Dictionary in component.parts:
			for holder: String in part.copyright:
				lines.append("  Copyright (c) " + holder)
			lines.append("  License: " + part.license)
	lines.append("\n==== License texts ====")
	var licenses := Engine.get_license_info()
	for license: String in licenses:
		lines.append("\n---- %s ----\n\n%s" % [license, licenses[license]])
	return "\n".join(lines) + "\n"
