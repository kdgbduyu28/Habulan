class_name Progress
extends RefCounted
## Campaign progress: cleared stages, stars earned and found secrets. Data only here;
## unlock logic is added alongside it.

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
