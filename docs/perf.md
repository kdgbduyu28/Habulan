# Performance check

Scene: `scenes/debug/perf_spike.tscn` — one 6×6-tile dungeon room, a hero, 20 enemies that
keep respawning, FPS overlay. Open it with `--spike`, or tap the title screen's version line
5 times (works on phones and in the browser).

| Date | Device | Build | Profile | FPS | Draw calls | Notes |
|---|---|---|---|---|---|---|
| 2026-11-20 | MacBook, Chromium (browser pane, 375×812 emulation) | Web | low | 60 (avg 60) | ~280 | 19–20 enemies on screen |
| — | Redmi Turbo 3 | APK | high | _to measure_ | | |
| — | Redmi Turbo 3 | Web (Chrome) | low | _to measure_ | | target ≥ 30 |

Web download: ~20 MB (engine .wasm shipped gzipped at ~10 MB + 10.5 MB .pck).

If a phone falls short, cut in this order: shadows → torch light count →
`scaling_3d_scale` 0.6 → enemy animation update rate beyond 12 m → mesh LOD.
