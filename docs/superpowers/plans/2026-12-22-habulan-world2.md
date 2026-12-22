# World 2 Implementation Plan

> Executed natively in one session, task by task.

**Goal:** Ship-ready Duwende Village on `feat/world2`.
**Architecture:** Extends the data-driven level format, solver, builder and enemy base; no new scenes.
**Tech Stack:** Godot 4.7.2 GDScript, GUT, Python for level authoring.
**Spec:** docs/superpowers/specs/2026-12-22-habulan-world2-design.md

## Global Constraints
- Any hero finishes every level (LayoutValidator, 0 errors, `extras_required`, `hints_required`).
- No new downloaded assets. No text symbols missing from Lilita One.
- No push, merge, tag or deploy.

## Review Focus
- A save that already beat 1-B opens 2-1 at once and gets quest m7: test_campaign, test_quest_book.
- Dying on a lift, mid-bounce or mid-tunnel: hero respawns with control back: test_world2_objects.
- Resuming at a checkpoint keeps collected tools, so the gate they open stays open: test_world2_objects.
- The King dying mid-pulse or mid-shrink restores the arena: test_duwende_king.
- World 1 tunnels are inert, with a prompt, without the charm: test_world2_objects.

## Tasks
- [ ] 1. Unlocks, quests, crystal shards, Tao shelf, Burrow Charm (`campaign.gd`, `worlds.json`, `quests.json`, `wallet.gd`, `loadout.gd`); tests in test_campaign, test_quest_book, test_burrow_charm.
- [ ] 2. Level format, validator and solver rules for the new markers; unit tests in test_world2_rules.
- [ ] 3. Objects: `Bounce`, `Tool`, `Lift`, `Conveyor`, `Roller`, `Glowbug`, `RootTunnel`; test_world2_objects.
- [ ] 4. `burrow` theme, moods, decor.
- [ ] 5. Enemies and looks; `WorkshopCore`; test_world2_enemies.
- [ ] 6. `DuwendeKing` with pure `KingBrain`; test_king_brain, test_duwende_king.
- [ ] 7. Layouts 2-1 to 2-4; test_world2 (mirrors test_world1).
- [ ] 8. Layouts 2-D and 2-B, World 1 tunnels.
- [ ] 9. All tests, smoke entries, then screenshots of every level and fixes.
