extends SceneTree
## Dev: per clip of a KayKit body, when the hands / feet move fastest (a swing's contact) and how
## fast the planted foot slides (a gait's natural ground speed), in seconds and hero-scale metres.
##   godot --headless --path . -s tools/dev/measure_clips.gd

const STEP := 1.0 / 60.0


func _init() -> void:
	var m := (load("res://assets/models/kaykit/adventurers/Barbarian.glb") as PackedScene).instantiate() as Node3D
	root.add_child(m)
	await process_frame
	var sk := m.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap := m.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var bones := []
	for i in sk.get_bone_count():
		bones.append(sk.get_bone_name(i))
	print("BONES ", bones)
	var k := 1.1 / 2.19
	for clip in ap.get_animation_list():
		var s := str(clip)
		if not (s.contains("Attack") or s.contains("Run") or s.contains("Walk") or s.contains("Dodge") \
				or s.contains("Shoot") or s.contains("Throw") or s.contains("Jump") or s.contains("Hit")):
			continue
		var length := ap.get_animation(clip).length
		var out := "%-34s len %.2f" % [s, length]
		var tracks := {"handslot.r": [], "handslot.l": [], "foot.r": [], "foot.l": []}
		ap.play(clip)
		var t := 0.0
		while t <= length:
			ap.seek(t, true)
			for b in tracks:
				var i := sk.find_bone(b)
				tracks[b].append(sk.get_bone_global_pose(i).origin * k if i >= 0 else Vector3.ZERO)
			t += STEP
		for b in tracks:
			var p: Array = tracks[b]
			var best := 0.0
			var at := 0.0
			var low := 1e9
			for v: Vector3 in p:
				low = minf(low, v.y)
			var slide := []
			var down := []
			for i in range(1, p.size()):
				var d: Vector3 = p[i] - p[i - 1]
				if d.length() / STEP > best:
					best = d.length() / STEP
					at = i * STEP
				if p[i].y < low + 0.03:
					slide.append(Vector2(d.x, d.z).length() / STEP)
					if p[i - 1].y >= low + 0.03:
						down.append(snappedf(i * STEP / length, 0.01))
			slide.sort()
			var med: float = slide[slide.size() / 2] if not slide.is_empty() else 0.0
			if b.begins_with("hand"):
				out += " | %s %.1f@%.2f" % [b.right(1), best, at]
			else:
				out += " | f%s %.1f@%.2f slide %.2f down %s" % [b.right(1), best, at, med, down]
		print(out)
	quit()
