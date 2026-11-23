class_name RigAnimator
extends Node
## Procedural motion for a Rig: sine bob, leg swing, squash and stretch, arm recoil,
## a white flash on hurt, fall + fade on die. Uses only the parts the rig has, so
## frame-by-frame sheets can replace it later behind the same play() call.
## No gameplay logic: gameplay says play("run") and the pose follows.

## Emitted once when a one-shot that ends the animation (die) has played out.
signal finished(state: String)

const STATES: Array[String] = [
	"idle", "run", "jump", "fall", "shoot", "crouch", "hurt", "die", "swoop"
]

# Amplitudes. Offsets are rig px (source-sheet pixels), angles radians, rates rad/s.
const IDLE_RATE := 2.6
const IDLE_BOB := 1.2
const IDLE_BREATH := 0.012
const IDLE_HEAD_SWAY := 0.02
const RUN_RATE := 16.0
const RUN_BOB := 2.5
const RUN_LEAN := 0.12
const RUN_LEG_SWING := 0.75
const RUN_LEG_LIFT := 4.0
const RUN_LEGS_SWAY := 2.0
const JUMP_STRETCH := Vector2(0.92, 1.1)
const JUMP_LEG_TUCK := 0.45
const FALL_STRETCH := Vector2(0.96, 1.06)
const FALL_LEG_SPREAD := 0.3
const CROUCH_DROP := 8.0
const CROUCH_SQUASH := Vector2(1.06, 0.82)
const CROUCH_LEG_BEND := 0.4
const SHOOT_TIME := 0.18
const SHOOT_ARM_KICK := 0.45
const SHOOT_BODY_KICK := 3.0
const SHOOT_LEAN := 0.05
const HURT_TIME := 0.3
const HURT_KICK := 5.0
const HURT_LEAN := 0.22
const DIE_TIME := 0.8
const DIE_ROT := 1.2
const DIE_FALL := 70.0
const DIE_FADE_START := 0.4
const DIE_FLASH_TIME := 0.15
const HOVER_BOB := 4.0
const HOVER_RATE := 3.2
const FLAP_RATE := 11.0
const FLAP_AMP := 0.5
const FLAP_BIAS := 0.1
const WING_DROOP := -0.7
const SWOOP_LEAN := 0.55
const SWOOP_FLAP_RATE := 18.0
const SWOOP_FLAP_AMP := 0.18
const SWOOP_WING_TUCK := 0.5
const DANGLE_SWAY := 0.16
const DANGLE_RATE := 2.4

var state := "idle"

var _rig: Rig
var _rest: Dictionary = {}
var _has_wings := false
var _clock := 0.0
var _t := 0.0
var _shoot_t := -1.0
var _hurt_t := -1.0
var _done := false


## Called by Rig.build once the parts exist.
func bind(rig: Rig) -> void:
	_rig = rig
	for n in rig.part_names():
		var s := rig.part(n)
		_rest[n] = {
			"pos": s.position,
			"rot": s.rotation,
			"scale": s.scale,
			"follower": s.get_parent() == rig.visual and n != "body",
		}
	_has_wings = (
		_rest.has("wings") or _rest.has("wing_back") or _rest.has("wing_front")
	)


func play(new_state: String) -> void:
	if not STATES.has(new_state):
		push_warning("RigAnimator: unknown state '%s'" % new_state)
		return
	match new_state:
		"shoot":
			_shoot_t = 0.0
		"hurt":
			_hurt_t = 0.0
		_:
			if state == "die" and new_state != "die":
				_revive()
			if new_state != state:
				state = new_state
				_t = 0.0
				_done = false


func _revive() -> void:
	_rig.modulate.a = 1.0
	_rig.set_flash(0.0)
	_rig.visual.rotation = 0.0
	_rig.visual.position = Vector2.ZERO
	_shoot_t = -1.0
	_hurt_t = -1.0


func _process(delta: float) -> void:
	if _rig == null:
		return
	_clock += delta
	_t += delta
	if _shoot_t >= 0.0:
		_shoot_t += delta
		if _shoot_t >= SHOOT_TIME:
			_shoot_t = -1.0
	if _hurt_t >= 0.0:
		_hurt_t += delta
		if _hurt_t >= HURT_TIME:
			_hurt_t = -1.0
	_pose()


func _pose() -> void:
	# Pose channels, filled in by the state, then applied to whichever parts exist.
	var up := Vector2.ZERO # offset of the whole upper body
	var lean := 0.0
	var squash := Vector2.ONE
	var head_rot := 0.0
	var arm_rot := 0.0
	var arm_off := Vector2.ZERO
	var leg_f := 0.0
	var leg_b := 0.0
	var lift_f := 0.0
	var lift_b := 0.0
	var legs_rot := 0.0
	var legs_off := Vector2.ZERO
	var flap := 0.0
	var wing_scale_y := 1.0
	var flash := 0.0

	var s := _clock
	match state:
		"idle":
			var w := sin(s * IDLE_RATE)
			up.y = w * IDLE_BOB
			squash = Vector2(1.0 - w * IDLE_BREATH, 1.0 + w * IDLE_BREATH)
			head_rot = sin(s * IDLE_RATE - 0.8) * IDLE_HEAD_SWAY
			flap = sin(s * FLAP_RATE) * FLAP_AMP + FLAP_BIAS
			if _has_wings:
				up.y = sin(s * HOVER_RATE) * HOVER_BOB
				arm_rot = sin(s * DANGLE_RATE) * DANGLE_SWAY
				leg_b = sin(s * DANGLE_RATE) * DANGLE_SWAY
		"run":
			var ph := s * RUN_RATE
			up.y = -absf(sin(ph)) * RUN_BOB
			lean = RUN_LEAN
			head_rot = -RUN_LEAN * 0.5
			if not _has_wings:
				leg_f = sin(ph) * RUN_LEG_SWING
				leg_b = -sin(ph) * RUN_LEG_SWING
				lift_f = maxf(cos(ph), 0.0) * RUN_LEG_LIFT
				lift_b = maxf(-cos(ph), 0.0) * RUN_LEG_LIFT
			legs_rot = sin(ph) * 0.06
			legs_off = Vector2(sin(ph) * RUN_LEGS_SWAY, -absf(cos(ph)) * 1.5)
			if not _has_wings:
				arm_rot = -sin(ph) * 0.5
			flap = sin(s * FLAP_RATE) * FLAP_AMP + FLAP_BIAS
			if _has_wings:
				up.y = sin(s * HOVER_RATE) * HOVER_BOB
				lean = RUN_LEAN * 0.6
		"jump":
			squash = JUMP_STRETCH
			leg_f = JUMP_LEG_TUCK
			leg_b = -JUMP_LEG_TUCK * 0.6
			arm_rot = -0.5
			head_rot = -0.05
			flap = sin(s * FLAP_RATE) * FLAP_AMP + FLAP_BIAS
		"fall":
			squash = FALL_STRETCH
			leg_f = FALL_LEG_SPREAD
			leg_b = -FALL_LEG_SPREAD
			arm_rot = 0.6
			head_rot = 0.05
			flap = 0.45 + sin(s * FLAP_RATE) * 0.1
		"crouch":
			up.y = CROUCH_DROP
			squash = CROUCH_SQUASH
			leg_f = CROUCH_LEG_BEND
			leg_b = -CROUCH_LEG_BEND
			head_rot = 0.06
		"swoop":
			lean = SWOOP_LEAN
			up.x = 3.0
			head_rot = 0.1
			arm_rot = -0.7
			leg_f = 0.4
			leg_b = 0.2
			flap = SWOOP_WING_TUCK + sin(s * SWOOP_FLAP_RATE) * SWOOP_FLAP_AMP
		"die":
			var p := clampf(_t / DIE_TIME, 0.0, 1.0)
			flap = WING_DROOP
			head_rot = 0.3 * p
			arm_rot = 0.8 * p
			leg_f = 0.5 * p
			leg_b = -0.3 * p
			wing_scale_y = 1.0 - 0.3 * p
			flash = clampf(1.0 - _t / DIE_FLASH_TIME, 0.0, 1.0)
			_pose_die(p)
			if p >= 1.0 and not _done:
				_done = true
				finished.emit("die")
		_:
			pass

	if state != "die":
		# One-shot overlays on top of whatever the base state is doing.
		if _shoot_t >= 0.0:
			var k := 1.0 - _shoot_t / SHOOT_TIME
			k *= k
			arm_rot -= SHOOT_ARM_KICK * k
			up.x -= SHOOT_BODY_KICK * k
			lean -= SHOOT_LEAN * k
			arm_off.x -= 2.0 * k
		if _hurt_t >= 0.0:
			var k2 := 1.0 - _hurt_t / HURT_TIME
			k2 *= k2
			up.x -= HURT_KICK * k2
			lean -= HURT_LEAN * k2
			head_rot -= HURT_LEAN * k2
			flash = maxf(flash, k2)
	_rig.set_flash(flash)

	_apply(up, lean, squash, head_rot, arm_rot, arm_off, leg_f, leg_b, lift_f, lift_b,
			legs_rot, legs_off, flap, wing_scale_y)


## Fall backwards, drop, then fade. Moves the visual node, never the rig root.
func _pose_die(p: float) -> void:
	_rig.visual.rotation = -DIE_ROT * _rig.facing() * p * p
	_rig.visual.position = Vector2(-6.0 * _rig.facing() * p, DIE_FALL * p * p)
	var fade := clampf((_t / DIE_TIME - DIE_FADE_START) / (1.0 - DIE_FADE_START), 0.0, 1.0)
	_rig.modulate.a = 1.0 - fade


func _apply(up: Vector2, lean: float, squash: Vector2, head_rot: float, arm_rot: float,
		arm_off: Vector2, leg_f: float, leg_b: float, lift_f: float, lift_b: float,
		legs_rot: float, legs_off: Vector2, flap: float, wing_scale_y: float) -> void:
	var body_rest := Vector2.ZERO
	var body := _rig.part("body")
	if body != null:
		var r: Dictionary = _rest["body"]
		body_rest = r.pos
		body.position = r.pos + up
		body.rotation = r.rot + lean
		body.scale = r.scale * squash

	# Head and arm hang off the body without being scaled by its squash.
	for n in ["head", "arm"]:
		var p := _rig.part(n)
		if p == null:
			continue
		var pr: Dictionary = _rest[n]
		var extra := head_rot if n == "head" else arm_rot
		var off := arm_off if n == "arm" else Vector2.ZERO
		if pr.follower:
			var rel: Vector2 = (pr.pos - body_rest) * squash
			p.position = body_rest + up + rel.rotated(lean) + off
			p.rotation = pr.rot + lean + extra
		else:
			p.position = pr.pos + off
			p.rotation = pr.rot + extra

	_leg("leg_front", leg_f, lift_f)
	_leg("leg_back", leg_b, lift_b)
	var legs := _rig.part("legs")
	if legs != null:
		var lr: Dictionary = _rest["legs"]
		legs.position = lr.pos + legs_off
		legs.rotation = lr.rot + legs_rot

	var wb := _rig.part("wing_back")
	if wb != null:
		wb.rotation = _rest["wing_back"].rot + flap
	var wf := _rig.part("wing_front")
	if wf != null:
		wf.rotation = _rest["wing_front"].rot - flap
	var ws := _rig.part("wings")
	if ws != null:
		var wr: Dictionary = _rest["wings"]
		ws.scale = Vector2(wr.scale.x, wr.scale.y * clampf(wing_scale_y * (1.0 + flap), 0.2, 1.6))


func _leg(n: String, rot: float, lift: float) -> void:
	var p := _rig.part(n)
	if p == null:
		return
	var r: Dictionary = _rest[n]
	p.position = r.pos + Vector2(0.0, -lift)
	p.rotation = r.rot + rot
