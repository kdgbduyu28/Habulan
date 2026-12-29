extends Node
## Autoload "Audio": layered one-shot sounds (flat, or from a place in the world), ambient beds,
## crossfaded music and the drums that come in for a fight, all respecting settings.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const MAX_VOICES := 20
const FADE := 1.0
## Sounds with several takes, <name>_1 .. <name>_n; one is picked per play, never the last one again.
const TAKES := {
	"whoosh": 4, "whoosh_big": 3, "thump": 4, "smash": 3, "clack": 4, "clang": 3, "ring": 2,
	"twang": 3, "flick": 4, "cloth": 4, "pot": 3, "spell_reveal": 1, "spell_gust": 1, "spell_spark": 2,
	"spell_ward": 1, "voice_imp": 3, "voice_husk": 2, "voice_bat": 2, "voice_wisp": 2,
	"voice_mite": 2, "voice_beetle": 2, "voice_soldier": 2, "voice_brute": 2, "roar": 2,
	"shriek": 2, "poof": 2, "step_grass": 4, "step_dirt": 4, "step_wood": 4, "step_stone": 4,
	"land": 2, "skid": 2, "heart": 1, "tuko": 1, "twig": 2, "drip": 3, "gong": 1,
	"owl": 2, "nightbird": 3, "creak": 3, "whisper": 3, "rumble": 2, "pebbles": 3, "chime": 3,
	"ratchet": 2, "howl": 2,
}
## Game event -> its sound, or its layers, each a sound or [sound, dB, pitch]. A name not listed
## here is played as a sound itself.
const SFX_MAP := {
	"shot": "twang", "hit": "thump", "coin": "coins", "pickup": "pickup",
	"oneup": "level_up", "checkpoint": "door", "villager": "chest",
	"death": [["roar", -8.0, 0.7], "ui_error"],
	"click": "ui_click", "confirm": "ui_confirm", "error": "ui_error", "chest": "chest",
	# Hero
	"swing": "whoosh", "swing_heavy": ["whoosh_big", ["cloth", -6.0, 0.8]],
	"kick": ["whoosh_big", ["cloth", -3.0, 1.1]], "effort_dash": [["whoosh_big", 0.0, 1.25], ["skid", -8.0, 1.2]],
	"lid_throw": ["whoosh_big", ["pot", -8.0, 1.3]], "lid_catch": [["clang", -5.0, 1.3], ["pot", -6.0, 1.2]],
	"card": "flick", "dodge": [["cloth", 2.0, 1.0], ["whoosh", -4.0, 0.75]],
	"jump": [["cloth", -4.0, 1.2]], "land": "land", "skid": "skid",
	"hurt": [["thump", 2.0, 0.8], ["slash", -4.0, 0.6]],
	"block": ["clang", ["thump", -4.0, 0.8]], "timed_block": [["clang", 0.0, 1.35], ["smash", -5.0, 1.2]],
	"timed_ring": "ring", "heart": "heart",
	# What a landed hit sounds like, by weight; the weapon's own sound goes on top
	"hit_light": "thump", "hit_finisher": [["thump", 2.0, 0.8], ["smash", -7.0, 1.25]],
	"hit_heavy": ["smash", ["thump", 0.0, 0.7]], "hit_shot": [["thump", -4.0, 1.45]],
	# Enemies (their voices are named in Enemy.VOICES)
	"enemy_swing": [["whoosh", -2.0, 0.8]], "enemy_hit": [["thump", 0.0, 0.7]],
	"enemy_die": ["poof", ["thump", -3.0, 0.6]], "windup": "voice_husk", "screech": "shriek",
	"screech_rasp": [["roar", -5.0, 1.6]], "boss_roar": "roar", "slam": ["smash", ["land", 0.0, 0.6]],
	# World
	"flutter": "cloth_1", "gate": [["door", 0.0, 0.8], ["land", -4.0, 0.7]], "lantern_lit": "potion",
	"quest_done": "level_up", "page": "page", "fight_start": [["gong", -4.0, 0.75]], "fight_won": "gong",
}
## Random pitch spread of every play (x 1 +- JITTER) unless the call passes its own.
const JITTER := 0.08
## Music name -> file in assets/audio/music: the village loop for the lobby, the cave loop in stages.
const MUSIC_MAP := {"lobby": "overworld", "stage": "dungeon"}
## Ambient beds: looping .wav files, played quietly under the music (they follow the SFX setting).
const AMBIENCE_DIR := "res://assets/audio/ambience/"
const BEDS: PackedStringArray = ["night", "wind", "river", "cave", "canopy", "insects", "frogs", "dread", "shimmer", "machine"]
const BED_DB := -12.0
const BED_FADE := 1.5
## Every bed swells and sinks by this much on its own slow clock, so a mix keeps shifting.
const BED_BREATH := 0.22
## What falls silent near a fight, how much of it is left, and how fast it goes and comes back.
const HUSHED: PackedStringArray = ["night", "insects", "frogs"]
const HUSH := 0.12
const HUSH_IN := 0.7
const HUSH_OUT := 7.0
## Minimum seconds between two plays of the same sound (fast fire would otherwise be a buzz).
const MIN_GAP := 0.05
## Frames between two sound files read ahead, and the events whose files come first.
const READ_EVERY := 3
const FIRST: PackedStringArray = ["swing", "hit_light", "hit_finisher", "hit_heavy", "hit_shot", "hurt", "dodge", "enemy_swing",
	"enemy_die", "shot", "card", "lid_throw", "lid_catch", "block", "timed_block", "jump", "land"]
## Two buses made at start, so a volume change reaches sounds and fades already playing.
const MUSIC_BUS := "Music"
const SFX_BUS := "Sfx"
## The fight drums' own bus: it follows the music volume but isn't ducked with it.
const DRUM_BUS := "Drums"
const VOICES_3D := 14
const SFX_DB := -6.0
## Fight drums: how loud, how fast they come and go, and how far the level music steps back.
const DRUM_DB := -9.0
const DRUM_IN := 0.8
const DRUM_OUT := 2.5
const FIGHT_DUCK := 9.0

## Headless runs (smoke, CI, tests) have no output, and a sound started as the game quits is
## reported as a leak, so nothing is played there.
var _has_output := DisplayServer.get_name() != "headless"
var sfx_on := true
var music_on := true
var _cache := {}
var _voices: Array = []
var _next := 0
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _track := ""
var _last := {}
var _voices_3d: Array[AudioStreamPlayer3D] = []
var _next_3d := 0
## Sound -> the take it played last.
var _take := {}
var _drums: AudioStreamPlayer
var _fight := ""
var _drum_level := 0.0
var _music_vol := 1.0
var _duck_db := 0.0
var _duck_rate := 0.0
var _reverb: AudioEffectReverb = null
## Bed name -> {player, want, level}: loudness 0..1 wanted and playing now.
var _beds := {}
var _bed_t := 0.0
var _hush := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in [MUSIC_BUS, SFX_BUS, DRUM_BUS]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for i in MAX_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS
		p.volume_db = SFX_DB
		add_child(p)
		_voices.append(p)
	for i in VOICES_3D:
		var q := AudioStreamPlayer3D.new()
		q.bus = SFX_BUS
		q.unit_size = 9.0
		q.max_distance = 48.0
		q.panning_strength = 1.2
		q.attenuation_filter_cutoff_hz = 6000.0  # far sounds lose their edge
		add_child(q)
		_voices_3d.append(q)
	_drums = AudioStreamPlayer.new()
	_drums.bus = DRUM_BUS
	add_child(_drums)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	for m in [_music_a, _music_b]:
		m.bus = MUSIC_BUS
		m.volume_db = -80.0
		add_child(m)


## On quit, stop every player and drop the streams so no playback outlives the engine
## (otherwise Godot reports leaked Ogg playbacks and "resources still in use" at exit).
func _exit_tree() -> void:
	for b in _beds.values():
		_voices.append(b.player)
	for q in _voices_3d:
		q.stop()
		q.stream = null
	for p in _voices + [_music_a, _music_b, _drums]:
		if p != null:
			(p as AudioStreamPlayer).stop()
			(p as AudioStreamPlayer).stream = null
	_cache.clear()


func apply_settings(settings: Dictionary) -> void:
	_music_vol = float(settings.get("music_vol", 1.0))
	_set_volume(MUSIC_BUS, _music_vol)
	_set_volume(DRUM_BUS, _music_vol)
	_set_volume(SFX_BUS, float(settings.get("sfx_vol", 1.0)))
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


## `volume` 0..1; 0 is silent.
func _set_volume(bus: String, volume: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(i, volume <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(clampf(volume, 0.001, 1.0)))


## Sets the ambient beds to {name: loudness 0..1}; every bed not named fades out. {} = silence.
func ambience(beds: Dictionary) -> void:
	for bed in BEDS:
		ambience_level(bed, float(beds.get(bed, 0.0)))


## Fades one bed toward `level` (0..1).
func ambience_level(bed: String, level: float) -> void:
	if not BEDS.has(bed):
		return
	if not _beds.has(bed):
		if level <= 0.0:
			return
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS
		p.volume_db = -80.0
		add_child(p)
		_beds[bed] = {"player": p, "want": 0.0, "level": 0.0}
	_beds[bed].want = clampf(level, 0.0, 1.0)


## The loudness a bed is heading for (0 when it was never asked for).
func ambience_wanted(bed: String) -> float:
	return float(_beds[bed].want) if _beds.has(bed) else 0.0


## Sound files not read yet (see _read_ahead); null until the list is made.
var _unread: Variant = null
var _read_in := 0


## Reads every sound before it is wanted, one file every few frames from the title screen on. Read
## when first heard, each stopped the game for a moment, and a heavy blow brings four at once.
func _read_ahead() -> void:
	if _unread == null:
		_unread = to_read()
	_read_in -= 1
	if (_unread as Array).is_empty() or _read_in > 0:
		return
	_read_in = READ_EVERY
	var s := _stream((_unread as Array).pop_front())
	# The browser keeps its own copy of a sound, made the first time it plays.
	if s != null and OS.has_feature("web") and not AudioServer.is_stream_registered_as_sample(s):
		AudioServer.register_stream_as_sample(s)


## Every file the game's events may play: what a fight is full of first.
static func to_read() -> Array:
	var names: Array = Array(FIRST)
	names.append_array(SFX_MAP.keys())
	for v in Enemy.voices().values():
		names.append(str(v[0]))
	names.append_array(TAKES.keys())
	names.append_array(WorldPacks.dict("sounds").keys())
	var out := {}
	for n in names:
		for path in files_of(str(n)):
			out[path] = true
	return out.keys()


func _process(delta: float) -> void:
	# Headless runs have no output, and a loop playing at quit is reported as a leak.
	if DisplayServer.get_name() == "headless":
		return
	_read_ahead()
	_tick_beds(delta)
	_tick_drums(delta)


## How loud `bed` plays against what was asked: its slow swell, and the hush near a fight (0..1).
static func bed_gain(bed: String, t: float, hush: float) -> float:
	var i := maxi(BEDS.find(bed), 0)
	var g := 1.0 - BED_BREATH * (0.5 + 0.5 * sin(t * TAU / (19.0 + 5.3 * i) + i * 1.7))
	return g * lerpf(1.0, HUSH, hush) if HUSHED.has(bed) else g


## A looping sound that stands somewhere, as a child of `parent`; null where there is no output.
func place_loop(parent: Node3D, sound: String, db: float, reach: float) -> AudioStreamPlayer3D:
	if DisplayServer.get_name() == "headless":
		return null
	var s := _looped(AMBIENCE_DIR + sound + ".wav")
	if s == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.name = "Loop_" + sound
	p.bus = SFX_BUS
	p.stream = s
	p.volume_db = db if sfx_on else -80.0
	p.unit_size = reach * 0.3
	p.max_distance = reach
	p.autoplay = true  # `parent` may not be in the tree yet
	parent.add_child(p)
	return p


func _tick_beds(delta: float) -> void:
	_bed_t += delta
	_hush = move_toward(_hush, 1.0 if _fight != "" else 0.0, delta / (HUSH_IN if _fight != "" else HUSH_OUT))
	for bed in _beds:
		var b: Dictionary = _beds[bed]
		var p: AudioStreamPlayer = b.player
		b.level = move_toward(float(b.level), float(b.want) if sfx_on else 0.0, delta / BED_FADE)
		if float(b.level) <= 0.0:
			if p.playing:
				p.stop()
			continue
		if not p.playing:
			var s := _looped(AMBIENCE_DIR + str(bed) + ".wav")
			if s == null:
				continue
			p.stream = s
			p.play()
		p.volume_db = BED_DB + linear_to_db(float(b.level) * bed_gain(str(bed), _bed_t, _hush))


## Fades the drums toward the fight asked for, and lowers the music under them and under big hits.
func _tick_drums(delta: float) -> void:
	var on := _fight != "" and music_on
	_drum_level = move_toward(_drum_level, 1.0 if on else 0.0, delta / (DRUM_IN if on else DRUM_OUT))
	if on and not _drums.playing:
		_drums.stream = _looped(MUSIC_DIR + _fight + ".wav")
		if _drums.stream != null:
			_drums.play()
	elif _drums.playing and _drum_level <= 0.0:
		_drums.stop()
	_drums.volume_db = DRUM_DB + linear_to_db(maxf(_drum_level, 0.001))
	_duck_db = maxf(0.0, _duck_db - _duck_rate * delta)
	var down := maxf(_duck_db, FIGHT_DUCK * _drum_level)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(MUSIC_BUS), linear_to_db(clampf(_music_vol, 0.001, 1.0)) - down)


## "fight" or "boss" brings the drums in; "" lets them fade.
func fight(kind: String) -> void:
	if kind == _fight:
		return
	if kind != "" and _drums.playing:
		_drums.stop()  # the other pattern starts from its first beat
	_fight = kind


func fight_kind() -> String:
	return _fight


## Drops the music by `db` at once and brings it back over `seconds`, so a big hit has room.
func duck(db: float, seconds: float) -> void:
	if db < _duck_db:
		return
	_duck_db = db
	_duck_rate = db / maxf(seconds, 0.05)


## Caves and shrines echo. (Web builds play sounds without bus effects, so they stay dry there.)
func echo(on: bool) -> void:
	var bus := AudioServer.get_bus_index(SFX_BUS)
	if _reverb == null:
		if not on:
			return
		_reverb = AudioEffectReverb.new()
		_reverb.room_size = 0.55
		_reverb.damping = 0.6
		_reverb.wet = 0.16
		_reverb.dry = 1.0
		_reverb.hipass = 0.25
		AudioServer.add_bus_effect(bus, _reverb)
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) == _reverb:
			AudioServer.set_bus_effect_enabled(bus, i, on)


## A .wav set to loop end to end.
func _looped(path: String) -> AudioStream:
	var s := _stream(path)
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * float(w.mix_rate))
	return s


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


## The layers of game event `sound` as [[name, dB, pitch], ...].
static func layers(sound: String) -> Array:
	var v: Variant = SFX_MAP.get(sound, sound)
	var out := []
	for item in (v if v is Array else [v]):
		out.append(item if item is Array else [item, 0.0, 1.0])
	return out


## How many takes `sound` has (0: a single file), the world packs' own included.
static func takes_of(sound: String) -> int:
	return int(TAKES.get(sound, WorldPacks.dict("sounds").get(sound, 0)))


## Every file `sound` may play (tests check that they exist).
static func files_of(sound: String) -> PackedStringArray:
	var out := PackedStringArray()
	for l in layers(sound):
		var n := str(l[0])
		if takes_of(n) > 0:
			for i in takes_of(n):
				out.append(_sfx_path("%s_%d" % [n, i + 1]))
		else:
			out.append(_sfx_path(n))
	return out


static func _sfx_path(file: String) -> String:
	var wav := SFX_DIR + file + ".wav"
	return wav if ResourceLoader.exists(wav) else SFX_DIR + file + ".ogg"


## The file for one play of `sound`: any take but the last one used.
func pick_take(sound: String) -> String:
	var n := takes_of(sound)
	if n == 0:
		return sound
	var i := randi_range(1, n)
	if n > 1 and i == int(_take.get(sound, 0)):
		i = i % n + 1
	_take[sound] = i
	return "%s_%d" % [sound, i]


func _sound(sound: String) -> AudioStream:
	var file := pick_take(sound)
	var key := "sfx:" + file
	if not _cache.has(key):
		_cache[key] = _stream(_sfx_path(file))
	return _cache[key]


## False when effects are off or `sound` played less than MIN_GAP ago.
func _may_play(sound: String) -> bool:
	if not sfx_on:
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(sound, -1.0)) < MIN_GAP:
		return false
	_last[sound] = now
	return true


## Plays game event `sound` (all its layers) at `pitch`, with +-`jitter` random spread, `db`
## louder or quieter. The same event never plays twice within MIN_GAP.
func sfx(sound: String, pitch := 1.0, jitter := JITTER, db := 0.0) -> void:
	if not _may_play(sound):
		return
	var spread := 1.0 + randf_range(-jitter, jitter)
	for l in layers(sound):
		var s := _sound(str(l[0]))
		if s == null:
			continue
		var p: AudioStreamPlayer = _voices[_next]
		_next = (_next + 1) % MAX_VOICES
		p.stream = s
		p.volume_db = SFX_DB + db + float(l[1])
		p.pitch_scale = maxf(0.05, pitch * float(l[2]) * spread)
		if _has_output:
			p.play()


## The same, heard from world position `at`: panned to its side and fading with distance.
func sfx_at(sound: String, at: Vector3, pitch := 1.0, db := 0.0) -> void:
	if not _may_play(sound):
		return
	var spread := 1.0 + randf_range(-JITTER, JITTER)
	for l in layers(sound):
		var s := _sound(str(l[0]))
		if s == null:
			continue
		var p := _voices_3d[_next_3d]
		_next_3d = (_next_3d + 1) % VOICES_3D
		p.stream = s
		p.global_position = at
		p.volume_db = db + float(l[1])
		p.pitch_scale = maxf(0.05, pitch * float(l[2]) * spread)
		if _has_output:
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
