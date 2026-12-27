# M1 / #124 / #140 / #141 / #142 Evidence Summary (`pr/f`)

This non-RC-21 evidence summary captures observed telemetry for `#141` (macOS rest & residency), `#140` / `#142` (Windows native backing gauge parity & D3D12 residency), `#124` (Mac `aortask` + matched Metal vs CPU-directed engine/kit comparisons), and ADR-0002 / cross-platform lane status. Historical RC-21 artifacts (`evidence/rc-21-matrix/`, `evidence/gate20-readiness-win-20261226/`, `docs/release-pin-rollback.md`) are untouched.

**PARTIAL measurement scope.** CPU figures below are process totals where available. External driver CPU was not isolated. Historical rest-trial CPU percentages were withdrawn because the CPU and wall-clock intervals differed. The nine Mac CPU runs repeat the same no-trim control. The Windows matrix measures headless offscreen render time, not display latency. Neither the Mac CPU nor Windows rest probe measured post-close leaks. The separate gauge balance checks only cover tracked resources.

---

## 1. macOS `#141` Rest & Residency (`rest_trials.py`, 18-Trial Matrix)

- **Decision**: **`NO_GO_RETAIN_DEFAULT`** on both Metal (`desktop_gate_native`) and CPU-directed (`cpu_rest_probe`) lanes (`18/18` trials passed, `exit=0`).
- **Observed medians (3 reps x 3 arms per lane)**:
  - **Metal (`desktop_gate_native`, 480x460 + 10k list)**:
    - `active`: `ri_phys_footprint = 329,515,920 B (314.25 MiB)`, `RSS = 105,725,952 B (100.83 MiB)`, `gpu_uma_dirty = 20,561,920 B (19.61 MiB)`
    - `visible_idle` (paused): `ri_phys_footprint = 58,426,256 B (55.72 MiB)`, `gpu_uma_dirty = 18,055,168 B (17.22 MiB)` (`idle_2s: 11.67 MiB`)
    - `hidden`: `ri_phys_footprint = 320,340,880 B (305.50 MiB)`, `gpu_uma_dirty = 16,547,840 B (15.78 MiB)`
    - `restored`: `ri_phys_footprint = 324,092,816 B (309.08 MiB)`, `restore_ns` median `135.20 ms` / max `146.13 ms`
  - **CPU-directed (`cpu_rest_probe`, 960x680 @ 2x)**:
    - `active`: `ri_phys_footprint = 68,469,624 B (65.30 MiB)`, `RSS = 132,792,320 B (126.64 MiB)`, `gpu_uma_dirty = 13,713,408 B (13.08 MiB)`
    - `visible_idle` (paused): `ri_phys_footprint = 68,617,080 B (65.44 MiB)`, `gpu_uma_dirty = 13,713,408 B (13.08 MiB)`
    - `hidden`: `ri_phys_footprint = 37,110,648 B (35.39 MiB)`, `gpu_uma_dirty = 2,916,352 B (2.78 MiB)`
    - `restored`: `ri_phys_footprint = 68,912,016 B (65.72 MiB)`, `restore_ns` median `5.45 ms` / max `6.14 ms`

---

## 2. Windows `#140` / `#142` D3D12 Residency & Gauge Parity (Windows x64, Commit `7ad28ce`)

- **Latest completed run (`scripts/win-residency.ps1` on `7ad28ce`)**: **PASS (`WIN_RESIDENCY_GATE_OK policy_decision=NO_GO_RETAIN_DEFAULT hw=NO_GO_RETAIN_DEFAULT warp=NO_GO_RETAIN_DEFAULT`, `"status": "PASS"`)**.
- **Related M5 `#192` Windows gate (`scripts/win-cpu-interactive.ps1` on `7ad28ce`)**: **PASS** in both Session 0 (`36/36`, `PASS stock capability defaults`) and Session 1 (`-ConfirmOwnedWindow` via `schtasks /IT`: `36/36`, `PASS interactive CPU frame-bound input authority`, `M5_S1_EXIT=0`).
- **`residency_tests.blood` (`7ad28ce`)**:
  - Session 0 portable tests: `2/2` PASS.
  - Session 1 live `Standard` swapchain tests via `schtasks /IT`: HW `3/3` PASS (`RESIDENCY_HW_EXIT=0`), WARP `3/3` PASS (`RESIDENCY_WARP_EXIT=0`).
- **`#140` 3+3 Alternating Native Gauge Parity + C Busy-Fence (`2uLL`) Check (`win_native_gauge.exe` on `7ad28ce`)**:
  - **HW (`warp=0`)**: `elapsed_median_ns_disabled = 82,747,600`, `elapsed_median_ns_enabled = 82,545,600`, `overhead_ratio = 0.9976`, `6/6 balanced=1`, `reclaimed_bytes = 5,222,400`, `peak_gpu_target = 2,611,200`, `peak_gpu_atlas = 4,194,304`, `peak_gpu_stage = 14,289,664`, `peak_gpu_uploaded = 16,384`.
  - **WARP (`warp=1`)**: `elapsed_median_ns_disabled = 45,005,800`, `elapsed_median_ns_enabled = 46,672,000`, `overhead_ratio = 1.037`, `6/6 balanced=1`, `reclaimed_bytes = 5,222,400`.
  - Both HW & WARP passed `WIN_RESIDENCY_FAULT_AND_ISOLATION_OK` (including direct `ui_gpu_trim_residency(..., true) == 2uLL` busy-fence defer preservation), `WIN_SHELL_ABI_RESIDENCY_OK`, and `WIN_NATIVE_GAUGE_OK`.
- **`#142` 18-Trial Rest & Residency Matrix (`7ad28ce`, 3 reps x 3 arms x 2 modes, leak count unavailable)**:
  - **HW medians**:
    - `baseline`: `restore_median_ns = 3,836,500`, `idle_stage_bytes = 14,289,664`, `idle_priv_bytes = 95,326,208`, `idle_ws_bytes = 82,735,104`, `hidden_target_bytes = 0`
    - `idle_2s`: `restore_median_ns = 3,692,900`, `idle_stage_bytes = 11,678,464`, `idle_priv_bytes = 92,467,200` (`-3.00%`), `idle_ws_bytes = 80,146,432`, `hidden_target_bytes = 0`
    - `idle_10s`: `restore_median_ns = 3,766,800`, `idle_stage_bytes = 11,678,464`, `idle_priv_bytes = 95,195,136` (`-0.14%`), `idle_ws_bytes = 82,735,104`, `hidden_target_bytes = 0`
  - **WARP medians**:
    - `baseline`: `restore_median_ns = 1,700,200`, `idle_stage_bytes = 14,289,664`, `idle_priv_bytes = 76,992,512`, `idle_ws_bytes = 59,682,816`, `hidden_target_bytes = 0`
    - `idle_2s`: `restore_median_ns = 1,667,400`, `idle_stage_bytes = 11,678,464`, `idle_priv_bytes = 74,280,960` (`-3.52%`), `idle_ws_bytes = 57,090,048`, `hidden_target_bytes = 0`
    - `idle_10s`: `restore_median_ns = 1,647,300`, `idle_stage_bytes = 11,678,464`, `idle_priv_bytes = 77,033,472` (`+0.05%`), `idle_ws_bytes = 59,666,432`, `hidden_target_bytes = 0`
  - **Policy outcome**: Historical `policy_decision = "NO_GO_RETAIN_DEFAULT"` on both `hw` and `warp` (visible-idle staging trim saved `< 5%` `PrivateBytes` and `< 5%` `WorkingSet`, while fence-safe hidden target reclamation remains active with `hidden_target_bytes = 0`).

---

## 3. macOS `#124` Product & Kit Comparison + ADR-0002

### 3A. Aortask Product Probe (`probe_product_macos.py`, `vein-ui` `fdba3f0` + `vein-ui-kit` `d55ebe5` + `aortask` `91d8ec7`)
- Upstream stock `aortask/clients/desktop/build.py` fails prior to binary emission on `packages/desktop/semantic_tests.blood:46` (`97/98` passed, `1/98` failed — pre-existing search-label expectation drift).
- Disposable wired `aortask-wired` (`nktm_desktop_macos.main`, `5/5` `packages/desktop-macos` tests PASS, `vein-ui-kit` `14/14` tests PASS) under `probe_product_macos.py --confirm-owned-window`:
  - **Live 1 Hz (`--interactive`, Metal, 3 reps x 12s)**: `42` visible presents, `0` drops; `cpu_one_core_pct = [4.058%, 4.029%, 3.744%]` (`<= 5.0%`); `rss_peak_MiB = [98.78, 99.02, 99.36]`, `rss_p95_MiB = 99.34 MiB` (`<= 100 MiB`); `footprint_peak_MiB` (`ri_phys_footprint`) `= [310.25, 310.39, 310.83]`, `footprint_p95_MiB = 310.63 MiB` (`325,714,832 B` > `256 MiB` -> `score.live.status = "FAIL"`).
  - **Paused (`--device`, `starts_paused_readonly`, Metal, 3 reps x 12s)**: `1` visible present, `0` drops; `cpu_one_core_pct = [0.007%, 0.001%, 0.003%]`; `rss_peak_MiB = [94.97, 94.88, 94.88]`; `footprint_peak_MiB = [45.59, 41.50, 41.50]`; `score.paused.status = "BLOCKED"` (`ax_trusted: false`, `probe_product_macos.py` exits `2` on separate `starts_paused_readonly`).
  - **Companion `footprint` UMA breakdown (5s settle)**: `--interactive` `325,058,560 B (310.00 MiB)` total (`uma_dirty = 26,411,008 B (25.19 MiB)`, ~`285 MiB` non-UMA live data); `--device` `48,234,496 B (46.00 MiB)` total (`uma_dirty = 12,566,528 B (11.98 MiB)`).

### 3B. Matched 3-Rep Metal vs CPU-Directed Workload (`probe_124_matched`, `960x680 -> 1152x776` @ 2x)
Identical frame workload (`34 quads + 96 text runs + 59 strokes`), alternating `metal` vs `cpu` (`BLOOD_UI_MAC_CPU_RASTER=1`) across 3 reps:
- **`live_1hz` (5s)**: Metal `0.568%` app CPU / `195.78 MiB` footprint / `24.19 MiB` UMA dirty vs CPU `3.837%` app CPU / `54.30 MiB` footprint / `10.08 MiB` UMA dirty (`6.75x` lower Metal CPU).
- **`paused_idle` (5s)**: Metal `0.388%` CPU / `49.53 MiB` footprint vs CPU `0.399%` CPU / `54.34 MiB` footprint.
- **`resize` (6 steps)**: Metal `6.257%` CPU / `203.14 MiB` footprint vs CPU `30.705%` CPU / `137.92 MiB` footprint (`4.9x` lower Metal CPU).
- **`scroll_rows` (48 frames @ ~60Hz)**: Metal `3.990%` CPU / `207.14 MiB` footprint / `32.78 MiB` UMA dirty vs CPU `41.986%` CPU / `137.99 MiB` footprint / `14.08 MiB` UMA dirty (`10.5x` lower Metal CPU; CPU violates `#20` `5%` cap).
- **`hidden` (2s) / `restored`**: Metal `60.95 MiB` footprint / `30.45 MiB` UMA dirty / `136.29 ms` restore vs CPU `97.24 MiB` footprint / `0.12 MiB` UMA dirty / `85.91 ms` restore.
- Canonical `scripts/mac-inspector.sh` (`MAC_INSPECTOR_NATIVE_OK`, `cold_ms=327.99`, `peak_rss=95.19 MiB`), `scripts/desktop-gate.sh` (`6/6` `gate_tests.blood`, `100/100` cycles `leaked=0`, `cold_p95=268.69 ms`, `input_p95=32.67 ms`, `pipelined_dt_p95=16.67 ms`), and `scripts/mac-native-cpu-paint.sh --confirm-owned-window` (`MAC_CPU_HOST_OK`, `0.796%` paused / `3.641%` 1Hz live) all verified serially on macOS.
- **Conclusion**: Retaining GPU/Metal as the stock default is strongly justified (`30.7%–42.0%` CPU raster resize/scroll vs `5%` ceiling, plus CPU raster lacks `UI_CAP_A11Y` / `UI_CAP_IME` / receipts).

### 3C. ADR-0002 & Cross-Platform Status
- **`aortask` (`91d8ec7`)**: `packages/desktop*/*.blood` contains `0` `vein_ui_engine` / `vein_host_*` imports and `packages/desktop/window.blood` delegates exclusively to `ui.app.Runner` (zero app-specific CPU render loop).
- **`vein-ui-kit` (`d55ebe5`)**: `table_model.blood` and `table_window.blood` export `0` engine types; `table_paint.blood` retains 3 open `pub fn` leaks (`table_cell` `:15`, `table_row` `:44`, `table_focus` `:57` returning `vein_ui_engine.{Node, FocusRegion}`) tracked under `vein-ui-kit#41`.
- **`BLOCKED` Lanes**:
  - **Windows `aortask` `#124` (`probe_product_windows.ps1`)**: `BLOCKED` (pending Windows sibling `aortask` checkout wiring and `vein-ui-kit#41` resolution).
  - **Linux (WSL) `#124` / compositor probes**: `BLOCKED` (hardware GPU Wayland/X11 desktop probes were not verified in this run).
