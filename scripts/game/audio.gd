extends Node
## Autoload "Audio": one-shot sound effects and crossfaded music, respecting settings.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const MAX_VOICES := 12
const FADE := 1.0
## Game event -> file in assets/audio/sfx (a name not listed here is played as a file name).
const SFX_MAP := {
	"shot": "shoot", "hit": "hit", "enemy_die": "slash2", "coin": "coins", "pickup": "pickup",
	"oneup": "level_up", "checkpoint": "door", "villager": "chest", "hurt": "slash",
	"death": "ui_error", "boss_roar": "skill", "skill": "skill", "special": "skill",
	"click": "ui_click", "confirm": "ui_confirm", "error": "ui_error", "chest": "chest",
}
## Music name -> file in assets/audio/music: the village loop for the lobby, the cave loop in stages.
const MUSIC_MAP := {"lobby": "overworld", "stage": "dungeon"}
## Minimum seconds between two plays of the same sound (fast fire would otherwise be a buzz).
const MIN_GAP := 0.05

var sfx_on := true
var music_on := true
var _cache := {}
var _voices: Array = []
var _next := 0
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _track := ""
var _last := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in MAX_VOICES:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_voices.append(p)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	for m in [_music_a, _music_b]:
		m.volume_db = -80.0
		add_child(m)


## On quit, stop every player and drop the streams so no playback outlives the engine
## (otherwise Godot reports leaked Ogg playbacks and "resources still in use" at exit).
func _exit_tree() -> void:
	for p in _voices + [_music_a, _music_b]:
		if p != null:
			(p as AudioStreamPlayer).stop()
			(p as AudioStreamPlayer).stream = null
	_cache.clear()


func apply_settings(settings: Dictionary) -> void:
	sfx_on = bool(settings.get("sfx", true))
	var was := music_on
	music_on = bool(settings.get("music", true))
	if not music_on:
		_music_a.stop()
		_music_b.stop()
	elif not was and _track != "":
		var t := _track
		_track = ""
		music(t)


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


func sfx(sound: String) -> void:
	if not sfx_on:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(sound, -1.0)) < MIN_GAP:
		return
	_last[sound] = now
	var s := _stream(SFX_DIR + str(SFX_MAP.get(sound, sound)) + ".ogg")
	if s == null:
		return
	var p: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % MAX_VOICES
	p.stream = s
	p.pitch_scale = randf_range(0.93, 1.07)
	p.play()


func music(track: String) -> void:
	if track == _track:
		return
	_track = track
	# Headless runs (smoke, CI, tests) have no audio output, and a looping stream still
	# playing at quit is reported as leaked resources.
	if not music_on or DisplayServer.get_name() == "headless":
		return
	var s := _stream(MUSIC_DIR + str(MUSIC_MAP.get(track, track)) + ".ogg")
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	var incoming := _music_b if _music_a.playing else _music_a
	var outgoing := _music_a if incoming == _music_b else _music_b
	incoming.stream = s
	incoming.volume_db = -40.0
	incoming.play()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(incoming, "volume_db", -10.0, FADE)
	if outgoing.playing:
		tw.tween_property(outgoing, "volume_db", -60.0, FADE)
		tw.chain().tween_callback(outgoing.stop)
