extends Node
## Quality profiles.
##
## "high": desktop and APK, full particle counts.
## "low":  web default, reduced particles.

signal profile_changed(name: String)

const PROFILES := {
	"high": {"particles": "high"},
	"low": {"particles": "low"},
}

var _profile := "high"


func _ready() -> void:
	_profile = default_profile()
	apply_profile(_profile)


func default_profile() -> String:
	return "low" if OS.has_feature("web") else "high"


func profile() -> String:
	return _profile


func setting(key: String) -> Variant:
	return PROFILES[_profile][key]


func apply_profile(name: String) -> void:
	if not PROFILES.has(name):
		name = default_profile()
	_profile = name
	profile_changed.emit(name)
