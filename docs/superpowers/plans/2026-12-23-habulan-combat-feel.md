# Combat feel plan

Spec: ../specs/2026-12-23-habulan-combat-feel-design.md. Built in one session on `feat/combat-feel`.

1. **Figure**: `play_move(state, seconds)` lines the clip's contact up with the hit window and lets
   the follow-through finish; `locomote(state, ground_speed)`; `foot_fell()`; lean, squash, punch.
2. **Movement** (hero, traversal, vitals, camera, project): interpolation, sprint, dodge, landing.
3. **ComboBook** (pure): `press(now) -> {step, move}`, routes, pause finisher. Used by Totoy and Teks.
4. **Impact**: `HitInfo.weight` 0/1/2, `SwingTrail`, `Feedback.impact/dust`, `EnemyLook.recoil`.
5. **Audio**: sound lists, `sfx_at`, `duck`, `fight`; `Footsteps.surface`; `tools/dev/make_combat_audio.py`.
6. **Check**: tools/test.sh, tools/smoke.sh, then play it in a window.

Review focus: lunging off a ledge; sprint with stamina gone while Dodge stays held; sprint jumps over
puzzle gaps; hero swap or death mid-swing leaving a trail or lean behind; teleports streaking.
