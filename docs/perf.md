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

Web download: ~20 MB (engine .wasm shipped gzipped at ~10 MB + 10.5 MB .pck).

If a phone falls short, cut in this order: shadows → torch light count →
`scaling_3d_scale` 0.6 → enemy animation update rate beyond 12 m → mesh LOD.
