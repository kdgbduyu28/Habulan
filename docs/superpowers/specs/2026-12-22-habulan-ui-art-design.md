# Habulan UI pass: art theme, camp, fight HUD, rewards, menus

**Why (owner, 2026-12-22):** the homepage and conversations feel too basic and don't use our art; the
homepage camp looks outdated next to the levels; fights are hard to read (enemy HP bars). Owner said
"go all". Target look: `docs/concept/ui-direction-home.png` (its overlapping labels are a mock slip).

**Not in this pass:** pushing, releasing, new levels, new hand-drawn art, changing balance.

## Look
Ink-black outlines (`#0c070a`), brush-stroke plates like the name tags in `heroes.webp`, ember / blood-moon
colours, Lilita One everywhere. Hero and monster art is cut from `docs/concept/*.webp`; characters with no
drawing get portraits rendered from their own game models.

## Approaches
1. **Picked: re-skin the shared UiKit and extend the current screens.** Every panel changes at once and
   behaviour and tests stay.
2. Rebuild the UI as Godot scenes with a Theme: prettier editing, but rewrites working code.
3. Paint only the homepage: quick, but it would clash with every other screen.

## Shared contract (UiKit; assets in `assets/ui/`)
- `UiKit.INK`; `UiKit.portrait(id, size) -> Control`; `UiKit.portrait_texture(id) -> Texture2D|null`
- `UiKit.hero_art(id) -> Texture2D|null` (full figure)
- `UiKit.icon(id) -> Texture2D|null`: journal cart shield gear exit coin wood scrap dust dodge jump lock
  attack guard aim use pause lid slingshot card reveal heart volume screen star check turn
- `UiKit.brush(style) -> StyleBoxTexture`, style in red gold pink purple green blue (ink with a coloured
  rim), solid_gold, solid_red, ink
- `UiKit.brush_label(text, size, style, color := TEXT) -> PanelContainer`

## Parts and rules
- **Homepage:** selected hero's full art at the left in front of a moon disc, HABULAN brush title, brush
  name plate, three face chips to swap hero, icon menu with badges, gold brush START ADVENTURE.
- **Camp:** built with the levels' own sky, ground, plants, landmarks and ambience.
- **Conversations:** compact bottom panel (about 190 px) with torn brush edge, big speaker portrait,
  brush name tag, line counter, blinking arrow. The player's hero listens, dimmed, on the right.
- **Enemy bars:** above the head; shown from noticing you or being hit until 4 s quiet; pale strip trails
  the damage; thin stagger line below; hidden behind walls; locked enemy's is larger with its name; none
  for an enemy that has the boss bar. Setting `enemy_bars`: always | combat (default) | locked.
- **Boss bar:** same strip, white flash per hit. **Off-screen wind-up:** red arrow at the screen edge.
- **Hero:** face portrait by the hearts; lost hearts flash and shake; at 1 heart or less they pulse with
  a soft red edge (`low_health_pulse`).
- **Damage numbers:** default on for new saves only; heavy hits bigger and gold.
- **Messages:** up to three stacked. Objective sits on a brush backing. No empty-slot ring on desktop.
- **Tutorial (owner, 2026-12-22):** a first-time player's first run of 1-1 is a tutorial phase: a short
  welcome, then steps with progress ("2 / 8") for move, camera, attack, dodge, guard/aim, skill, lock-on
  and interact, worded for keyboard, pad or touch with the player's own bindings, each ticked when done.
  A Skip button is always available (click, touch, key and pad). Finished or skipped is remembered
  (`seen.tips_done`) and it never returns by itself. `control_tips` off means no tutorial.
- **Level end:** XP bar filling, level-up, finds, quests finished, hero extras and secrets found.
- **Menus:** dev rooms only in debug builds; PLAY focused, name shown once; Tao filters by hero with
  missing costs in red; fonts match.
- **Settings:** music/sound volume; Graphics section: quality preset, shadows, resolution, anti-aliasing,
  FPS limit, show FPS, fullscreen (desktop). Web/phone upright shows "Turn your phone".

## Checks
New behaviour gets GUT tests; `tools/test.sh` and `tools/smoke.sh` pass; screenshots of every screen reviewed at
1280x720 and a 20:9 phone size.
