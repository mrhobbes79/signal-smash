extends Node
## LocaleManager — Autoload singleton for trilingual support (EN/ES/PT).
## Loads the .translation files Godot generates from messages.csv: the raw CSV
## is not included in exported builds. Reimport after editing the CSV.
## Change language at runtime with set_language().

const SettingsFile = preload("res://scripts/core/settings_file.gd")
const SETTINGS_PATH := "user://language.json"
const OLD_SETTINGS_PATH := "user://language.cfg"

var _translations: Dictionary = {}  # { lang: Translation }
var _current_language: String = "es"  # Default Spanish for WISP LATAM
var _available_languages: Array[String] = ["en", "es", "pt"]

signal language_changed(lang: String)

func _ready() -> void:
	for lang in _available_languages:
		_translations[lang] = load("res://data/localization/messages.%s.translation" % lang)
	var saved: Variant = SettingsFile.read(SETTINGS_PATH, OLD_SETTINGS_PATH).get("language")
	if saved is String and saved in _available_languages:
		_current_language = saved
	print("[LOCALE] Loaded %d keys, language: %s" % [
		_translations[_current_language].get_translated_message_list().size(), _current_language])

## Get translated string for current language
func t(key: String) -> String:
	for lang in [_current_language, "en"]:  # Fallback to English, then to the key itself
		var text: String = _translations[lang].get_message(key)
		if text != "":
			return text
	return key

## Set language and emit signal
func set_language(lang: String) -> void:
	if lang in _available_languages:
		_current_language = lang
		SettingsFile.write(SETTINGS_PATH, {"language": lang})
		language_changed.emit(lang)
		print("[LOCALE] Language changed to: %s" % lang)

## Cycle to next language
func cycle_language() -> void:
	var idx: int = _available_languages.find(_current_language)
	idx = (idx + 1) % _available_languages.size()
	set_language(_available_languages[idx])

## Get current language code
func get_language() -> String:
	return _current_language

## Get display name for current language
func get_language_name() -> String:
	match _current_language:
		"en": return "English"
		"es": return "Español"
		"pt": return "Português"
	return _current_language
