class_name Progress
extends RefCounted
## Campaign progress: cleared stages, stars earned and found secrets, plus the
## unlock and star rules.

var cleared := {}  # stage id -> true
var stars := {}    # stage id -> [bool, bool, bool]
var secrets := {}  # secret id -> true


func to_dict() -> Dictionary:
	return {"cleared": cleared.duplicate(), "stars": stars.duplicate(true), "secrets": secrets.duplicate()}


static func from_dict(d: Dictionary) -> Progress:
	var p := Progress.new()
	var c: Variant = d.get("cleared", {})
	if c is Dictionary:
		for k in c:
			p.cleared[str(k)] = true
	var st: Variant = d.get("stars", {})
	if st is Dictionary:
		for k in st:
			var arr: Variant = st[k]
			var out: Array = [false, false, false]
			if arr is Array:
				for i in mini(3, arr.size()):
					out[i] = bool(arr[i])
			p.stars[str(k)] = out
	var sec: Variant = d.get("secrets", {})
	if sec is Dictionary:
		for k in sec:
			p.secrets[str(k)] = true
	return p


## World number of a stage id ("2-3" -> 2). 0 when malformed.
static func world_of(stage_id: String) -> int:
	var head := stage_id.split("-")[0]
	return int(head) if head.is_valid_int() else 0


## A stage is playable when its world is open and the stage before it is cleared.
## The first stage of world 1 is always open; the first of a later world needs the
## previous world's last stage (its boss) cleared.
func is_unlocked(stage_id: String) -> bool:
	var w := world_of(stage_id)
	if w <= 0 or not bool(Db.world(w).get("open", false)):
		return false
	var ids := Db.world_node_ids(w)
	var idx := ids.find(stage_id)
	if idx < 0:
		return false
	if idx > 0:
		return cleared.has(ids[idx - 1])
	if w == 1:
		return true
	var prev := Db.world_node_ids(w - 1)
	return not prev.is_empty() and cleared.has(prev[prev.size() - 1])


func star_count(stage_id: String) -> int:
	var n := 0
	for got in stars.get(stage_id, []):
		if got:
			n += 1
	return n


func world_stars(world: int) -> int:
	var n := 0
	for id in Db.world_node_ids(world):
		n += star_count(id)
	return n


## ORs `got` ([bool, bool, bool]) into the stored stars. Returns how many stars are new.
func merge_stars(stage_id: String, got: Array) -> int:
	var cur: Array = stars.get(stage_id, [false, false, false]).duplicate()
	var added := 0
	for i in 3:
		if i < got.size() and bool(got[i]) and not bool(cur[i]):
			cur[i] = true
			added += 1
	stars[stage_id] = cur
	return added
