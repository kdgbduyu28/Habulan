class_name Moods
extends RefCounted
## The time of night (or the part of the underground) a level is set in: sky, light, fog and ground colours, and which ambient
## life and sounds go with it. A level names one with its `mood` key.
##
## `moon_yaw` / `light_yaw` are degrees clockwise from north (-Z), so 90 is east. The light
## does not come from the drawn moon: a moon in front of the player would leave everything they
## look at in shadow, so the key light is turned to the side.

const NAMES: PackedStringArray = ["dusk", "river_mist", "deep_night", "blood_moon", "shrine", "burrow", "mushroom", "crystal", "workshop"]
const THEME_DEFAULT := {"forest": "deep_night", "shrine": "shrine", "burrow": "burrow"}

const MOODS := {
	"dusk": {
		"zenith": "#1d2258", "mid": "#5a3f78", "horizon": "#c9785f", "mountain": "#3a2a55",
		"cloud": "#a8607a", "moon": "#fff0cf", "moon_yaw": 78.0, "moon_up": 17.0, "moon_size": 0.10,
		"stars": 0.45, "cover": 0.50, "volcano_yaw": 118.0,
		"light": "#ffc9a0", "light_energy": 1.25, "light_yaw": 215.0, "light_up": 38.0,
		"ambient": "#6a62a0", "ambient_energy": 1.25, "fog": "#8a5a6c", "fog_begin": 20.0, "fog_end": 95.0,
		"grass_a": "#3d5a3a", "grass_b": "#587440", "dirt": "#8a6a48", "tint": "#fff2e0",
		"deep": "#2a3358", "shallow": "#5a5a80", "foam": "#e8c0b0",
		"fireflies": 14, "leaves": 14, "eyes": 0, "dead": 0.04, "beds": {"night": 0.4, "wind": 0.35, "canopy": 0.6, "insects": 0.45}, "calls": ["nightbird", "nightbird", "twig", "flutter", "creak", "tuko"],
	},
	"river_mist": {
		"zenith": "#0c1738", "mid": "#23406e", "horizon": "#6f97b0", "mountain": "#1c3350",
		"cloud": "#5d7ea0", "moon": "#f2f7ff", "moon_yaw": 30.0, "moon_up": 20.0, "moon_size": 0.095,
		"stars": 0.8, "cover": 0.46, "volcano_yaw": 75.0,
		"light": "#cfe2ff", "light_energy": 1.2, "light_yaw": 250.0, "light_up": 42.0,
		"ambient": "#4a6c94", "ambient_energy": 1.25, "fog": "#4f7088", "fog_begin": 14.0, "fog_end": 72.0,
		"grass_a": "#2f5248", "grass_b": "#43694c", "dirt": "#6d6250", "tint": "#dcefff",
		"deep": "#143247", "shallow": "#2f6478", "foam": "#cfe6ee",
		"fireflies": 8, "leaves": 6, "eyes": 0, "dead": 0.05, "beds": {"night": 0.35, "wind": 0.3, "canopy": 0.35, "insects": 0.35, "frogs": 0.7}, "calls": ["owl", "nightbird", "creak", "flutter", "twig"],
	},
	"deep_night": {
		"zenith": "#060a22", "mid": "#122650", "horizon": "#2f6478", "mountain": "#0e2136",
		"cloud": "#2a4a6a", "moon": "#fdf6dc", "moon_yaw": 340.0, "moon_up": 22.0, "moon_size": 0.085,
		"stars": 1.3, "cover": 0.38, "volcano_yaw": 20.0,
		"light": "#b8d0ff", "light_energy": 1.1, "light_yaw": 235.0, "light_up": 45.0,
		"ambient": "#33588a", "ambient_energy": 1.25, "fog": "#20465a", "fog_begin": 16.0, "fog_end": 78.0,
		"grass_a": "#1f4640", "grass_b": "#2c5a46", "dirt": "#5b5444", "tint": "#cfe6ff",
		"deep": "#0c2a3c", "shallow": "#1d5562", "foam": "#a8e0e0",
		"fireflies": 44, "leaves": 6, "eyes": 8, "dead": 0.08, "beds": {"night": 0.6, "wind": 0.25, "canopy": 0.4, "insects": 0.7, "frogs": 0.2, "dread": 0.2}, "calls": ["owl", "owl", "tuko", "twig", "creak", "howl"],
	},
	"blood_moon": {
		"zenith": "#12071c", "mid": "#3a1533", "horizon": "#8a3a3a", "mountain": "#250f22",
		"cloud": "#5a2438", "moon": "#ff9a72", "moon_yaw": 75.0, "moon_up": 21.0, "moon_size": 0.13,
		"stars": 0.5, "cover": 0.52, "volcano_yaw": 130.0,
		"light": "#ffb8a0", "light_energy": 1.05, "light_yaw": 220.0, "light_up": 40.0,
		"ambient": "#5e4478", "ambient_energy": 1.25, "fog": "#4e2738", "fog_begin": 16.0, "fog_end": 76.0,
		"grass_a": "#3c4438", "grass_b": "#54543c", "dirt": "#7a5a4a", "tint": "#ffe0d4",
		"deep": "#2c1830", "shallow": "#5a3048", "foam": "#e0a090",
		"fireflies": 0, "leaves": 18, "eyes": 14, "dead": 0.3, "beds": {"wind": 0.8, "night": 0.12, "canopy": 0.5, "dread": 0.6}, "calls": ["whisper", "whisper", "howl", "creak", "twig"],
	},
	"shrine": {
		"zenith": "#070a1c", "mid": "#1a2248", "horizon": "#3f4a70", "mountain": "#141a34",
		"cloud": "#2e3658", "moon": "#e8ecff", "moon_yaw": 0.0, "moon_up": 24.0, "moon_size": 0.08,
		"stars": 0.9, "cover": 0.45, "volcano_yaw": 40.0,
		"light": "#c4d0ff", "light_energy": 1.0, "light_yaw": 215.0, "light_up": 50.0,
		"ambient": "#48558c", "ambient_energy": 1.1, "fog": "#1f2848", "fog_begin": 14.0, "fog_end": 60.0,
		"grass_a": "#2f3f3a", "grass_b": "#3c4e42", "dirt": "#5a5450", "tint": "#d8e0ff",
		"deep": "#101c34", "shallow": "#284058", "foam": "#a8c0d8",
		"fireflies": 6, "leaves": 0, "eyes": 0, "dead": 0.3, "beds": {"wind": 0.35, "cave": 0.5, "dread": 0.5}, "calls": ["whisper", "drip", "pebbles", "creak"],
	},
	"burrow": {
		"moon_yaw": 0.0, "moon_up": -60.0, "moon_size": 0.01, "stars": 0.0, "cover": 0.3,
		"volcano_yaw": 180.0, "zenith": "#170f0c", "mid": "#2c1c14", "horizon": "#5c3c26", "mountain": "#2a1a12",
		"cloud": "#38251a", "moon": "#2c1c14", "light": "#ffd6a0", "light_energy": 1.15, "light_yaw": 215.0,
		"light_up": 52.0, "ambient": "#7a5f58", "ambient_energy": 1.2, "fog": "#52361f", "fog_begin": 16.0,
		"fog_end": 70.0, "grass_a": "#4a4a2c", "grass_b": "#62592f", "dirt": "#9a7348", "litter": "#3e2c1e",
		"mud": "#33251c", "rock_a": "#6a4c36", "rock_b": "#4a3426", "tint": "#fff0dc", "deep": "#1c2a30",
		"shallow": "#3f5a58", "foam": "#e0cba0", "fireflies": 26, "motes": "#ffcf7a", "leaves": 5,
		"eyes": 0, "dead": 0.0, "beds": {"wind": 0.15, "cave": 0.8, "dread": 0.15, "insects": 0.1}, "calls": ["rumble", "pebbles", "drip", "drip", "creak"], "trees": ["root_pillar", "root_pillar", "shroom_tall", "root_bend", "shroom_fat"], "under": ["fern", "roots", "mushrooms", "pebbles", "bush"],
		"floor": ["grass", "grass", "pebbles", "leaves", "mushrooms"],
	},
	"mushroom": {
		"moon_yaw": 0.0, "moon_up": -60.0, "moon_size": 0.01, "stars": 0.0, "cover": 0.3,
		"volcano_yaw": 180.0, "zenith": "#08161c", "mid": "#10323a", "horizon": "#2f7a74", "mountain": "#0f2c34",
		"cloud": "#164248", "moon": "#10323a", "light": "#c8fff0", "light_energy": 1.05, "light_yaw": 230.0,
		"light_up": 50.0, "ambient": "#3f7a80", "ambient_energy": 1.25, "fog": "#22605e", "fog_begin": 15.0,
		"fog_end": 72.0, "grass_a": "#24504a", "grass_b": "#35705a", "dirt": "#6d6a58", "litter": "#2c3a38",
		"mud": "#23343a", "rock_a": "#3c5a5e", "rock_b": "#284248", "tint": "#e4fff6", "deep": "#0c3038",
		"shallow": "#2a7a78", "foam": "#b0ffe8", "fireflies": 50, "motes": "#8affe0", "leaves": 0,
		"eyes": 0, "dead": 0.0, "beds": {"cave": 0.7, "shimmer": 0.35, "frogs": 0.35, "insects": 0.25}, "calls": ["drip", "drip", "chime", "rumble"], "trees": ["shroom_blue", "shroom_blue", "shroom_tall", "root_pillar", "shroom_fat"], "under": ["mushrooms", "fern", "shroom_fat", "grass_tall", "gabi"],
		"floor": ["grass", "grass", "mushrooms", "fern", "flowers"],
	},
	"crystal": {
		"moon_yaw": 0.0, "moon_up": -60.0, "moon_size": 0.01, "stars": 0.0, "cover": 0.3,
		"volcano_yaw": 180.0, "zenith": "#0d0a1e", "mid": "#201840", "horizon": "#4f3f86", "mountain": "#1a1434",
		"cloud": "#2a2050", "moon": "#201840", "light": "#dccbff", "light_energy": 1.0, "light_yaw": 225.0,
		"light_up": 52.0, "ambient": "#5f52a0", "ambient_energy": 1.25, "fog": "#382c66", "fog_begin": 14.0,
		"fog_end": 64.0, "grass_a": "#3a3658", "grass_b": "#494068", "dirt": "#6d5f7a", "litter": "#2a2440",
		"mud": "#262040", "rock_a": "#5a4c80", "rock_b": "#3a305c", "tint": "#efe6ff", "deep": "#181040",
		"shallow": "#4a3a90", "foam": "#d8c8ff", "fireflies": 30, "motes": "#cfaaff", "leaves": 0,
		"eyes": 0, "dead": 0.0, "beds": {"wind": 0.15, "cave": 0.7, "shimmer": 0.85}, "calls": ["chime", "chime", "pebbles", "drip"], "trees": ["crystal_spire", "crystal_spire", "root_pillar", "crystal_spire", "shroom_blue"], "under": ["crystal_small", "pebbles", "pebbles", "roots"],
		"floor": ["pebbles", "crystal_small", "pebbles"],
	},
	"workshop": {
		"moon_yaw": 0.0, "moon_up": -60.0, "moon_size": 0.01, "stars": 0.0, "cover": 0.3,
		"volcano_yaw": 180.0, "zenith": "#140a08", "mid": "#33160e", "horizon": "#7a3a1c", "mountain": "#26120c",
		"cloud": "#40200f", "moon": "#33160e", "light": "#ffc48a", "light_energy": 1.15, "light_yaw": 215.0,
		"light_up": 52.0, "ambient": "#7a5550", "ambient_energy": 1.15, "fog": "#4a2414", "fog_begin": 14.0,
		"fog_end": 62.0, "grass_a": "#4a3a2c", "grass_b": "#584432", "dirt": "#8a6a4c", "litter": "#3a2a20",
		"mud": "#2c201a", "rock_a": "#6a4a38", "rock_b": "#463024", "tint": "#ffeeda", "deep": "#3a1408",
		"shallow": "#a0481c", "foam": "#ffd08a", "fireflies": 22, "motes": "#ff9a4a", "leaves": 0,
		"eyes": 0, "dead": 0.0, "beds": {"wind": 0.2, "cave": 0.55, "machine": 0.75}, "calls": ["ratchet", "ratchet", "drip", "creak"], "trees": ["root_pillar", "root_bend", "root_pillar", "crystal_spire"], "under": ["scraps", "pebbles", "roots"],
		"floor": ["pebbles", "scraps", "pebbles"],
	},
}


## The mood `name`, or the theme's default for an empty or unknown name. {} for the dev theme,
## which keeps its plain test-room lighting.
static func get_mood(mood: String, theme: String) -> Dictionary:
	if theme == "dev":
		return {}
	if MOODS.has(mood):
		return MOODS[mood]
	var more := WorldPacks.dict("moods")
	if more.has(mood):
		return more[mood]
	var t: Variant = WorldPacks.dict("themes").get(theme)
	if t is Dictionary and more.has(str((t as Dictionary).get("mood", ""))):
		return more[str((t as Dictionary).mood)]
	return MOODS[THEME_DEFAULT.get(theme, "deep_night")]


static func has_mood(mood: String) -> bool:
	return NAMES.has(mood) or WorldPacks.dict("moods").has(mood)


static func of(l: LevelLayout) -> Dictionary:
	return get_mood(l.mood, l.theme) if l != null else {}


static func color(m: Dictionary, key: String) -> Color:
	return Color(str(m.get(key, "#808080")))


## Unit vector toward a point in the sky at `yaw_deg` (0 north, 90 east) and `up_deg` elevation.
static func sky_dir(yaw_deg: float, up_deg: float) -> Vector3:
	var y := deg_to_rad(yaw_deg)
	var u := deg_to_rad(up_deg)
	return Vector3(sin(y) * cos(u), sin(u), -cos(y) * cos(u))
