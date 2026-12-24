class_name Ending
extends Node
## The end of the story, played at the camp the first time home after Hari ng Kadiliman: a few
## short talks under the first dawn, the chosen hero's own last words, then the credits. From then
## on the camp has its morning back (`dress_camp`).

const LAST := "6-B"
const SEEN := "ending"
const SCENES := ["ending_dawn", "ending_guests"]
## The camp's sky once it is over: day coming up behind the balete.
const CAMP_MOOD := {
	"zenith": "#4c6aa8", "mid": "#d89a98", "horizon": "#ffd89a", "cloud": "#ffc8b4", "cover": 0.36, "stars": 0.12,
	"moon": "#fff0c0", "moon_up": 5.0, "moon_size": 0.13, "light": "#ffe2b0", "light_energy": 1.15, "ambient": "#8a86a4", "ambient_energy": 1.2,
	"fog": "#d8a898", "grass_a": "#466a42", "grass_b": "#6a8a4c", "dirt": "#86745a", "eyes": 0, "fireflies": 6, "leaves": 14,
}

signal finished

var _lobby: Lobby3D = null
var _step := -1


static func is_over(save: SaveGame) -> bool:
	return save != null and save.cleared.has(LAST)


static func is_due(save: SaveGame) -> bool:
	return is_over(save) and not save.seen.has(SEEN)


## The talks for a run that ended with `hero_id`.
static func scenes_for(hero_id: String) -> Array[String]:
	var out: Array[String] = []
	out.assign(SCENES)
	out.append("ending_" + hero_id)
	out.append("ending_last")
	return out


## Starts it when it is due (the lobby calls this once it is up).
static func play_if_due(lobby: Lobby3D) -> Ending:
	if not is_due(Game.save):
		return null
	var e := Ending.new()
	e.name = "Ending"
	e._lobby = lobby
	lobby.add_child(e)
	return e


## Morning at the camp: its sky, bunting over the trail, and six lamps for the six seals.
static func dress_camp(camp: Camp) -> void:
	var pen := MeshPen.new()
	Landmarks._bunting(pen)
	var flags := MeshInstance3D.new()
	flags.name = "Bunting"
	flags.mesh = pen.commit(Flora.material(Color.WHITE, 0.15))
	flags.position = Vector3(1.6, 0.1, -6.2)
	camp.add_child(flags)
	var tints: Array = DarkSeal.TINT.values()
	var lamps := MeshPen.new()
	var glow := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for i in 6:
		var a := deg_to_rad(200.0 + 28.0 * float(i))
		var at := Vector3(cos(a), 0, sin(a)) * 4.4
		lamps.tube([at, at + Vector3.UP * 0.35], 0.1, 0.07, 6, Color("#6b4a30"))
		glow.blob(at + Vector3.UP * 0.5, Vector3(0.15, 0.19, 0.15), Color(str(tints[i])), Color("#fff6da"), rng, 0.05, 0.7, 8, 5)
	for pair: Array in [[lamps, 0.0], [glow, 0.9]]:
		var mi := MeshInstance3D.new()
		mi.name = "SealLamps"
		mi.mesh = (pair[0] as MeshPen).commit(Flora.material(Color.WHITE, float(pair[1])))
		camp.add_child(mi)


func _process(_delta: float) -> void:
	if _lobby == null or not is_instance_valid(_lobby):
		return
	# One thing at a time: the run's summary first, then each talk as the one before it closes.
	if _lobby.top_content() != null or _lobby._dialogue_open() or _lobby._dialogues > 0:
		return
	_step += 1
	var scenes := scenes_for(Game.save.selected_hero)
	if _step < scenes.size():
		_lobby.play_dialogue(scenes[_step])
		return
	set_process(false)
	Game.save.seen[SEEN] = true
	Game.persist()
	var c := Credits.new()
	_lobby.add_child(c)
	c.closed.connect(func() -> void:
		finished.emit()
		queue_free())
