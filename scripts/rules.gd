extends RefCounted

## Which rules the game plays by.
##
## The base game follows the original DX-Ball 1.07 rules, taken from the
## decompiled reconstruction (docs/DXBALL_REFERENCE.md, Addendum 3). Everything
## this project built on top of the original is an ADDON that can be switched
## on one at a time, or in bulk through a preset:
##
##   CLASSIC   every addon off -- the original's rules
##   COMBO     the original's rules with the modern feel: english & spin,
##             smart capsule drops and the quick anti-stall
##   ALL_NEW   every addon on -- the game as it played before the classic rework
##   CUSTOM    any other mix, reached by flipping individual toggles
##
## State is static so every script reads the same rules without an autoload.
## Gameplay consults it at the moment of each decision, so it must only change
## between games -- the options screen lives on the title menu for that reason.
## See docs/RULESETS.md for what each addon changes.

enum Preset { CLASSIC, COMBO, ALL_NEW, CUSTOM }

const SETTINGS_PATH := "user://dx_ball_settings.cfg"
const SECTION := "addons"

## [key, label, one-line help], in the order the options screen lists them.
const ADDONS := [
	["english_spin", "Paddle english & spin",
		"A moving paddle adds angle and curve to the ball."],
	["smooth_angles", "Smooth return angles",
		"Any angle off the paddle, not the original's 8 fixed ones."],
	["modern_speed", "Modern speed curve",
		"Speed climbs smoothly; Fast and Slow scale it."],
	["timed_powerups", "Timed power-ups",
		"Effects wear off after 8-16 s instead of lasting until you die."],
	["modern_powerups", "Remixed power-ups",
		"Our Zap, Fire, Thru, Split, Multiply, Falling Bricks and blasts."],
	["smart_drops", "Smart capsule drops",
		"Several capsules at once, even odds, and never a dud."],
	["straight_capsules", "Straight-falling capsules",
		"Capsules drop straight down instead of flying off the brick."],
	["modern_scoring", "Modern scoring",
		"Brick values scaled by speed, plus 1000 for clearing a board."],
	["quick_lightning", "Quick anti-stall",
		"Lightning takes a brick after 18 s without a kill."],
]

const COMBO_ADDONS := ["english_spin", "smart_drops", "quick_lightning"]

const PRESET_NAMES := {
	Preset.CLASSIC: "Classic",
	Preset.COMBO: "Combo",
	Preset.ALL_NEW: "All New",
	Preset.CUSTOM: "Custom",
}

static var preset: int = Preset.CLASSIC
static var _flags: Dictionary = {}

static func _static_init() -> void:
	apply_preset(Preset.CLASSIC)

static func on(key: String) -> bool:
	return _flags.get(key, false)

static func addon_keys() -> Array:
	var out := []
	for a in ADDONS:
		out.append(a[0])
	return out

static func flags_for(p: int) -> Dictionary:
	var d := {}
	for k in addon_keys():
		match p:
			Preset.ALL_NEW:
				d[k] = true
			Preset.COMBO:
				d[k] = k in COMBO_ADDONS
			_:
				d[k] = false
	return d

static func apply_preset(p: int) -> void:
	"""CUSTOM is a result of individual toggles, not something to apply."""
	if p == Preset.CUSTOM:
		return
	_flags = flags_for(p)
	preset = p

static func set_addon(key: String, value: bool) -> void:
	if key not in addon_keys():
		push_warning("Rules: unknown addon '%s'" % key)
		return
	_flags[key] = value
	preset = _matching_preset()

static func _matching_preset() -> int:
	for p in [Preset.CLASSIC, Preset.COMBO, Preset.ALL_NEW]:
		if flags_for(p) == _flags:
			return p
	return Preset.CUSTOM

static func preset_name(p: int = -1) -> String:
	return PRESET_NAMES.get(preset if p < 0 else p, "?")

static func snapshot() -> Dictionary:
	return _flags.duplicate()

static func restore(flags: Dictionary) -> void:
	for k in addon_keys():
		_flags[k] = bool(flags.get(k, false))
	preset = _matching_preset()

static func save_settings(path: String = SETTINGS_PATH) -> bool:
	# Other settings (the music switch) share this file: keep them.
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(path):
		cfg.load(path)
	for k in addon_keys():
		cfg.set_value(SECTION, k, on(k))
	return cfg.save(path) == OK

static func load_settings(path: String = SETTINGS_PATH) -> bool:
	"""Read saved toggles. With no file, the game plays Classic."""
	apply_preset(Preset.CLASSIC)
	if not FileAccess.file_exists(path):
		return false
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		push_warning("Rules: unreadable settings at %s; playing Classic" % path)
		return false
	for k in addon_keys():
		_flags[k] = bool(cfg.get_value(SECTION, k, false))
	preset = _matching_preset()
	return true
