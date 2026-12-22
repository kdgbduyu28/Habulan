# Habulan — World 1 immersion pass (design)

Approved by the owner 2026-12-22 ("go all", from the proposal in chat).

## Intent

The owner: "levels and environment still feels empty and sandbox like... i cant feel the
immersion that i am in the game and level... more level designs, environment, terrain, the
sky, etc". World 1 must read as real places in a Filipino-folklore forest at night, not
props on a flat test map.

## Goals

1. **Sky.** Big moon, stars, drifting clouds, mountain silhouettes (one volcano cone). A mood
   per level: 1-1 dusk, 1-2 moonlit river mist, 1-3 deep night with fireflies, 1-4 red moon.
   The boss arena is open to the red moon; the shrine keeps its roof.
2. **Terrain.** Blended grass / dirt / mud, worn soft-edged paths, craggy cliffs and ravine
   walls, riverbanks, moving water with foam, distant hills past the map edge.
3. **Forest.** Balete, bamboo, banana, coconut and broadleaf trees replace the pines; grass,
   ferns, gabi, roots, reeds, mushrooms and fallen leaves on the ground.
4. **Levels.** The rectangles become irregular clearings with tree islands and bending
   trails. Every outdoor level gets landmarks and small stories (giant balete, kubo, well,
   kalesa, anito, ruins, campfire, bangka).
5. **Life.** Night ambience, river sound near water, fireflies, falling leaves, birds that
   scatter, eyes that blink in the trees.

## Non-goals

Puzzles, fights, controls, combat numbers, new enemies, World 2, downloads, releases.

## Anti-goals

- A level any hero can't finish. - Phone frame rate falling: detail scales with the "low"
profile. - Scenery hiding enemies, pickups or puzzle pieces.

## Approaches

- **A. Rebuild the look and reshape the grids (picked).** The grid stays the truth for
  collision, solver and navmesh, so the validator still proves every level.
- B. Scenery only: quicker, but the big rectangles stay.
- C. Hand-sculpted terrain: most natural, but redoes puzzle, enemy and solver systems.

## Decided how (builder's calls)

Everything is code-built (no downloads). The sky is a camera-following dome with one shader.
Ground colour comes from a per-level mask texture (path / forest edge / water). Plants are
vertex-coloured meshes in chunked MultiMeshes with a visibility range. Environment pieces have
no ink outline, so heroes, enemies and puzzle objects stand out. Sounds are synthesised.
