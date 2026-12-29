# Performance check

Scene: `scenes/debug/perf_spike.tscn` — one 6×6-tile dungeon room, a hero, 20 enemies that
keep respawning, FPS overlay. Open it with `--spike`, or tap the title screen's version line
5 times (works on phones and in the browser).

| Date | Device | Build | Profile | FPS | Draw calls | Notes |
|---|---|---|---|---|---|---|
| 2026-11-20 | MacBook, Chromium (browser pane, 375×812 emulation) | Web | low | 60 (avg 60) | ~280 | 19–20 enemies on screen |
| — | Redmi Turbo 3 | APK | high | _to measure_ | | |
| — | Redmi Turbo 3 | Web (Chrome) | low | _to measure_ | | target ≥ 30 |

| 2026-12-25 | MacBook, browser pane, 1280×720 | Web 1.0.0, level 2-1 | high | 4.3 ms a frame | 960 | `await bench()`, see below |
| 2026-12-25 | same | Web 1.0.1 (no depth pre-pass), level 2-1 | high | 3.9 ms a frame | 553 | |

`tools/web_test.sh` builds pages that open one level each; `await bench()` in the console times a
frame with the graphics chip finished, so it also works in a hidden tab.

| 2026-12-28 | MacBook, native, low profile | after 1.10.0 | low | - | worst view 390 → 281, typical 217 → 176 | mean of 35 levels, `tools/survey.sh` |

What the drawing goes to is told by `tools/survey.sh --who <level>`, the game logic by
`tools/time_logic.sh --who <level>` (2026-12-28: a usual frame 1.09 → 0.87 ms on the MacBook). `FarDetail` leaves out far outlines and specks on the low profile;
`tools/dev/shot_far.gd` checks that the picture stays the same. Settings > Show FPS also shows the
slowest frame, the draws and the sharpness: ask testers for a screenshot of it.

Stalls are found by `tools/hitches.sh` (the slowest frames of played fights and what was made in them) and
`tools/dev/time_parts.gd` (what each thing in a fight costs, `--kinds` for making each creature). 2026-12-28,
12 fights against 1.10.0: slowest frame 4.15 → 2.18 ms on average, frames over 4 ms 8 → 0. Causes were
sounds read when first heard (now `Audio._read_ahead`, from the title screen on), creature shapes made anew
each time (now shared, `EnemyLook._shape`; take `_own_mesh` before bending one), the first of a kind called
in (`Level.CALLS`, built at load) and the red hurt edge's shader (`Feedback.warm_up`). A new boss that calls
creatures in belongs in `Level.CALLS`.

`SteadyPace`: a phone or tablet that stays under 45 FPS at the lowest sharpness is held at an even 30 for the
rest of the session, in levels only (setting `steady_pace`; the FPS counter then says "held at 30").

Web download: ~20 MB (engine .wasm shipped gzipped at ~10 MB + 10.5 MB .pck).

If a phone falls short, cut in this order: shadows → torch light count →
`scaling_3d_scale` 0.6 → enemy animation update rate beyond 12 m → mesh LOD.
