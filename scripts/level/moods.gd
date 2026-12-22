class_name Moods
extends RefCounted
## The time of night a level is set in: sky, light, fog and ground colours, and which ambient
## life and sounds go with it. A level names one with its `mood` key.
##
## `moon_yaw` / `light_yaw` are degrees clockwise from north (-Z), so 90 is east. The light
## does not come from the drawn moon: a moon in front of the player would leave everything they
## look at in shadow, so the key light is turned to the side.

const NAMES: PackedStringArray = ["dusk", "river_mist", "deep_night", "blood_moon", "shrine"]
const THEME_DEFAULT := {"forest": "deep_night", "shrine": "shrine"}

const MOODS := {
	"dusk": {
		"zenith": "#1d2258", "mid": "#5a3f78", "horizon": "#c9785f", "mountain": "#3a2a55",
		"cloud": "#a8607a", "moon": "#fff0cf", "moon_yaw": 78.0, "moon_up": 17.0, "moon_size": 0.10,
		"stars": 0.45, "cover": 0.50, "volcano_yaw": 118.0,
		"light": "#ffc9a0", "light_energy": 1.25, "light_yaw": 215.0, "light_up": 38.0,
		"ambient": "#6a62a0", "ambient_energy": 0.85, "fog": "#8a5a6c", "fog_begin": 20.0, "fog_end": 95.0,
		"grass_a": "#3d5a3a", "grass_b": "#587440", "dirt": "#8a6a48", "tint": "#fff2e0",
		"deep": "#2a3358", "shallow": "#5a5a80", "foam": "#e8c0b0",
		"fireflies": 14, "leaves": 14, "eyes": 0, "dead": 0.04, "beds": {"night": 0.55, "wind": 0.5},
	},
	"river_mist": {
		"zenith": "#0c1738", "mid": "#23406e", "horizon": "#6f97b0", "mountain": "#1c3350",
		"cloud": "#5d7ea0", "moon": "#f2f7ff", "moon_yaw": 30.0, "moon_up": 20.0, "moon_size": 0.095,
		"stars": 0.8, "cover": 0.46, "volcano_yaw": 75.0,
		"light": "#cfe2ff", "light_energy": 1.2, "light_yaw": 250.0, "light_up": 42.0,
		"ambient": "#4a6c94", "ambient_energy": 0.85, "fog": "#4f7088", "fog_begin": 14.0, "fog_end": 72.0,
		"grass_a": "#2f5248", "grass_b": "#43694c", "dirt": "#6d6250", "tint": "#dcefff",
		"deep": "#143247", "shallow": "#2f6478", "foam": "#cfe6ee",
		"fireflies": 8, "leaves": 6, "eyes": 0, "dead": 0.05, "beds": {"night": 0.6, "wind": 0.35},
	},
	"deep_night": {
		"zenith": "#060a22", "mid": "#122650", "horizon": "#2f6478", "mountain": "#0e2136",
		"cloud": "#2a4a6a", "moon": "#fdf6dc", "moon_yaw": 340.0, "moon_up": 22.0, "moon_size": 0.085,
		"stars": 1.3, "cover": 0.38, "volcano_yaw": 20.0,
		"light": "#b8d0ff", "light_energy": 1.1, "light_yaw": 235.0, "light_up": 45.0,
		"ambient": "#33588a", "ambient_energy": 0.85, "fog": "#20465a", "fog_begin": 16.0, "fog_end": 78.0,
		"grass_a": "#1f4640", "grass_b": "#2c5a46", "dirt": "#5b5444", "tint": "#cfe6ff",
		"deep": "#0c2a3c", "shallow": "#1d5562", "foam": "#a8e0e0",
		"fireflies": 44, "leaves": 6, "eyes": 8, "dead": 0.08, "beds": {"night": 0.8, "wind": 0.25},
	},
	"blood_moon": {
		"zenith": "#12071c", "mid": "#3a1533", "horizon": "#8a3a3a", "mountain": "#250f22",
		"cloud": "#5a2438", "moon": "#ff9a72", "moon_yaw": 75.0, "moon_up": 21.0, "moon_size": 0.13,
		"stars": 0.5, "cover": 0.52, "volcano_yaw": 130.0,
		"light": "#ffb8a0", "light_energy": 1.05, "light_yaw": 220.0, "light_up": 40.0,
		"ambient": "#5e4478", "ambient_energy": 0.85, "fog": "#4e2738", "fog_begin": 16.0, "fog_end": 76.0,
		"grass_a": "#3c4438", "grass_b": "#54543c", "dirt": "#7a5a4a", "tint": "#ffe0d4",
		"deep": "#2c1830", "shallow": "#5a3048", "foam": "#e0a090",
		"fireflies": 0, "leaves": 18, "eyes": 14, "dead": 0.3, "beds": {"wind": 0.9, "night": 0.2},
	},
	"shrine": {
		"zenith": "#070a1c", "mid": "#1a2248", "horizon": "#3f4a70", "mountain": "#141a34",
		"cloud": "#2e3658", "moon": "#e8ecff", "moon_yaw": 0.0, "moon_up": 24.0, "moon_size": 0.08,
		"stars": 0.9, "cover": 0.45, "volcano_yaw": 40.0,
		"light": "#c4d0ff", "light_energy": 1.0, "light_yaw": 215.0, "light_up": 50.0,
		"ambient": "#48558c", "ambient_energy": 0.8, "fog": "#1f2848", "fog_begin": 14.0, "fog_end": 60.0,
		"grass_a": "#2f3f3a", "grass_b": "#3c4e42", "dirt": "#5a5450", "tint": "#d8e0ff",
		"deep": "#101c34", "shallow": "#284058", "foam": "#a8c0d8",
		"fireflies": 6, "leaves": 0, "eyes": 0, "dead": 0.3, "beds": {"wind": 0.6},
	},
}


## The mood `name`, or the theme's default for an empty or unknown name. {} for the dev theme,
## which keeps its plain test-room lighting.
static func get_mood(mood: String, theme: String) -> Dictionary:
	if theme == "dev":
		return {}
	if MOODS.has(mood):
		return MOODS[mood]
	return MOODS[THEME_DEFAULT.get(theme, "deep_night")]


static func of(l: LevelLayout) -> Dictionary:
	return get_mood(l.mood, l.theme) if l != null else {}


static func color(m: Dictionary, key: String) -> Color:
	return Color(str(m.get(key, "#808080")))


## Unit vector toward a point in the sky at `yaw_deg` (0 north, 90 east) and `up_deg` elevation.
static func sky_dir(yaw_deg: float, up_deg: float) -> Vector3:
	var y := deg_to_rad(yaw_deg)
	var u := deg_to_rad(up_deg)
	return Vector3(sin(y) * cos(u), sin(u), -cos(y) * cos(u))
