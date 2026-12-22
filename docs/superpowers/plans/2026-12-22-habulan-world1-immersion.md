# World 1 Immersion Implementation Plan

> Executed inline in the owner's session ("go all"); verified once at the end (import → GUT →
> smoke → screenshots), per the project's working rule.

**Goal:** World 1 looks, sounds and is laid out like real places.
**Architecture:** New focused files under `scripts/level/` feed the existing `LevelBuilder`;
layouts stay grid JSON and are reshaped by a deterministic dev tool.
**Tech Stack:** Godot 4.7.2 GDScript, Compatibility renderer, Python 3 stdlib + ffmpeg (dev tools).
**Spec:** docs/superpowers/specs/2026-12-22-habulan-world1-immersion-design.md

## Global Constraints

- Validator returns 0 errors for all six levels; Playtime stays in TARGETS.
- Collision, navmesh and solver never read the new visuals.
- `Display.profile() == "low"` halves plants and drops mist sprites.
- Scatter is deterministic per level seed. No downloads. No push, tag or deploy.

## Review Focus

- A `mood` name that doesn't exist: falls back to the theme's default, layout error reported.
- Plants on puzzle cells: none within a gameplay marker's cell.
- A solid landmark on walkable ground: validator error.
- Leaving and reloading a level: ambience nodes and sound beds don't stack.
- Sound switched off in settings: ambience stops too.

## Tasks

- [ ] 1. `Moods` (scripts/level/moods.gd: `get_mood(name, theme) -> Dictionary`), layout key
      `mood`, `WorldSky.build(l, mood) -> Array[Node]` (scripts/level/world_sky.gd),
      assets/shaders/sky_dome.gdshader; Level uses it for themed levels.
- [ ] 2. `GroundLook` (ground_look.gd: `mask_image(l)`, `materials(l, mood)`), ground / water /
      mist shaders, crag cliffs, distant hills.
- [ ] 3. `MeshPen` + `Flora.mesh(kind)`; `LevelBuilder.flora_transforms`; `GroundCover.scatter`.
- [ ] 4. `Landmarks.build(m, rng, cell)`; `LevelLayout.SOLID_DECOR`; validator; kubo on stilts.
- [ ] 5. `Ambience` node; `Audio.ambience(beds)`; tools/dev/make_ambience.py.
- [ ] 6. tools/dev/shape_level.py; six reshaped layouts and heightmaps.
- [ ] 7. Tests: tests/integration/test_immersion.gd plus updated art tests; GUT, smoke, screenshots.
